import 'dart:async';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/backup/backup_models.dart';
import '../../domain/engine/validators.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/trip_models.dart';
import '../db/app_database.dart';

class TripRepository {
  TripRepository(this._db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final Uuid _uuid;

  static const String _prefsId = 'singleton';

  String _encodeDate(DateTime d) {
    final n = normalizeCalendarDate(d);
    final y = n.year.toString().padLeft(4, '0');
    final m = n.month.toString().padLeft(2, '0');
    final day = n.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  DateTime _decodeDate(String s) {
    final parts = s.split('-');
    if (parts.length == 3) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y != null && m != null && d != null) {
        return DateTime.utc(y, m, d);
      }
    }
    return normalizeCalendarDate(DateTime.parse(s));
  }

  // ---------------------------------------------------------------------------
  // App Prefs & Local Profile
  // ---------------------------------------------------------------------------

  Future<AppPref?> getPrefs() {
    return (_db.select(_db.appPrefs)
          ..where((t) => t.id.equals(_prefsId)))
        .getSingleOrNull();
  }

  Stream<AppPref?> watchPrefs() {
    return (_db.select(_db.appPrefs)
          ..where((t) => t.id.equals(_prefsId)))
        .watchSingleOrNull();
  }

  Future<void> saveProfile({
    required String name,
    required int avatarIndex,
  }) async {
    final trimmed = name.trim();
    final err = DomainValidators.validateProfileName(trimmed);
    if (err != null) throw ArgumentError(err);

    final now = DateTime.now().toUtc();
    final existing = await getPrefs();
    await _db.into(_db.appPrefs).insertOnConflictUpdate(
          AppPrefsCompanion(
            id: const Value(_prefsId),
            profileName: Value(trimmed),
            profileAvatarIndex: Value(avatarIndex),
            profileCreatedAt: Value(existing?.profileCreatedAt ?? now),
            themeMode: Value(existing?.themeMode ?? 'system'),
            lastBackupAt: Value(existing?.lastBackupAt),
            lastPayerMemberId: Value(existing?.lastPayerMemberId),
            lastCategory: Value(existing?.lastCategory),
            lastPaymentMode: Value(existing?.lastPaymentMode),
            updatedAt: Value(now),
          ),
        );
  }

  Future<void> setThemeMode(String mode) async {
    final now = DateTime.now().toUtc();
    final existing = await getPrefs();
    await _db.into(_db.appPrefs).insertOnConflictUpdate(
          AppPrefsCompanion(
            id: const Value(_prefsId),
            profileName: Value(existing?.profileName),
            profileAvatarIndex: Value(existing?.profileAvatarIndex ?? 0),
            profileCreatedAt: Value(existing?.profileCreatedAt),
            themeMode: Value(mode),
            lastBackupAt: Value(existing?.lastBackupAt),
            lastPayerMemberId: Value(existing?.lastPayerMemberId),
            lastCategory: Value(existing?.lastCategory),
            lastPaymentMode: Value(existing?.lastPaymentMode),
            updatedAt: Value(now),
          ),
        );
  }

  Future<void> recordLastBackup(DateTime timestamp) async {
    final now = DateTime.now().toUtc();
    final existing = await getPrefs();
    await _db.into(_db.appPrefs).insertOnConflictUpdate(
          AppPrefsCompanion(
            id: const Value(_prefsId),
            profileName: Value(existing?.profileName),
            profileAvatarIndex: Value(existing?.profileAvatarIndex ?? 0),
            profileCreatedAt: Value(existing?.profileCreatedAt),
            themeMode: Value(existing?.themeMode ?? 'system'),
            lastBackupAt: Value(timestamp.toUtc()),
            lastPayerMemberId: Value(existing?.lastPayerMemberId),
            lastCategory: Value(existing?.lastCategory),
            lastPaymentMode: Value(existing?.lastPaymentMode),
            updatedAt: Value(now),
          ),
        );
  }

