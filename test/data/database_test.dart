import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:tripkhata/data/db/app_database.dart';
import 'package:tripkhata/data/repositories/trip_repository.dart';
import 'package:tripkhata/domain/backup/backup_models.dart';
import 'package:tripkhata/domain/engine/accounting_engine.dart';
import 'package:tripkhata/domain/engine/split_calculator.dart';
import 'package:tripkhata/domain/models/enums.dart';
import 'package:tripkhata/domain/models/trip_models.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late TripRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = TripRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('CRUD, atomic expense save, delete-member block, and ended lock',
      () async {
    await repo.saveProfile(name: 'Uchit', avatarIndex: 0);
    final prefs = await repo.getPrefs();
    expect(prefs?.profileName, 'Uchit');

    final tripId = await repo.createTrip(
      name: 'Goa Escape',
      destination: 'North Goa',
      emoji: '🏖️',
      startDate: DateTime.utc(2026, 12, 12),
      endDate: DateTime.utc(2026, 12, 16),
      defaultSplitRule: DefaultSplitRule.equal,
      ownerDisplayName: 'Uchit',
      ownerAvatarIndex: 0,
      extraMembers: [
        (name: 'Rahul', contact: null, isGuest: false),
        (name: 'Meera', contact: '+91 9876543210', isGuest: true),
      ],
    );

    final bundle1 = await repo.fetchTripBundle(tripId);
    expect(bundle1, isNotNull);
    expect(bundle1!.members.length, 3);
    final m0 = bundle1.members[0];
    final m1 = bundle1.members[1];
    final m2 = bundle1.members[2];

    final now = DateTime.now().toUtc();
    final expense = ExpenseModel(
      id: 'exp-1',
      tripId: tripId,
      date: DateTime.utc(2026, 12, 13),
      amountPaise: 30000,
      description: 'Dinner at Britto',
      category: ExpenseCategory.food,
      paymentMode: PaymentMode.upi,
      note: 'With tip',
      splitType: SplitType.equal,
      payers: [PayerEntry(memberId: m0.id, amountPaise: 30000)],
      splits: SplitCalculator.splitEqual(
        totalPaise: 30000,
        memberIds: [m0.id, m1.id, m2.id],
      ),
      createdAt: now,
      updatedAt: now,
      createdBy: m0.id,
      updatedBy: m0.id,
    );
    await repo.saveExpense(expense);

    // Deleting a member who has financial records must be blocked
    await expectLater(
      repo.deleteMember(tripId: tripId, memberId: m1.id),
      throwsStateError,
    );

    // Add an unused member and verify they can be removed cleanly
    final unusedId = await repo.addMember(tripId: tripId, name: 'Guest4');
    await repo.deleteMember(tripId: tripId, memberId: unusedId);

    // Record a settlement
    await repo.recordSettlement(
      tripId: tripId,
      fromMemberId: m1.id,
      toMemberId: m0.id,
      amountPaise: 10000,
    );

    final afterSettle = await repo.fetchTripBundle(tripId);
    final summary = AccountingEngine.computeSummary(
      trip: afterSettle!.trip,
      members: afterSettle.members,
      expenses: afterSettle.expenses,
      settlements: afterSettle.settlements,
    );
    AccountingEngine.verifyInvariants(summary);
    expect(summary.totalSettledTransferPaise, 10000);
    expect(summary.suggestedTransfers.length, 1);

    // End trip and verify further edits are blocked
    await repo.endTrip(tripId);
    await expectLater(
      repo.saveExpense(expense),
      throwsStateError,
    );
    await expectLater(
      repo.deleteExpense(tripId: tripId, expenseId: 'exp-1'),
      throwsStateError,
    );
    await expectLater(
      repo.recordSettlement(
        tripId: tripId,
        fromMemberId: m2.id,
        toMemberId: m0.id,
        amountPaise: 10000,
      ),
      throwsStateError,
    );
  });

  test('transaction rollback leaves database untouched on failure', () async {
    final tripId = await repo.createTrip(
      name: 'Rollback Test',
      emoji: '🏔️',
      startDate: DateTime.utc(2026, 12, 1),
      endDate: DateTime.utc(2026, 12, 3),
      defaultSplitRule: DefaultSplitRule.equal,
      ownerDisplayName: 'Uchit',
      ownerAvatarIndex: 0,
      extraMembers: [(name: 'Amit', contact: null, isGuest: false)],
    );

    final bundle = await repo.fetchTripBundle(tripId);
    final m0 = bundle!.members[0];
    final m1 = bundle.members[1];
    final now = DateTime.now().toUtc();

    // Non-existent member ID violates foreign key inside transaction -> rollback!
    final badExpense = ExpenseModel(
      id: 'exp-bad',
      tripId: tripId,
      date: DateTime.utc(2026, 12, 1),
      amountPaise: 10000,
      description: 'Bad FK',
      category: ExpenseCategory.other,
      paymentMode: PaymentMode.cash,
      splitType: SplitType.equal,
      payers: [PayerEntry(memberId: m0.id, amountPaise: 10000)],
      splits: [
        SplitEntry(memberId: m0.id, amountPaise: 5000),
        const SplitEntry(memberId: 'non-existent-member', amountPaise: 5000),
      ],
      createdAt: now,
      updatedAt: now,
      createdBy: m0.id,
      updatedBy: m0.id,
    );

    await expectLater(repo.saveExpense(badExpense), throwsA(anything));

    // Expense table must remain empty (no orphaned expense row without splits)
    final afterFail = await repo.fetchTripBundle(tripId);
    expect(afterFail!.expenses, isEmpty);

    // Date outside range also leaves DB clean
    final outOfRange = ExpenseModel(
      id: 'exp-bad-date',
      tripId: tripId,
      date: DateTime.utc(2026, 12, 10),
      amountPaise: 10000,
      description: 'Out of range',
      category: ExpenseCategory.other,
      paymentMode: PaymentMode.cash,
      splitType: SplitType.equal,
      payers: [PayerEntry(memberId: m0.id, amountPaise: 10000)],
      splits: [
        SplitEntry(memberId: m0.id, amountPaise: 5000),
        SplitEntry(memberId: m1.id, amountPaise: 5000),
      ],
      createdAt: now,
      updatedAt: now,
      createdBy: m0.id,
      updatedBy: m0.id,
    );
    await expectLater(repo.saveExpense(outOfRange), throwsArgumentError);
    expect((await repo.fetchTripBundle(tripId))!.expenses, isEmpty);
  });

  test('v1 -> v2 schema migration preserves all existing trip & expense data',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('tk_mig_test_');
    final dbFile = File('${tempDir.path}/v1.sqlite');

    // Create a genuine v1 SQLite database without v2 columns (defaultSplitRule, note, receiptPath)
    final raw = sqlite.sqlite3.open(dbFile.path);
    raw.execute('PRAGMA user_version = 1;');
    raw.execute('''
      CREATE TABLE trips (
        id TEXT NOT NULL PRIMARY KEY,
        name TEXT NOT NULL,
        destination TEXT,
        emoji TEXT NOT NULL,
        start_date TEXT NOT NULL,
        end_date TEXT NOT NULL,
        is_ended INTEGER NOT NULL DEFAULT 0,
        ended_at INTEGER,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      );
      CREATE TABLE members (
        id TEXT NOT NULL PRIMARY KEY,
        trip_id TEXT NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
        name TEXT NOT NULL,
        contact TEXT,
        is_owner INTEGER NOT NULL DEFAULT 0,
        is_guest INTEGER NOT NULL DEFAULT 0,
        avatar_color_index INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      );
      CREATE TABLE expenses (
        id TEXT NOT NULL PRIMARY KEY,
        trip_id TEXT NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
        expense_date TEXT NOT NULL,
        amount_paise INTEGER NOT NULL,
        description TEXT NOT NULL,
        category TEXT NOT NULL,
        payment_mode TEXT NOT NULL,
        split_type TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        created_by TEXT NOT NULL,
        updated_by TEXT NOT NULL
      );
      CREATE TABLE expense_payers (
        id TEXT NOT NULL PRIMARY KEY,
        expense_id TEXT NOT NULL REFERENCES expenses(id) ON DELETE CASCADE,
        member_id TEXT NOT NULL REFERENCES members(id) ON DELETE RESTRICT,
        amount_paise INTEGER NOT NULL
      );
      CREATE TABLE expense_splits (
        id TEXT NOT NULL PRIMARY KEY,
        expense_id TEXT NOT NULL REFERENCES expenses(id) ON DELETE CASCADE,
        member_id TEXT NOT NULL REFERENCES members(id) ON DELETE RESTRICT,
        amount_paise INTEGER NOT NULL,
        input_value INTEGER
      );
      CREATE TABLE settlements (
        id TEXT NOT NULL PRIMARY KEY,
        trip_id TEXT NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
        from_member_id TEXT NOT NULL REFERENCES members(id) ON DELETE RESTRICT,
        to_member_id TEXT NOT NULL REFERENCES members(id) ON DELETE RESTRICT,
        amount_paise INTEGER NOT NULL,
        status TEXT NOT NULL,
        paid_at INTEGER,
        created_at INTEGER NOT NULL
      );
      CREATE TABLE app_prefs (
        id TEXT NOT NULL PRIMARY KEY,
        profile_name TEXT,
        profile_avatar_index INTEGER NOT NULL DEFAULT 0,
        profile_created_at INTEGER,
        theme_mode TEXT NOT NULL DEFAULT 'system',
        last_backup_at INTEGER,
        last_payer_member_id TEXT,
        last_category TEXT,
        last_payment_mode TEXT,
        updated_at INTEGER NOT NULL
      );
    ''');
    final epochSec = 1797033600;
    raw.execute(
      "INSERT INTO trips (id, name, destination, emoji, start_date, end_date, is_ended, created_at, updated_at) VALUES ('t1', 'Legacy Trip', 'Manali', '🏔️', '2026-12-01', '2026-12-03', 0, $epochSec, $epochSec);",
    );
    raw.execute(
      "INSERT INTO members (id, trip_id, name, is_owner, is_guest, avatar_color_index, created_at) VALUES ('m1', 't1', 'Uchit', 1, 0, 0, $epochSec), ('m2', 't1', 'Rahul', 0, 0, 1, $epochSec);",
    );
    raw.execute(
      "INSERT INTO expenses (id, trip_id, expense_date, amount_paise, description, category, payment_mode, split_type, created_at, updated_at, created_by, updated_by) VALUES ('e1', 't1', '2026-12-01', 120000, 'Bus tickets', 'transport', 'upi', 'equal', $epochSec, $epochSec, 'm1', 'm1');",
    );
    raw.execute(
      "INSERT INTO expense_payers (id, expense_id, member_id, amount_paise) VALUES ('p1', 'e1', 'm1', 120000);",
    );
    raw.execute(
      "INSERT INTO expense_splits (id, expense_id, member_id, amount_paise) VALUES ('s1', 'e1', 'm1', 60000), ('s2', 'e1', 'm2', 60000);",
    );
    raw.close();

    // Open with Drift AppDatabase (schemaVersion 2) -> triggers onUpgrade
    final migratedDb = AppDatabase(NativeDatabase(dbFile));
    final migratedRepo = TripRepository(migratedDb);
    final bundle = await migratedRepo.fetchTripBundle('t1');

    expect(bundle, isNotNull);
    expect(bundle!.trip.name, 'Legacy Trip');
    expect(bundle.trip.defaultSplitRule, DefaultSplitRule.equal);
    expect(bundle.members.length, 2);
    expect(bundle.expenses.length, 1);
    expect(bundle.expenses.first.amountPaise, 120000);
    expect(bundle.expenses.first.note, isNull);

    await migratedDb.close();
    await tempDir.delete(recursive: true);
  });

  test('file-backed persistence survives close & reopen + backup replace/merge',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('tk_persist_test_');
    final dbFile = File('${tempDir.path}/tripkhata.sqlite');

    final db1 = AppDatabase(NativeDatabase(dbFile));
    final repo1 = TripRepository(db1);

    await repo1.saveProfile(name: 'Uchit', avatarIndex: 1);
    final tripId = await repo1.createTrip(
      name: 'Udaipur',
      emoji: '🏜️',
      startDate: DateTime.utc(2026, 12, 10),
      endDate: DateTime.utc(2026, 12, 12),
      defaultSplitRule: DefaultSplitRule.equal,
      ownerDisplayName: 'Uchit',
      ownerAvatarIndex: 1,
      extraMembers: [(name: 'Priya', contact: null, isGuest: false)],
    );
    final b1 = await repo1.fetchTripBundle(tripId);
    final now = DateTime.now().toUtc();
    await repo1.saveExpense(
      ExpenseModel(
        id: 'e100',
        tripId: tripId,
        date: DateTime.utc(2026, 12, 10),
        amountPaise: 50000,
        description: 'Fort tickets',
        category: ExpenseCategory.tickets,
        paymentMode: PaymentMode.cash,
        splitType: SplitType.equal,
        payers: [PayerEntry(memberId: b1!.members[0].id, amountPaise: 50000)],
        splits: [
          SplitEntry(memberId: b1.members[0].id, amountPaise: 25000),
          SplitEntry(memberId: b1.members[1].id, amountPaise: 25000),
        ],
        createdAt: now,
        updatedAt: now,
        createdBy: b1.members[0].id,
        updatedBy: b1.members[0].id,
      ),
    );
    final backup = await repo1.exportBackup(appVersion: '1.0.0+1');
    await db1.close();

    // Reopen fresh instance against same SQLite file
    final db2 = AppDatabase(NativeDatabase(dbFile));
    final repo2 = TripRepository(db2);
    final reopened = await repo2.fetchTripBundle(tripId);
    expect(reopened, isNotNull);
    expect(reopened!.expenses.single.description, 'Fort tickets');
    expect((await repo2.getPrefs())?.profileName, 'Uchit');

    // Wipe and restore via Replace
    await repo2.deleteTrip(tripId);
    expect(await repo2.fetchAllTripBundles(), isEmpty);
    await repo2.restoreBackup(
      payload: backup,
      mode: BackupImportMode.replace,
    );
    final restored = await repo2.fetchTripBundle(tripId);
    expect(restored, isNotNull);
    expect(restored!.expenses.single.amountPaise, 50000);

    // Create another trip, then Merge backup -> both trips exist
    final trip2Id = await repo2.createTrip(
      name: 'Kutch',
      emoji: '🏕️',
      startDate: DateTime.utc(2026, 12, 20),
      endDate: DateTime.utc(2026, 12, 21),
      defaultSplitRule: DefaultSplitRule.equal,
      ownerDisplayName: 'Uchit',
      ownerAvatarIndex: 1,
      extraMembers: [(name: 'Amit', contact: null, isGuest: false)],
    );
    await repo2.restoreBackup(payload: backup, mode: BackupImportMode.merge);
    final all = await repo2.fetchAllTripBundles();
    expect(all.map((b) => b.trip.id), containsAll([tripId, trip2Id]));

    await db2.close();
    await tempDir.delete(recursive: true);
  });
}
