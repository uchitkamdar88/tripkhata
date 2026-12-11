import '../models/enums.dart';
import '../models/trip_models.dart';

/// Current backup JSON schema version.
const int kBackupSchemaVersion = 1;

enum BackupImportMode {
  replace,
  merge,
}

class TripBackupBundle {
  const TripBackupBundle({
    required this.trip,
    required this.members,
    required this.expenses,
    required this.settlements,
  });

  final TripModel trip;
  final List<MemberModel> members;
  final List<ExpenseModel> expenses;
  final List<SettlementModel> settlements;
}

class BackupPayload {
  const BackupPayload({
    required this.schemaVersion,
    required this.exportedAt,
    required this.appVersion,
    this.profile,
    required this.trips,
  });

  final int schemaVersion;
  final DateTime exportedAt;
  final String appVersion;
  final LocalProfile? profile;
  final List<TripBackupBundle> trips;

  int get tripCount => trips.length;
  int get memberCount =>
      trips.fold<int>(0, (sum, t) => sum + t.members.length);
  int get expenseCount =>
      trips.fold<int>(0, (sum, t) => sum + t.expenses.length);
  int get settlementCount =>
      trips.fold<int>(0, (sum, t) => sum + t.settlements.length);
}

class BackupException implements Exception {
  const BackupException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Pure-Dart serializer/validator for versioned JSON backups.
class BackupSerializer {
  const BackupSerializer._();

  static Map<String, Object?> toJsonMap(BackupPayload payload) {
    return {
      'schemaVersion': payload.schemaVersion,
      'exportedAt': payload.exportedAt.toUtc().toIso8601String(),
      'appVersion': payload.appVersion,
      'profile': payload.profile == null
          ? null
          : {
              'name': payload.profile!.name,
              'avatarIndex': payload.profile!.avatarIndex,
              'createdAt': payload.profile!.createdAt.toUtc().toIso8601String(),
            },
      'trips': [
        for (final bundle in payload.trips)
          {
            'trip': {
              'id': bundle.trip.id,
              'name': bundle.trip.name,
              'destination': bundle.trip.destination,
              'emoji': bundle.trip.emoji,
              'startDate':
                  normalizeCalendarDate(bundle.trip.startDate).toIso8601String(),
              'endDate':
                  normalizeCalendarDate(bundle.trip.endDate).toIso8601String(),
              'defaultSplitRule': bundle.trip.defaultSplitRule.name,
              'isEnded': bundle.trip.isEnded,
              'endedAt': bundle.trip.endedAt?.toUtc().toIso8601String(),
              'createdAt': bundle.trip.createdAt.toUtc().toIso8601String(),
              'updatedAt': bundle.trip.updatedAt.toUtc().toIso8601String(),
            },
            'members': [
              for (final m in bundle.members)
                {
                  'id': m.id,
                  'tripId': m.tripId,
                  'name': m.name,
                  'contact': m.contact,
                  'isOwner': m.isOwner,
                  'isGuest': m.isGuest,
                  'avatarColorIndex': m.avatarColorIndex,
                  'createdAt': m.createdAt.toUtc().toIso8601String(),
                },
            ],
            'expenses': [
              for (final e in bundle.expenses)
                {
                  'id': e.id,
                  'tripId': e.tripId,
                  'date': normalizeCalendarDate(e.date).toIso8601String(),
                  'amountPaise': e.amountPaise,
                  'description': e.description,
                  'category': e.category.name,
                  'paymentMode': e.paymentMode.name,
                  'note': e.note,
                  'receiptPath': e.receiptPath,
                  'splitType': e.splitType.name,
                  'payers': [
                    for (final p in e.payers)
                      {'memberId': p.memberId, 'amountPaise': p.amountPaise},
                  ],
                  'splits': [
                    for (final s in e.splits)
                      {
                        'memberId': s.memberId,
                        'amountPaise': s.amountPaise,
                        'inputValue': s.inputValue,
                      },
                  ],
                  'createdAt': e.createdAt.toUtc().toIso8601String(),
                  'updatedAt': e.updatedAt.toUtc().toIso8601String(),
                  'createdBy': e.createdBy,
                  'updatedBy': e.updatedBy,
                },
            ],
            'settlements': [
              for (final s in bundle.settlements)
                {
                  'id': s.id,
                  'tripId': s.tripId,
                  'fromMemberId': s.fromMemberId,
                  'toMemberId': s.toMemberId,
                  'amountPaise': s.amountPaise,
                  'status': s.status.name,
                  'paidAt': s.paidAt?.toUtc().toIso8601String(),
                  'createdAt': s.createdAt.toUtc().toIso8601String(),
                },
            ],
          },
      ],
    };
  }