  Future<void> saveQuickExpenseDefaults({
    String? payerMemberId,
    ExpenseCategory? category,
    PaymentMode? paymentMode,
  }) async {
    final now = DateTime.now().toUtc();
    final existing = await getPrefs();
    await _db.into(_db.appPrefs).insertOnConflictUpdate(
          AppPrefsCompanion(
            id: const Value(_prefsId),
            profileName: Value(existing?.profileName),
            profileAvatarIndex: Value(existing?.profileAvatarIndex ?? 0),
            profileCreatedAt: Value(existing?.profileCreatedAt),
            themeMode: Value(existing?.themeMode ?? 'system'),
            lastBackupAt: Value(existing?.lastBackupAt),
            lastPayerMemberId:
                Value(payerMemberId ?? existing?.lastPayerMemberId),
            lastCategory: Value(category?.name ?? existing?.lastCategory),
            lastPaymentMode:
                Value(paymentMode?.name ?? existing?.lastPaymentMode),
            updatedAt: Value(now),
          ),
        );
  }

  // ---------------------------------------------------------------------------
  // Trips & Bundles (Reactive + Transactional)
  // ---------------------------------------------------------------------------

  Stream<List<TripBackupBundle>> watchAllTripBundles() {
    return _watchTables(
      const {
        'trips',
        'members',
        'expenses',
        'expense_payers',
        'expense_splits',
        'settlements',
      },
      fetchAllTripBundles,
    );
  }

  Stream<TripBackupBundle?> watchTripBundle(String tripId) {
    return _watchTables(
      const {
        'trips',
        'members',
        'expenses',
        'expense_payers',
        'expense_splits',
        'settlements',
      },
      () => fetchTripBundle(tripId),
    );
  }

  Stream<T> _watchTables<T>(
    Set<String> tableNames,
    Future<T> Function() loader,
  ) {
    late final StreamController<T> controller;
    StreamSubscription<Set<TableUpdate>>? sub;
    var active = true;

    Future<void> emit() async {
      if (!active) return;
      try {
        final value = await loader();
        if (active && !controller.isClosed) {
          controller.add(value);
        }
      } catch (e, st) {
        if (active && !controller.isClosed) {
          controller.addError(e, st);
        }
      }
    }

    controller = StreamController<T>(
      onListen: () {
        emit();
        sub = _db
            .tableUpdates(TableUpdateQuery.onAllTables(
              [
                _db.trips,
                _db.members,
                _db.expenses,
                _db.expensePayers,
                _db.expenseSplits,
                _db.settlements,
              ],
            ))
            .listen((updates) {
          if (updates.any((u) => tableNames.contains(u.table))) {
            emit();
          }
        });
      },
      onCancel: () async {
        active = false;
        await sub?.cancel();
      },
    );
    return controller.stream;
  }

  Future<List<TripBackupBundle>> fetchAllTripBundles() async {
    final tripRows = await (_db.select(_db.trips)
          ..orderBy([(t) => OrderingTerm.desc(t.startDate)]))
        .get();
    final bundles = <TripBackupBundle>[];
    for (final row in tripRows) {
      final b = await _buildBundleFromTripRow(row);
      bundles.add(b);
    }
    return bundles;
  }

  Future<TripBackupBundle?> fetchTripBundle(String tripId) async {
    final row = await (_db.select(_db.trips)
          ..where((t) => t.id.equals(tripId)))
        .getSingleOrNull();
    if (row == null) return null;
    return _buildBundleFromTripRow(row);
  }

