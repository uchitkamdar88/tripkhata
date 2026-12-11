import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:tripkhata/core/services/backup_service.dart';
import 'package:tripkhata/core/services/pdf_export_service.dart';
import 'package:tripkhata/data/db/app_database.dart';
import 'package:tripkhata/data/repositories/trip_repository.dart';
import 'package:tripkhata/domain/backup/backup_models.dart';
import 'package:tripkhata/domain/engine/accounting_engine.dart';
import 'package:tripkhata/features/expenses/add_edit_expense_sheet.dart';
import 'package:tripkhata/main.dart';
import 'package:tripkhata/state/app_providers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Real Android SQLite E2E: profile -> 3-day trip -> expenses -> edit/delete -> settle -> end -> PDF -> backup/restore',
    (tester) async {
      // Clear any prior app DB file so integration run is deterministic
      final docs = await getApplicationDocumentsDirectory();
      final dbFile = File('${docs.path}/tripkhata_db.sqlite');
      if (dbFile.existsSync()) dbFile.deleteSync();

      final db = AppDatabase.defaults();
      final repo = TripRepository(db);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const TripKhataApp(hasProfile: false),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Profile setup
      await tester.enterText(find.byType(TextField).first, 'ઉચિત 🧳');
      await tester.ensureVisible(find.text('Continue to My Trips'));
      await tester.tap(find.text('Continue to My Trips'));
      await tester.pumpAndSettle();

      // 2. Empty My Trips -> Create 3-day trip, 4 members
      expect(find.text('No trips yet'), findsOneWidget);
      await tester.tap(find.text('Create your first trip'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), 'Goa Integration 🏖️');
      await tester.pumpAndSettle();

      final memberNameField = find.byType(TextField).at(2);
      for (final friend in ['Rahul', 'Meera', 'રાહુલ']) {
        await tester.enterText(memberNameField, friend);
        await tester.ensureVisible(find.text('Add member'));
        await tester.tap(find.text('Add member'));
        await tester.pumpAndSettle();
      }
      expect(find.text('4 added'), findsOneWidget);

      final createBtn = find.widgetWithText(FilledButton, 'Create Trip');
      await tester.ensureVisible(createBtn);
      await tester.tap(createBtn);
      await tester.pumpAndSettle();

      // 3. Day 1 expense (₹400)
      expect(find.text('No shared expenses on this day'), findsOneWidget);
      await tester.ensureVisible(find.text('Add expense'));
      await tester.tap(find.text('Add expense'));
      await tester.pumpAndSettle();

      var sheetFields = find.descendant(
        of: find.byType(AddEditExpenseSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(sheetFields.at(0), '400');
      await tester.enterText(sheetFields.at(1), 'નાસ્તો & ચા ☕');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save expense'));
      await tester.pumpAndSettle();
      expect(find.text('નાસ્તો & ચા ☕'), findsOneWidget);

      // 4. Day 2 expense (₹800 -> edit ₹900 -> delete & undo)
      await tester.tap(find.text('Day 2'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add expense'));
      await tester.tap(find.text('Add expense'));
      await tester.pumpAndSettle();

      sheetFields = find.descendant(
        of: find.byType(AddEditExpenseSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(sheetFields.at(0), '800');
      await tester.enterText(sheetFields.at(1), 'Scooters');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save expense'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Scooters'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Edit'));
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      sheetFields = find.descendant(
        of: find.byType(AddEditExpenseSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(sheetFields.at(0), '900');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save expense'));
      await tester.pumpAndSettle();
      expect(find.text('₹900'), findsWidgets);

      await tester.tap(find.text('Scooters'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Delete'));
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Confirm delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('UNDO'));
      await tester.pumpAndSettle();
      expect(find.text('Scooters'), findsOneWidget);

      // 5. Day 3 empty
      await tester.tap(find.text('Day 3'));
      await tester.pumpAndSettle();
      expect(find.text('No shared expenses on this day'), findsOneWidget);

      // 6. Settle Up + End Trip + Report
      await tester.tap(find.text('Balances'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Go to Settle Up'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark as paid').first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Final Report'));
      await tester.pumpAndSettle();
      expect(find.text('FINAL COST PER PERSON'), findsOneWidget);

      await tester.tap(find.text('End Trip'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'End Trip'));
      await tester.pumpAndSettle();
      expect(find.text('Ended'), findsOneWidget);

      // 7. Verify PDF + Backup/Wipe/Restore on real device SQLite
      final bundles = await repo.fetchAllTripBundles();
      final bundle = bundles.single;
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
      expect(ascii.decode(pdfBytes.sublist(0, 5)), '%PDF-');

      final backupBytes = await BackupService.createBackupBytes(repo);
      final parsed = BackupService.parseBackupBytes(backupBytes);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      await repo.deleteTrip(bundle.trip.id);
      expect(await repo.fetchAllTripBundles(), isEmpty);
      await repo.restoreBackup(
        payload: parsed,
        mode: BackupImportMode.replace,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const TripKhataApp(hasProfile: true),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Goa Integration 🏖️'), findsOneWidget);
      await tester.tap(find.text('Goa Integration 🏖️'));
      await tester.pumpAndSettle();
      expect(
        find.text('Trip ended · Ledger is permanently read-only.'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
    },
  );
}
