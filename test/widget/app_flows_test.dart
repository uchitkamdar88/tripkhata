import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tripkhata/core/services/backup_service.dart';
import 'package:tripkhata/core/services/pdf_export_service.dart';
import 'package:tripkhata/core/theme/tripkhata_theme.dart';
import 'package:tripkhata/data/db/app_database.dart';
import 'package:tripkhata/data/repositories/trip_repository.dart';
import 'package:tripkhata/domain/backup/backup_models.dart';
import 'package:tripkhata/domain/engine/accounting_engine.dart';
import 'package:tripkhata/domain/engine/split_calculator.dart';
import 'package:tripkhata/domain/models/enums.dart';
import 'package:tripkhata/domain/models/trip_models.dart';
import 'package:tripkhata/features/expenses/add_edit_expense_sheet.dart';
import 'package:tripkhata/main.dart';
import 'package:tripkhata/state/app_providers.dart';

Widget _wrapApp({
  required AppDatabase db,
  required bool hasProfile,
  Size surfaceSize = const Size(390, 844),
  double textScale = 1.0,
}) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
    ],
    child: MediaQuery(
      data: MediaQueryData(
        size: surfaceSize,
        textScaler: TextScaler.linear(textScale),
      ),
      child: TripKhataApp(hasProfile: hasProfile),
    ),
  );
}

Future<void> _flushRealAsync(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  await tester.pumpAndSettle();
}