  Future<TripBackupBundle> _buildBundleFromTripRow(Trip row) async {
    final memberRows = await (_db.select(_db.members)
          ..where((m) => m.tripId.equals(row.id))
          ..orderBy([(m) => OrderingTerm.asc(m.createdAt)]))
        .get();
    final expenseRows = await (_db.select(_db.expenses)
          ..where((e) => e.tripId.equals(row.id))
          ..orderBy([
            (e) => OrderingTerm.asc(e.expenseDate),
            (e) => OrderingTerm.asc(e.createdAt),
          ]))
        .get();
    final settlementRows = await (_db.select(_db.settlements)
          ..where((s) => s.tripId.equals(row.id))
          ..orderBy([(s) => OrderingTerm.desc(s.createdAt)]))
        .get();

    final expenseIds = expenseRows.map((e) => e.id).toList();
    final payersByExpense = <String, List<PayerEntry>>{};
    final splitsByExpense = <String, List<SplitEntry>>{};

    if (expenseIds.isNotEmpty) {
      final payerRows = await (_db.select(_db.expensePayers)
            ..where((p) => p.expenseId.isIn(expenseIds)))
          .get();
      for (final p in payerRows) {
        payersByExpense.putIfAbsent(p.expenseId, () => []).add(
              PayerEntry(memberId: p.memberId, amountPaise: p.amountPaise),
            );
      }

      final splitRows = await (_db.select(_db.expenseSplits)
            ..where((s) => s.expenseId.isIn(expenseIds)))
          .get();
      for (final s in splitRows) {
        splitsByExpense.putIfAbsent(s.expenseId, () => []).add(
              SplitEntry(
                memberId: s.memberId,
                amountPaise: s.amountPaise,
                inputValue: s.inputValue,
              ),
            );
      }
    }

    return TripBackupBundle(
      trip: _mapTrip(row),
      members: memberRows.map(_mapMember).toList(),
      expenses: [
        for (final e in expenseRows)
          ExpenseModel(
            id: e.id,
            tripId: e.tripId,
            date: _decodeDate(e.expenseDate),
            amountPaise: e.amountPaise,
            description: e.description,
            category: ExpenseCategory.fromNameOrDefault(e.category),
            paymentMode: PaymentMode.fromNameOrDefault(e.paymentMode),
            note: e.note,
            receiptPath: e.receiptPath,
            splitType: SplitType.fromNameOrDefault(e.splitType),
            payers: payersByExpense[e.id] ?? const [],
            splits: splitsByExpense[e.id] ?? const [],
            createdAt: e.createdAt,
            updatedAt: e.updatedAt,
            createdBy: e.createdBy,
            updatedBy: e.updatedBy,
          ),
      ],
      settlements: settlementRows.map(_mapSettlement).toList(),
    );
  }