  static BackupPayload fromJsonMap(Map<String, Object?> root) {
    final schemaVersion = root['schemaVersion'];
    if (schemaVersion is! int || schemaVersion < 1) {
      throw const BackupException(
        'Invalid backup file: missing or invalid schema version.',
      );
    }
    if (schemaVersion > kBackupSchemaVersion) {
      throw BackupException(
        'This backup was created by a newer TripKhata version (schema v$schemaVersion). Please update the app before restoring.',
      );
    }

    final exportedAtRaw = root['exportedAt'];
    if (exportedAtRaw is! String) {
      throw const BackupException('Invalid backup file: missing export timestamp.');
    }
    final exportedAt = DateTime.tryParse(exportedAtRaw);
    if (exportedAt == null) {
      throw const BackupException('Invalid backup file: corrupt export timestamp.');
    }

    final appVersion = root['appVersion'] is String
        ? root['appVersion']! as String
        : 'unknown';

    LocalProfile? profile;
    final profileRaw = root['profile'];
    if (profileRaw != null) {
      if (profileRaw is! Map<String, Object?>) {
        throw const BackupException('Invalid backup file: corrupt profile section.');
      }
      final pName = _reqString(profileRaw, 'name');
      final pAvatar = _reqInt(profileRaw, 'avatarIndex');
      final pCreated = _reqDate(profileRaw, 'createdAt');
      profile = LocalProfile(name: pName, avatarIndex: pAvatar, createdAt: pCreated);
    }

    final tripsRaw = root['trips'];
    if (tripsRaw is! List<Object?>) {
      throw const BackupException('Invalid backup file: missing trips list.');
    }

    final bundles = <TripBackupBundle>[];
    for (final item in tripsRaw) {
      if (item is! Map<String, Object?>) {
        throw const BackupException('Invalid backup file: corrupt trip entry.');
      }
      final tripMap = _reqMap(item, 'trip');
      final trip = TripModel(
        id: _reqString(tripMap, 'id'),
        name: _reqString(tripMap, 'name'),
        destination: tripMap['destination'] as String?,
        emoji: _reqString(tripMap, 'emoji'),
        startDate: normalizeCalendarDate(_reqDate(tripMap, 'startDate')),
        endDate: normalizeCalendarDate(_reqDate(tripMap, 'endDate')),
        defaultSplitRule: DefaultSplitRule.values.firstWhere(
          (e) => e.name == tripMap['defaultSplitRule'],
          orElse: () => DefaultSplitRule.equal,
        ),
        isEnded: _reqBool(tripMap, 'isEnded'),
        endedAt: _optDate(tripMap, 'endedAt'),
        createdAt: _reqDate(tripMap, 'createdAt'),
        updatedAt: _reqDate(tripMap, 'updatedAt'),
      );

      final membersRaw = _reqList(item, 'members');
      final members = <MemberModel>[];
      final memberIds = <String>{};
      for (final mItem in membersRaw) {
        if (mItem is! Map<String, Object?>) {
          throw const BackupException('Corrupt member record in backup.');
        }
        final m = MemberModel(
          id: _reqString(mItem, 'id'),
          tripId: _reqString(mItem, 'tripId'),
          name: _reqString(mItem, 'name'),
          contact: mItem['contact'] as String?,
          isOwner: _reqBool(mItem, 'isOwner'),
          isGuest: _reqBool(mItem, 'isGuest'),
          avatarColorIndex: _reqInt(mItem, 'avatarColorIndex'),
          createdAt: _reqDate(mItem, 'createdAt'),
        );
        memberIds.add(m.id);
        members.add(m);
      }

      final expensesRaw = _reqList(item, 'expenses');
      final expenses = <ExpenseModel>[];
      for (final eItem in expensesRaw) {
        if (eItem is! Map<String, Object?>) {
          throw const BackupException('Corrupt expense record in backup.');
        }
        final amountPaise = _reqInt(eItem, 'amountPaise');
        if (amountPaise <= 0) {
          throw const BackupException('Corrupt expense: amount must be > 0.');
        }

        final payersRaw = _reqList(eItem, 'payers');
        final payers = <PayerEntry>[];
        var payerSum = 0;
        for (final pItem in payersRaw) {
          if (pItem is! Map<String, Object?>) {
            throw const BackupException('Corrupt payer record in backup.');
          }
          final pMemberId = _reqString(pItem, 'memberId');
          final pAmt = _reqInt(pItem, 'amountPaise');
          if (!memberIds.contains(pMemberId) || pAmt <= 0) {
            throw const BackupException('Invalid payer reference or amount.');
          }
          payerSum += pAmt;
          payers.add(PayerEntry(memberId: pMemberId, amountPaise: pAmt));
        }
        if (payerSum != amountPaise) {
          throw const BackupException('Expense payer total mismatch in backup.');
        }

        final splitsRaw = _reqList(eItem, 'splits');
        final splits = <SplitEntry>[];
        var splitSum = 0;
        for (final sItem in splitsRaw) {
          if (sItem is! Map<String, Object?>) {
            throw const BackupException('Corrupt split record in backup.');
          }
          final sMemberId = _reqString(sItem, 'memberId');
          final sAmt = _reqInt(sItem, 'amountPaise');
          if (!memberIds.contains(sMemberId) || sAmt < 0) {
            throw const BackupException('Invalid split reference or amount.');
          }
          splitSum += sAmt;
          splits.add(
            SplitEntry(
              memberId: sMemberId,
              amountPaise: sAmt,
              inputValue: sItem['inputValue'] as int?,
            ),
          );
        }
        if (splitSum != amountPaise) {
          throw const BackupException('Expense split total mismatch in backup.');
        }

        expenses.add(
          ExpenseModel(
            id: _reqString(eItem, 'id'),
            tripId: _reqString(eItem, 'tripId'),
            date: normalizeCalendarDate(_reqDate(eItem, 'date')),
            amountPaise: amountPaise,
            description: _reqString(eItem, 'description'),
            category: ExpenseCategory.fromNameOrDefault(
              _reqString(eItem, 'category'),
            ),
            paymentMode: PaymentMode.fromNameOrDefault(
              _reqString(eItem, 'paymentMode'),
            ),
            note: eItem['note'] as String?,
            receiptPath: eItem['receiptPath'] as String?,
            splitType: SplitType.fromNameOrDefault(
              _reqString(eItem, 'splitType'),
            ),
            payers: payers,
            splits: splits,
            createdAt: _reqDate(eItem, 'createdAt'),
            updatedAt: _reqDate(eItem, 'updatedAt'),
            createdBy: _reqString(eItem, 'createdBy'),
            updatedBy: _reqString(eItem, 'updatedBy'),
          ),
        );
      }

      final settlementsRaw = _reqList(item, 'settlements');
      final settlements = <SettlementModel>[];
      for (final sItem in settlementsRaw) {
        if (sItem is! Map<String, Object?>) {
          throw const BackupException('Corrupt settlement record in backup.');
        }
        final fromId = _reqString(sItem, 'fromMemberId');
        final toId = _reqString(sItem, 'toMemberId');
        final amt = _reqInt(sItem, 'amountPaise');
        if (!memberIds.contains(fromId) || !memberIds.contains(toId) || amt <= 0) {
          throw const BackupException('Invalid settlement entry in backup.');
        }
        settlements.add(
          SettlementModel(
            id: _reqString(sItem, 'id'),
            tripId: _reqString(sItem, 'tripId'),
            fromMemberId: fromId,
            toMemberId: toId,
            amountPaise: amt,
            status: SettlementStatus.values.firstWhere(
              (e) => e.name == sItem['status'],
              orElse: () => SettlementStatus.paid,
            ),
            paidAt: _optDate(sItem, 'paidAt'),
            createdAt: _reqDate(sItem, 'createdAt'),
          ),
        );
      }

      bundles.add(
        TripBackupBundle(
          trip: trip,
          members: members,
          expenses: expenses,
          settlements: settlements,
        ),
      );
    }

    return BackupPayload(
      schemaVersion: schemaVersion,
      exportedAt: exportedAt,
      appVersion: appVersion,
      profile: profile,
      trips: bundles,
    );
  }