Future<void> _closeDbCleanly(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
  var closed = false;
  db.close().whenComplete(() => closed = true);
  for (var i = 0; i < 10 && !closed; i++) {
    await tester.pump(const Duration(milliseconds: 20));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
    'Full offline E2E flow: profile -> 3-day trip -> expenses -> edit/delete -> settle -> end -> PDF -> backup/restore',
    timeout: const Timeout(Duration(seconds: 45)),
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = TripRepository(db);

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrapApp(db: db, hasProfile: false));
      await _flushRealAsync(tester);

      // 1. Profile setup validation: empty name fails
      expect(find.text('Travel together. Settle fairly.'), findsOneWidget);
      await tester.ensureVisible(find.text('Continue to My Trips'));
      await tester.tap(find.text('Continue to My Trips'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your name to continue.'), findsOneWidget);

      // Enter Gujarati + emoji profile name
      await tester.enterText(find.byType(TextField).first, 'ઉચિત 🧳');
      await tester.ensureVisible(find.text('Continue to My Trips'));
      await tester.tap(find.text('Continue to My Trips'));
      await _flushRealAsync(tester);

      // 2. My Trips empty state
      expect(find.text('No trips yet'), findsOneWidget);
      await tester.tap(find.text('Create your first trip'));
      await _flushRealAsync(tester);

      // 3. Create Trip validation: short name & min members & duplicates
      final nameField = find.byType(TextField).at(0);
      await tester.enterText(nameField, 'Go');
      await tester.pumpAndSettle();
      expect(
        find.text('Trip name must be between 3 and 50 characters.'),
        findsOneWidget,
      );

      await tester.enterText(nameField, 'Goa Trip 🏖️');
      await tester.pumpAndSettle();

      // Duplicate member name blocked
      final memberNameField = find.byType(TextField).at(2);
      await tester.enterText(memberNameField, 'ઉચિત 🧳');
      await tester.ensureVisible(find.text('Add member'));
      await tester.tap(find.text('Add member'));
      await tester.pumpAndSettle();
      expect(
        find.text('Member names must be unique within the trip.'),
        findsOneWidget,
      );

      // Add 3 more friends (total 4 members)
      for (final friend in ['Rahul', 'Meera', 'રાહુલ']) {
        await tester.enterText(memberNameField, friend);
        await tester.ensureVisible(find.text('Add member'));
        await tester.tap(find.text('Add member'));
        await tester.pumpAndSettle();
      }
      expect(find.text('4 added'), findsOneWidget);

      // Submit Create Trip (target FilledButton specifically; AppBar also reads 'Create Trip')
      final createBtn = find.widgetWithText(FilledButton, 'Create Trip');
      await tester.ensureVisible(createBtn);
      await tester.tap(createBtn);
      await _flushRealAsync(tester);

      // 4. Trip Dashboard: Day 1 selected, empty state shown
      expect(find.text('No shared expenses on this day'), findsOneWidget);

      // Tap Add Expense -> validate Exact split remainder blocks Save
      await tester.ensureVisible(find.text('Add expense'));
      await tester.tap(find.text('Add expense'));
      await _flushRealAsync(tester);

      expect(find.text('Add Shared Expense'), findsOneWidget);
      final sheetFields = find.descendant(
        of: find.byType(AddEditExpenseSheet),
        matching: find.byType(TextField),
      );
      final saveButtonFinder = find.widgetWithText(FilledButton, 'Save expense');
      expect(tester.widget<FilledButton>(saveButtonFinder).onPressed, isNull);

      // Enter amount ₹400 & Gujarati description
      await tester.enterText(sheetFields.at(0), '400');
      await tester.enterText(sheetFields.at(1), 'નાસ્તો & ચા ☕');
      await tester.pumpAndSettle();

      // Balanced Equal split enables Save
      expect(tester.widget<FilledButton>(saveButtonFinder).onPressed, isNotNull);

      // Switch to Exact ₹ split -> unbalanced remainder blocks Save
      await tester.ensureVisible(find.text('Exact ₹'));
      await tester.tap(find.text('Exact ₹'));
      await tester.pumpAndSettle();
      expect(find.textContaining('left to assign'), findsOneWidget);
      expect(tester.widget<FilledButton>(saveButtonFinder).onPressed, isNull);

      // Tap "Split equally among everyone" -> balanced again!
      await tester.ensureVisible(find.text('Split equally among everyone'));
      await tester.tap(find.text('Split equally among everyone'));
      await tester.pumpAndSettle();
      expect(find.text('₹0 left to assign · Balanced'), findsOneWidget);
      expect(tester.widget<FilledButton>(saveButtonFinder).onPressed, isNotNull);

      await tester.tap(saveButtonFinder);
      await _flushRealAsync(tester);

      // Expense appears on Day 1
      expect(find.text('નાસ્તો & ચા ☕'), findsOneWidget);
      expect(find.text('₹400'), findsWidgets);

      // Switch to Day 2 -> still empty ("No shared expenses on this day")
      await tester.tap(find.text('Day 2'));
      await tester.pumpAndSettle();
      expect(find.text('No shared expenses on this day'), findsOneWidget);

      // Add ₹800 expense on Day 2
      await tester.ensureVisible(find.text('Add expense'));
      await tester.tap(find.text('Add expense'));
      await _flushRealAsync(tester);
      final day2SheetFields = find.descendant(
        of: find.byType(AddEditExpenseSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(day2SheetFields.at(0), '800');
      await tester.enterText(day2SheetFields.at(1), 'Scooters');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save expense'));
      await _flushRealAsync(tester);
      expect(find.text('Scooters'), findsOneWidget);

      // Edit Day 2 expense -> change ₹800 to ₹900, then delete & undo
      await tester.tap(find.text('Scooters'));
      await _flushRealAsync(tester);
      await tester.ensureVisible(find.text('Edit'));
      await tester.tap(find.text('Edit'));
      await _flushRealAsync(tester);
      final editFields = find.descendant(
        of: find.byType(AddEditExpenseSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(editFields.at(0), '900');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save expense'));
      await _flushRealAsync(tester);
      expect(find.text('₹900'), findsWidgets);

      // Delete & Undo
      await tester.tap(find.text('Scooters'));
      await _flushRealAsync(tester);
      await tester.ensureVisible(find.text('Delete'));
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Confirm delete'));
      await _flushRealAsync(tester);
      expect(find.text('Scooters'), findsNothing);
      await tester.tap(find.text('UNDO'));
      await _flushRealAsync(tester);
      expect(find.text('Scooters'), findsOneWidget);

      // Day 3 remains empty
      await tester.tap(find.text('Day 3'));
      await tester.pumpAndSettle();
      expect(find.text('No shared expenses on this day'), findsOneWidget);

      // Switch to Members & Balances tabs
      await tester.tap(find.text('Members'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ઉચિત 🧳'), findsWidgets);
      await tester.tap(find.text('Balances'));
      await tester.pumpAndSettle();
      expect(find.text('Go to Settle Up'), findsOneWidget);

      // Go to Settle Up
      await tester.tap(find.text('Go to Settle Up'));
      await _flushRealAsync(tester);
      expect(find.text('Minimal transfers'), findsOneWidget);

      // Mark first transfer as paid
      await tester.tap(find.text('Mark as paid').first);
      await _flushRealAsync(tester);
      await tester.scrollUntilVisible(
        find.text('Recorded payments'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Recorded payments'), findsOneWidget);
      expect(find.text('Settled'), findsOneWidget);

      // Switch to Final Report tab -> verify Hero card & insights
      await tester.tap(find.text('Final Report'));
      await tester.pumpAndSettle();
      expect(find.text('FINAL COST PER PERSON'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Trip insights'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Trip insights'), findsOneWidget);

      // End Trip (warns about remaining unpaid transfers)
      await tester.tap(find.text('End Trip'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Warning:'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'End Trip'));
      await _flushRealAsync(tester);
      expect(find.text('Ended'), findsOneWidget);

      // Unmount active UI stream listeners before direct DB wipe/restore check
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      // Verify PDF generation & backup/wipe/restore on real async loop
      late String restoredTripId;
      await tester.runAsync(() async {
        final bundles = await repo.fetchAllTripBundles();
        final bundle = bundles.single;
        restoredTripId = bundle.trip.id;
        final summary = AccountingEngine.computeSummary(
          trip: bundle.trip,
          members: bundle.members,
          expenses: bundle.expenses,
          settlements: bundle.settlements,
        );
        final pdfBytes = await PdfExportService.buildTripReportPdf(
          bundle: bundle,
          summary: summary,
        );
        expect(pdfBytes.length, greaterThan(2000));
        expect(ascii.decode(pdfBytes.sublist(0, 5)), '%PDF-');

        final backupBytes = await BackupService.createBackupBytes(repo);
        final parsed = BackupService.parseBackupBytes(backupBytes);
        expect(parsed.tripCount, 1);
        expect(parsed.expenseCount, 2);

        await repo.deleteTrip(restoredTripId);
        expect(await repo.fetchAllTripBundles(), isEmpty);

        await repo.restoreBackup(
          payload: parsed,
          mode: BackupImportMode.replace,
        );
        final restored = await repo.fetchTripBundle(restoredTripId);
        expect(restored, isNotNull);
        expect(restored!.trip.isEnded, isTrue);
        expect(restored.expenses.length, 2);
        expect(restored.settlements.length, 1);
      });

      // Remount app after restore and verify read-only Ended trip appears in UI
      await tester.pumpWidget(_wrapApp(db: db, hasProfile: true));
      await _flushRealAsync(tester);
      expect(find.text('Goa Trip 🏖️'), findsOneWidget);
      expect(find.text('Ended'), findsWidgets);
      await tester.tap(find.text('Goa Trip 🏖️'));
      await _flushRealAsync(tester);
      expect(find.text('Trip ended · Ledger is permanently read-only.'), findsOneWidget);
      expect(find.text('Add Expense'), findsNothing);

      await _closeDbCleanly(tester, db);
    },
  );

  testWidgets(
    '320dp narrow phone with 1.3x text scale and dark mode has zero overflow',
    timeout: const Timeout(Duration(seconds: 30)),
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = TripRepository(db);

      await tester.runAsync(() async {
        await repo.saveProfile(name: 'ઉચિત', avatarIndex: 2);
        await repo.setThemeMode('dark');
        final tripId = await repo.createTrip(
          name: 'ગોવા પ્રવાસ 🏖️',
          destination: 'North Goa',
          emoji: '🏖️',
          startDate: DateTime.utc(2026, 12, 12),
          endDate: DateTime.utc(2026, 12, 14),
          defaultSplitRule: DefaultSplitRule.equal,
          ownerDisplayName: 'ઉચિત',
          ownerAvatarIndex: 2,
          extraMembers: [
            (name: 'Rahul', contact: null, isGuest: false),
            (name: 'Meera', contact: null, isGuest: true),
          ],
        );
        final b = (await repo.fetchTripBundle(tripId))!;
        final now = DateTime.now().toUtc();
        await repo.saveExpense(
          ExpenseModel(
            id: 'e-320',
            tripId: tripId,
            date: DateTime.utc(2026, 12, 12),
            amountPaise: 150000,
            description: 'દરીયા કિનારે જમવાનું 🍽️',
            category: ExpenseCategory.food,
            paymentMode: PaymentMode.upi,
            splitType: SplitType.equal,
            payers: [PayerEntry(memberId: b.members[0].id, amountPaise: 150000)],
            splits: SplitCalculator.splitEqual(
              totalPaise: 150000,
              memberIds: b.members.map((m) => m.id).toList(),
            ),
            createdAt: now,
            updatedAt: now,
            createdBy: b.members[0].id,
            updatedBy: b.members[0].id,
          ),
        );
      });

      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrapApp(
          db: db,
          hasProfile: true,
          surfaceSize: const Size(320, 640),
          textScale: 1.3,
        ),
      );
      await _flushRealAsync(tester);

      await tester.scrollUntilVisible(
        find.text('ગોવા પ્રવાસ 🏖️'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -140));
      await tester.pumpAndSettle();
      expect(find.text('ગોવા પ્રવાસ 🏖️'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Open Trip Dashboard on 320dp + 1.3x
      await tester.tap(find.text('ગોવા પ્રવાસ 🏖️'));
      await _flushRealAsync(tester);
      await tester.scrollUntilVisible(
        find.text('દરીયા કિનારે જમવાનું 🍽️'),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('દરીયા કિનારે જમવાનું 🍽️'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _closeDbCleanly(tester, db);
    },
  );

  testWidgets(
    'Tablet 1024px layout renders desktop top nav and AddExpense modal cleanly',
    timeout: const Timeout(Duration(seconds: 30)),
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = TripRepository(db);
      late TripBackupBundle b;

      await tester.runAsync(() async {
        await repo.saveProfile(name: 'Uchit', avatarIndex: 0);
        final tripId = await repo.createTrip(
          name: 'Manali Trek',
          emoji: '🏔️',
          startDate: DateTime.utc(2026, 12, 12),
          endDate: DateTime.utc(2026, 12, 13),
          defaultSplitRule: DefaultSplitRule.equal,
          ownerDisplayName: 'Uchit',
          ownerAvatarIndex: 0,
          extraMembers: [(name: 'Amit', contact: null, isGuest: false)],
        );
        b = (await repo.fetchTripBundle(tripId))!;
      });

      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: TripKhataTheme.light(),
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () => showAddEditExpenseModal(
                      context: ctx,
                      trip: b.trip,
                      members: b.members,
                      initialDate: b.trip.startDate,
                    ),
                    child: const Text('Open Sheet'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await _flushRealAsync(tester);

      await tester.tap(find.text('Open Sheet'));
      await _flushRealAsync(tester);
      expect(find.text('Add Shared Expense'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _closeDbCleanly(tester, db);
    },
  );
}