  Future<String> createTrip({
    required String name,
    String? destination,
    required String emoji,
    required DateTime startDate,
    required DateTime endDate,
    required DefaultSplitRule defaultSplitRule,
    required String ownerDisplayName,
    required int ownerAvatarIndex,
    required List<({String name, String? contact, bool isGuest})> extraMembers,
  }) async {
    final nameErr = DomainValidators.validateTripName(name);
    if (nameErr != null) throw ArgumentError(nameErr);
    final dateErr = DomainValidators.validateTripDates(startDate, endDate);
    if (dateErr != null) throw ArgumentError(dateErr);
    final countErr =
        DomainValidators.validateMembersCount(1 + extraMembers.length);
    if (countErr != null) throw ArgumentError(countErr);

    final tripId = _uuid.v4();
    final now = DateTime.now().toUtc();

    final seenNames = <String>{ownerDisplayName.trim().toLowerCase()};
    for (final m in extraMembers) {
      final mErr = DomainValidators.validateNewMemberName(
        m.name,
        seenNames,
      );
      if (mErr != null) throw ArgumentError(mErr);
      seenNames.add(m.name.trim().toLowerCase());
    }

    await _db.transaction(() async {
      await _db.into(_db.trips).insert(
            TripsCompanion.insert(
              id: tripId,
              name: name.trim(),
              destination: Value(
                destination?.trim().isEmpty == true ? null : destination?.trim(),
              ),
              emoji: emoji,
              startDate: _encodeDate(startDate),
              endDate: _encodeDate(endDate),
              defaultSplitRule: Value(defaultSplitRule.name),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await _db.into(_db.members).insert(
            MembersCompanion.insert(
              id: _uuid.v4(),
              tripId: tripId,
              name: ownerDisplayName.trim(),
              isOwner: const Value(true),
              isGuest: const Value(false),
              avatarColorIndex: Value(ownerAvatarIndex),
              createdAt: now,
            ),
          );

      for (var i = 0; i < extraMembers.length; i++) {
        final m = extraMembers[i];
        await _db.into(_db.members).insert(
              MembersCompanion.insert(
                id: _uuid.v4(),
                tripId: tripId,
                name: m.name.trim(),
                contact: Value(
                  m.contact?.trim().isEmpty == true ? null : m.contact?.trim(),
                ),
                isOwner: const Value(false),
                isGuest: Value(m.isGuest),
                avatarColorIndex: Value((i + 1) % 6),
                createdAt: now.add(Duration(milliseconds: i + 1)),
              ),
            );
      }
    });

    return tripId;
  }

  Future<void> updateTrip({
    required String tripId,
    required String name,
    String? destination,
    required String emoji,
    required DateTime startDate,
    required DateTime endDate,
    required DefaultSplitRule defaultSplitRule,
  }) async {
    final nameErr = DomainValidators.validateTripName(name);
    if (nameErr != null) throw ArgumentError(nameErr);
    final dateErr = DomainValidators.validateTripDates(startDate, endDate);
    if (dateErr != null) throw ArgumentError(dateErr);

    await _db.transaction(() async {
      final trip = await (_db.select(_db.trips)
            ..where((t) => t.id.equals(tripId)))
          .getSingle();
      if (trip.isEnded) {
        throw StateError('Ended trips are permanently read-only.');
      }

      // Guard: cannot shrink date range to exclude existing expenses.
      final existingExpenses = await (_db.select(_db.expenses)
            ..where((e) => e.tripId.equals(tripId)))
          .get();
      final sNorm = normalizeCalendarDate(startDate);
      final eNorm = normalizeCalendarDate(endDate);
      for (final exp in existingExpenses) {
        final expDate = _decodeDate(exp.expenseDate);
        if (expDate.isBefore(sNorm) || expDate.isAfter(eNorm)) {
          throw StateError(
            'Cannot change trip dates: "${exp.description}" falls outside the new range.',
          );
        }
      }

      await (_db.update(_db.trips)..where((t) => t.id.equals(tripId))).write(
        TripsCompanion(
          name: Value(name.trim()),
          destination: Value(
            destination?.trim().isEmpty == true ? null : destination?.trim(),
          ),
          emoji: Value(emoji),
          startDate: Value(_encodeDate(startDate)),
          endDate: Value(_encodeDate(endDate)),
          defaultSplitRule: Value(defaultSplitRule.name),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
    });
  }

  Future<String> addMember({
    required String tripId,
    required String name,
    String? contact,
    bool isGuest = false,
  }) async {
    return _db.transaction(() async {
      final trip = await (_db.select(_db.trips)
            ..where((t) => t.id.equals(tripId)))
          .getSingle();
      if (trip.isEnded) {
        throw StateError('Cannot add members to an ended trip.');
      }

      final existing = await (_db.select(_db.members)
            ..where((m) => m.tripId.equals(tripId)))
          .get();
      final err = DomainValidators.validateNewMemberName(
        name,
        existing.map((m) => m.name),
      );
      if (err != null) throw ArgumentError(err);

      final id = _uuid.v4();
      await _db.into(_db.members).insert(
            MembersCompanion.insert(
              id: id,
              tripId: tripId,
              name: name.trim(),
              contact: Value(
                contact?.trim().isEmpty == true ? null : contact?.trim(),
              ),
              isOwner: const Value(false),
              isGuest: Value(isGuest),
              avatarColorIndex: Value(existing.length % 6),
              createdAt: DateTime.now().toUtc(),
            ),
          );
      return id;
    });
  }

  Future<void> deleteMember({
    required String tripId,
    required String memberId,
  }) async {
    await _db.transaction(() async {
      final trip = await (_db.select(_db.trips)
            ..where((t) => t.id.equals(tripId)))
          .getSingle();
      if (trip.isEnded) {
        throw StateError('Ended trips cannot be modified.');
      }

      final members = await (_db.select(_db.members)
            ..where((m) => m.tripId.equals(tripId)))
          .get();
      final target = members.firstWhere((m) => m.id == memberId);
      if (target.isOwner) {
        throw StateError('Trip owner cannot be removed.');
      }
      if (members.length <= DomainValidators.minTripMembers) {
        throw StateError('A trip must have at least 2 members.');
      }

      final payerRefs = await (_db.select(_db.expensePayers)
            ..where((p) => p.memberId.equals(memberId)))
          .get();
      final splitRefs = await (_db.select(_db.expenseSplits)
            ..where((s) => s.memberId.equals(memberId)))
          .get();
      final settlementRefs = await (_db.select(_db.settlements)
            ..where((s) =>
                s.fromMemberId.equals(memberId) |
                s.toMemberId.equals(memberId)))
          .get();

      if (payerRefs.isNotEmpty ||
          splitRefs.isNotEmpty ||
          settlementRefs.isNotEmpty) {
        throw StateError(
          '${target.name} has recorded expenses or settlements and cannot be removed.',
        );
      }

      await (_db.delete(_db.members)..where((m) => m.id.equals(memberId))).go();
    });
  }

  Future<void> endTrip(String tripId) async {
    final now = DateTime.now().toUtc();
    await (_db.update(_db.trips)..where((t) => t.id.equals(tripId))).write(
      TripsCompanion(
        isEnded: const Value(true),
        endedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> deleteTrip(String tripId) async {
    await (_db.delete(_db.trips)..where((t) => t.id.equals(tripId))).go();
  }

  // ---------------------------------------------------------------------------
  // Expenses (Atomic Transactions)
  // ---------------------------------------------------------------------------

  Future<void> saveExpense(ExpenseModel expense) async {
    final amtErr = DomainValidators.validateExpenseAmount(expense.amountPaise);
    if (amtErr != null) throw ArgumentError(amtErr);
    final descErr =
        DomainValidators.validateExpenseDescription(expense.description);
    if (descErr != null) throw ArgumentError(descErr);
    final payerErr = DomainValidators.validatePayers(
      totalPaise: expense.amountPaise,
      payers: expense.payers,
    );
    if (payerErr != null) throw ArgumentError(payerErr);
    final splitErr = DomainValidators.validateSplits(
      totalPaise: expense.amountPaise,
      splits: expense.splits,
    );
    if (splitErr != null) throw ArgumentError(splitErr);

    await _db.transaction(() async {
      final tripRow = await (_db.select(_db.trips)
            ..where((t) => t.id.equals(expense.tripId)))
          .getSingle();
      final trip = _mapTrip(tripRow);
      if (trip.isEnded) {
        throw StateError('Ended trips are permanently read-only.');
      }
      final dateErr = DomainValidators.validateExpenseDate(expense.date, trip);
      if (dateErr != null) throw ArgumentError(dateErr);

      await _db.into(_db.expenses).insertOnConflictUpdate(
            ExpensesCompanion(
              id: Value(expense.id),
              tripId: Value(expense.tripId),
              expenseDate: Value(_encodeDate(expense.date)),
              amountPaise: Value(expense.amountPaise),
              description: Value(expense.description.trim()),
              category: Value(expense.category.name),
              paymentMode: Value(expense.paymentMode.name),
              note: Value(
                expense.note?.trim().isEmpty == true
                    ? null
                    : expense.note?.trim(),
              ),
              receiptPath: Value(expense.receiptPath),
              splitType: Value(expense.splitType.name),
              createdAt: Value(expense.createdAt.toUtc()),
              updatedAt: Value(expense.updatedAt.toUtc()),
              createdBy: Value(expense.createdBy),
              updatedBy: Value(expense.updatedBy),
            ),
          );

      await (_db.delete(_db.expensePayers)
            ..where((p) => p.expenseId.equals(expense.id)))
          .go();
      await (_db.delete(_db.expenseSplits)
            ..where((s) => s.expenseId.equals(expense.id)))
          .go();

      for (final p in expense.payers) {
        await _db.into(_db.expensePayers).insert(
              ExpensePayersCompanion.insert(
                id: _uuid.v4(),
                expenseId: expense.id,
                memberId: p.memberId,
                amountPaise: p.amountPaise,
              ),
            );
      }

      for (final s in expense.splits) {
        await _db.into(_db.expenseSplits).insert(
              ExpenseSplitsCompanion.insert(
                id: _uuid.v4(),
                expenseId: expense.id,
                memberId: s.memberId,
                amountPaise: s.amountPaise,
                inputValue: Value(s.inputValue),
              ),
            );
      }

      await (_db.update(_db.trips)..where((t) => t.id.equals(expense.tripId)))
          .write(TripsCompanion(updatedAt: Value(DateTime.now().toUtc())));
    });
  }

  Future<ExpenseModel?> deleteExpense({
    required String tripId,
    required String expenseId,
  }) async {
    return _db.transaction(() async {
      final trip = await (_db.select(_db.trips)
            ..where((t) => t.id.equals(tripId)))
          .getSingle();
      if (trip.isEnded) {
        throw StateError('Ended trips are permanently read-only.');
      }

      final bundle = await fetchTripBundle(tripId);
      final target = bundle?.expenses
          .where((e) => e.id == expenseId)
          .cast<ExpenseModel?>()
          .firstOrNull;
      if (target == null) return null;

      await (_db.delete(_db.expenses)..where((e) => e.id.equals(expenseId)))
          .go();
      await (_db.update(_db.trips)..where((t) => t.id.equals(tripId)))
          .write(TripsCompanion(updatedAt: Value(DateTime.now().toUtc())));
      return target;
    });
  }

  // ---------------------------------------------------------------------------
  // Settlements
  // ---------------------------------------------------------------------------

  Future<String> recordSettlement({
    required String tripId,
    required String fromMemberId,
    required String toMemberId,
    required int amountPaise,
  }) async {
    if (amountPaise <= 0) {
      throw ArgumentError('Settlement amount must be > ₹0.');
    }
    if (fromMemberId == toMemberId) {
      throw ArgumentError('Payer and receiver cannot be the same member.');
    }

    return _db.transaction(() async {
      final trip = await (_db.select(_db.trips)
            ..where((t) => t.id.equals(tripId)))
          .getSingle();
      if (trip.isEnded) {
        throw StateError('Ended trips are permanently read-only.');
      }

      final now = DateTime.now().toUtc();
      final id = _uuid.v4();
      await _db.into(_db.settlements).insert(
            SettlementsCompanion.insert(
              id: id,
              tripId: tripId,
              fromMemberId: fromMemberId,
              toMemberId: toMemberId,
              amountPaise: amountPaise,
              status: SettlementStatus.paid.name,
              paidAt: Value(now),
              createdAt: now,
            ),
          );
      return id;
    });
  }

  Future<void> deleteSettlement({
    required String tripId,
    required String settlementId,
  }) async {
    await _db.transaction(() async {
      final trip = await (_db.select(_db.trips)
            ..where((t) => t.id.equals(tripId)))
          .getSingle();
      if (trip.isEnded) {
        throw StateError('Ended trips are permanently read-only.');
      }
      await (_db.delete(_db.settlements)
            ..where((s) => s.id.equals(settlementId)))
          .go();
    });
  }

  // ---------------------------------------------------------------------------
  // Backup & Restore (Single Atomic Transaction)
  // ---------------------------------------------------------------------------

  Future<BackupPayload> exportBackup({required String appVersion}) async {
    final prefs = await getPrefs();
    final bundles = await fetchAllTripBundles();
    final now = DateTime.now().toUtc();

    final profile = prefs?.profileName != null
        ? LocalProfile(
            name: prefs!.profileName!,
            avatarIndex: prefs.profileAvatarIndex,
            createdAt: prefs.profileCreatedAt ?? prefs.updatedAt,
          )
        : null;

    return BackupPayload(
      schemaVersion: kBackupSchemaVersion,
      exportedAt: now,
      appVersion: appVersion,
      profile: profile,
      trips: bundles,
    );
  }

  Future<void> restoreBackup({
    required BackupPayload payload,
    required BackupImportMode mode,
  }) async {
    await _db.transaction(() async {
      if (mode == BackupImportMode.replace) {
        await _db.delete(_db.settlements).go();
        await _db.delete(_db.expenseSplits).go();
        await _db.delete(_db.expensePayers).go();
        await _db.delete(_db.expenses).go();
        await _db.delete(_db.members).go();
        await _db.delete(_db.trips).go();
      }

      if (payload.profile != null) {
        final existing = await getPrefs();
        if (mode == BackupImportMode.replace || existing?.profileName == null) {
          await _db.into(_db.appPrefs).insertOnConflictUpdate(
                AppPrefsCompanion(
                  id: const Value(_prefsId),
                  profileName: Value(payload.profile!.name),
                  profileAvatarIndex: Value(payload.profile!.avatarIndex),
                  profileCreatedAt: Value(payload.profile!.createdAt.toUtc()),
                  themeMode: Value(existing?.themeMode ?? 'system'),
                  lastBackupAt: Value(existing?.lastBackupAt),
                  updatedAt: Value(DateTime.now().toUtc()),
                ),
              );
        }
      }

      for (final bundle in payload.trips) {
        await _db.into(_db.trips).insertOnConflictUpdate(
              TripsCompanion(
                id: Value(bundle.trip.id),
                name: Value(bundle.trip.name),
                destination: Value(bundle.trip.destination),
                emoji: Value(bundle.trip.emoji),
                startDate: Value(_encodeDate(bundle.trip.startDate)),
                endDate: Value(_encodeDate(bundle.trip.endDate)),
                defaultSplitRule: Value(bundle.trip.defaultSplitRule.name),
                isEnded: Value(bundle.trip.isEnded),
                endedAt: Value(bundle.trip.endedAt?.toUtc()),
                createdAt: Value(bundle.trip.createdAt.toUtc()),
                updatedAt: Value(bundle.trip.updatedAt.toUtc()),
              ),
            );

        for (final m in bundle.members) {
          await _db.into(_db.members).insertOnConflictUpdate(
                MembersCompanion(
                  id: Value(m.id),
                  tripId: Value(m.tripId),
                  name: Value(m.name),
                  contact: Value(m.contact),
                  isOwner: Value(m.isOwner),
                  isGuest: Value(m.isGuest),
                  avatarColorIndex: Value(m.avatarColorIndex),
                  createdAt: Value(m.createdAt.toUtc()),
                ),
              );
        }

        for (final e in bundle.expenses) {
          await _db.into(_db.expenses).insertOnConflictUpdate(
                ExpensesCompanion(
                  id: Value(e.id),
                  tripId: Value(e.tripId),
                  expenseDate: Value(_encodeDate(e.date)),
                  amountPaise: Value(e.amountPaise),
                  description: Value(e.description),
                  category: Value(e.category.name),
                  paymentMode: Value(e.paymentMode.name),
                  note: Value(e.note),
                  receiptPath: Value(e.receiptPath),
                  splitType: Value(e.splitType.name),
                  createdAt: Value(e.createdAt.toUtc()),
                  updatedAt: Value(e.updatedAt.toUtc()),
                  createdBy: Value(e.createdBy),
                  updatedBy: Value(e.updatedBy),
                ),
              );

          await (_db.delete(_db.expensePayers)
                ..where((p) => p.expenseId.equals(e.id)))
              .go();
          await (_db.delete(_db.expenseSplits)
                ..where((s) => s.expenseId.equals(e.id)))
              .go();

          for (final p in e.payers) {
            await _db.into(_db.expensePayers).insert(
                  ExpensePayersCompanion.insert(
                    id: _uuid.v4(),
                    expenseId: e.id,
                    memberId: p.memberId,
                    amountPaise: p.amountPaise,
                  ),
                );
          }
          for (final s in e.splits) {
            await _db.into(_db.expenseSplits).insert(
                  ExpenseSplitsCompanion.insert(
                    id: _uuid.v4(),
                    expenseId: e.id,
                    memberId: s.memberId,
                    amountPaise: s.amountPaise,
                    inputValue: Value(s.inputValue),
                  ),
                );
          }
        }

        for (final s in bundle.settlements) {
          await _db.into(_db.settlements).insertOnConflictUpdate(
                SettlementsCompanion(
                  id: Value(s.id),
                  tripId: Value(s.tripId),
                  fromMemberId: Value(s.fromMemberId),
                  toMemberId: Value(s.toMemberId),
                  amountPaise: Value(s.amountPaise),
                  status: Value(s.status.name),
                  paidAt: Value(s.paidAt?.toUtc()),
                  createdAt: Value(s.createdAt.toUtc()),
                ),
              );
        }
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Row Mappers
  // ---------------------------------------------------------------------------

  TripModel _mapTrip(Trip row) {
    return TripModel(
      id: row.id,
      name: row.name,
      destination: row.destination,
      emoji: row.emoji,
      startDate: _decodeDate(row.startDate),
      endDate: _decodeDate(row.endDate),
      defaultSplitRule: DefaultSplitRule.values.firstWhere(
        (e) => e.name == row.defaultSplitRule,
        orElse: () => DefaultSplitRule.equal,
      ),
      isEnded: row.isEnded,
      endedAt: row.endedAt,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  MemberModel _mapMember(Member row) {
    return MemberModel(
      id: row.id,
      tripId: row.tripId,
      name: row.name,
      contact: row.contact,
      isOwner: row.isOwner,
      isGuest: row.isGuest,
      avatarColorIndex: row.avatarColorIndex,
      createdAt: row.createdAt,
    );
  }

  SettlementModel _mapSettlement(Settlement row) {
    return SettlementModel(
      id: row.id,
      tripId: row.tripId,
      fromMemberId: row.fromMemberId,
      toMemberId: row.toMemberId,
      amountPaise: row.amountPaise,
      status: SettlementStatus.values.firstWhere(
        (e) => e.name == row.status,
        orElse: () => SettlementStatus.paid,
      ),
      paidAt: row.paidAt,
      createdAt: row.createdAt,
    );
  }
}