  static String _reqString(Map<String, Object?> map, String key) {
    final v = map[key];
    if (v is! String) throw BackupException('Missing or invalid field: $key');
    return v;
  }

  static int _reqInt(Map<String, Object?> map, String key) {
    final v = map[key];
    if (v is! int) throw BackupException('Missing or invalid integer: $key');
    return v;
  }

  static bool _reqBool(Map<String, Object?> map, String key) {
    final v = map[key];
    if (v is! bool) throw BackupException('Missing or invalid boolean: $key');
    return v;
  }

  static DateTime _reqDate(Map<String, Object?> map, String key) {
    final s = _reqString(map, key);
    final dt = DateTime.tryParse(s);
    if (dt == null) throw BackupException('Invalid date in field: $key');
    return dt;
  }

  static DateTime? _optDate(Map<String, Object?> map, String key) {
    final v = map[key];
    if (v == null) return null;
    if (v is! String) throw BackupException('Invalid date in field: $key');
    final dt = DateTime.tryParse(v);
    if (dt == null) throw BackupException('Invalid date in field: $key');
    return dt;
  }

  static Map<String, Object?> _reqMap(Map<String, Object?> map, String key) {
    final v = map[key];
    if (v is! Map<String, Object?>) {
      throw BackupException('Missing or invalid object: $key');
    }
    return v;
  }

  static List<Object?> _reqList(Map<String, Object?> map, String key) {
    final v = map[key];
    if (v is! List<Object?>) {
      throw BackupException('Missing or invalid list: $key');
    }
    return v;
  }
}
