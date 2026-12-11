import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tripkhata/domain/backup/backup_models.dart';
import 'package:tripkhata/domain/engine/accounting_engine.dart';
import 'package:tripkhata/domain/engine/inr_formatter.dart';
import 'package:tripkhata/domain/engine/split_calculator.dart';
import 'package:tripkhata/domain/engine/validators.dart';
import 'package:tripkhata/domain/models/accounting_models.dart';
import 'package:tripkhata/domain/models/enums.dart';
import 'package:tripkhata/domain/models/trip_models.dart';

void main() {
  final now = DateTime.utc(2026, 12, 12, 10, 0);
  final baseTrip = TripModel(
    id: 'trip-1',
    name: 'Goa Beach Escape',
    destination: 'North Goa',
    emoji: '🏖️',
    startDate: DateTime.utc(2026, 12, 12),
    endDate: DateTime.utc(2026, 12, 16),
    defaultSplitRule: DefaultSplitRule.equal,
    isEnded: false,
    createdAt: now,
    updatedAt: now,
  );

  List<MemberModel> makeMembers(int count) {
    return List.generate(
      count,
      (i) => MemberModel(
        id: 'm$i',
        tripId: baseTrip.id,
        name: 'Member $i',
        isOwner: i == 0,
        isGuest: false,
        avatarColorIndex: i,
        createdAt: now,
      ),
    );
  }

  group('InrFormatter', () {
    test('formats Indian grouping and paise accurately', () {
      expect(InrFormatter.format(0), '₹0');
      expect(InrFormatter.format(50), '₹0.50');
      expect(InrFormatter.format(100), '₹1');
      expect(InrFormatter.format(12345675), '₹1,23,456.75');
      expect(InrFormatter.format(2465000), '₹24,650');
      expect(InrFormatter.format(-125000), '-₹1,250');
      expect(InrFormatter.formatSigned(145000), '+₹1,450');
      expect(InrFormatter.formatSigned(-145000), '-₹1,450');
      expect(InrFormatter.formatSigned(0), '₹0');
      // Huge amount (₹99,99,99,999.99) without precision loss
      expect(InrFormatter.format(99999999999), '₹99,99,99,999.99');
    });

    test('parses valid and rejects invalid amounts', () {
      expect(InrFormatter.parseToPaise('1,234.50'), 123450);
      expect(InrFormatter.parseToPaise('₹500'), 50000);
      expect(InrFormatter.parseToPaise('42.5'), 4250);
      expect(InrFormatter.parseToPaise('.75'), 75);
      expect(InrFormatter.parseToPaise('0'), 0);
      expect(InrFormatter.parseToPaise('-100'), isNull);
      expect(InrFormatter.parseToPaise('12.345'), isNull);
      expect(InrFormatter.parseToPaise('abc'), isNull);
      expect(InrFormatter.parseToPaise(''), isNull);
    });
  });

  group('SplitCalculator', () {
    test('equal split handles 1, 3, and 7 members with odd paise', () {
      final s1 = SplitCalculator.splitEqual(totalPaise: 999, memberIds: ['a']);
      expect(s1.map((e) => e.amountPaise), [999]);

      final s3 = SplitCalculator.splitEqual(
        totalPaise: 10000,
        memberIds: ['a', 'b', 'c'],
      );
      expect(s3.map((e) => e.amountPaise), [3334, 3333, 3333]);
      expect(s3.fold<int>(0, (s, e) => s + e.amountPaise), 10000);

      final s7 = SplitCalculator.splitEqual(
        totalPaise: 100,
        memberIds: ['1', '2', '3', '4', '5', '6', '7'],
      );
      expect(s7.map((e) => e.amountPaise), [15, 15, 14, 14, 14, 14, 14]);
      expect(s7.fold<int>(0, (s, e) => s + e.amountPaise), 100);
    });

    test('exact split enforces sum == total', () {
      final ok = SplitCalculator.splitExact(
        totalPaise: 50000,
        memberAmountsPaise: {'a': 30000, 'b': 20000},
      );
      expect(ok.map((e) => e.amountPaise), [30000, 20000]);

      expect(
        () => SplitCalculator.splitExact(
          totalPaise: 50000,
          memberAmountsPaise: {'a': 30000, 'b': 19999},
        ),
        throwsArgumentError,
      );
      expect(
        () => SplitCalculator.splitExact(
          totalPaise: 50000,
          memberAmountsPaise: {'a': 60000, 'b': -10000},
        ),
        throwsArgumentError,
      );
    });

    test('percentage split allocates largest remainder exactly', () {
      // 33.33%, 33.33%, 33.34% of 1001 paise
      final res = SplitCalculator.splitPercentage(
        totalPaise: 1001,
        memberBasisPoints: {'a': 3333, 'b': 3333, 'c': 3334},
      );
      expect(res.fold<int>(0, (s, e) => s + e.amountPaise), 1001);
      // 1001 * 3333 / 10000 = 333.6333, * 3334 / 10000 = 333.7334
      expect(res.map((e) => e.amountPaise), [334, 333, 334]);

      expect(
        () => SplitCalculator.splitPercentage(
          totalPaise: 1000,
          memberBasisPoints: {'a': 5000, 'b': 4000},
        ),
        throwsArgumentError,
      );
    });

    test('shares split allocates largest remainder for odd paise', () {
      // 1 : 2 : 4 of 1000 paise (total 7 shares)
      // 1000/7 = 142 rem 6; 2000/7 = 285 rem 5; 4000/7 = 571 rem 3
      // leftover = 1000 - (142 + 285 + 571) = 2 -> goes to rem 6 (a) and rem 5 (b)
      final res = SplitCalculator.splitShares(
        totalPaise: 1000,
        memberShares: {'a': 1, 'b': 2, 'c': 4},
      );
      expect(res.map((e) => e.amountPaise), [143, 286, 571]);
      expect(res.fold<int>(0, (s, e) => s + e.amountPaise), 1000);
    });

    test('rejects zero, negative, or empty inputs', () {
      expect(
        () => SplitCalculator.splitEqual(totalPaise: 0, memberIds: ['a']),
        throwsArgumentError,
      );
      expect(
        () => SplitCalculator.splitEqual(totalPaise: -500, memberIds: ['a']),
        throwsArgumentError,
      );
      expect(
        () => SplitCalculator.splitEqual(totalPaise: 500, memberIds: []),
        throwsArgumentError,
      );
    });
  });

  group('AccountingEngine & Settlements', () {
    test('multi-payer + unequal split distinguishes actual share from group avg', () {
      final members = makeMembers(3);
      final exp = ExpenseModel(
        id: 'e1',
        tripId: baseTrip.id,
        date: DateTime.utc(2026, 12, 12),
        amountPaise: 30000, // ₹300
        description: 'Dinner',
        category: ExpenseCategory.food,
        paymentMode: PaymentMode.upi,
        splitType: SplitType.exact,
        payers: const [
          PayerEntry(memberId: 'm0', amountPaise: 20000),
          PayerEntry(memberId: 'm1', amountPaise: 10000),
        ],
        splits: const [
          SplitEntry(memberId: 'm0', amountPaise: 5000),
          SplitEntry(memberId: 'm1', amountPaise: 10000),
          SplitEntry(memberId: 'm2', amountPaise: 15000),
        ],
        createdAt: now,
        updatedAt: now,
        createdBy: 'm0',
        updatedBy: 'm0',
      );

      final summary = AccountingEngine.computeSummary(
        trip: baseTrip,
        members: members,
        expenses: [exp],
        settlements: const [],
      );
      AccountingEngine.verifyInvariants(summary);

      expect(summary.totalSpendPaise, 30000);
      expect(summary.groupAveragePaise, 10000);
      expect(summary.memberBalances['m0']!.totalSharePaise, 5000); // not avg!
      expect(summary.memberBalances['m0']!.netPaise, 15000);
      expect(summary.memberBalances['m1']!.netPaise, 0);
      expect(summary.memberBalances['m2']!.netPaise, -15000);
      expect(summary.suggestedTransfers, const [
        SuggestedTransfer(
          fromMemberId: 'm2',
          toMemberId: 'm0',
          amountPaise: 15000,
        ),
      ]);
    });

    test('circular debts cancel out cleanly to zero transfers', () {
      final members = makeMembers(3);
      // m0 pays 100 for m1; m1 pays 100 for m2; m2 pays 100 for m0
      ExpenseModel makeDirect(String id, String payer, String consumer) =>
          ExpenseModel(
            id: id,
            tripId: baseTrip.id,
            date: DateTime.utc(2026, 12, 12),
            amountPaise: 10000,
            description: id,
            category: ExpenseCategory.other,
            paymentMode: PaymentMode.cash,
            splitType: SplitType.exact,
            payers: [PayerEntry(memberId: payer, amountPaise: 10000)],
            splits: [SplitEntry(memberId: consumer, amountPaise: 10000)],
            createdAt: now,
            updatedAt: now,
            createdBy: payer,
            updatedBy: payer,
          );

      final summary = AccountingEngine.computeSummary(
        trip: baseTrip,
        members: members,
        expenses: [
          makeDirect('e1', 'm0', 'm1'),
          makeDirect('e2', 'm1', 'm2'),
          makeDirect('e3', 'm2', 'm0'),
        ],
        settlements: const [],
      );
      AccountingEngine.verifyInvariants(summary);
      expect(summary.suggestedTransfers, isEmpty);
      expect(summary.isFullySettled, isTrue);
    });

    test('5+ members greedy settlement + partial payment reduces remaining transfers', () {
      final members = makeMembers(5);
      final expenses = [
        ExpenseModel(
          id: 'e1',
          tripId: baseTrip.id,
          date: DateTime.utc(2026, 12, 12),
          amountPaise: 840000,
          description: 'Hotel',
          category: ExpenseCategory.stay,
          paymentMode: PaymentMode.card,
          splitType: SplitType.equal,
          payers: const [PayerEntry(memberId: 'm0', amountPaise: 840000)],
          splits: SplitCalculator.splitEqual(
            totalPaise: 840000,
            memberIds: ['m0', 'm1', 'm2', 'm3', 'm4'],
          ),
          createdAt: now,
          updatedAt: now,
          createdBy: 'm0',
          updatedBy: 'm0',
        ),
        ExpenseModel(
          id: 'e2',
          tripId: baseTrip.id,
          date: DateTime.utc(2026, 12, 14),
          amountPaise: 165003, // odd paise ₹1,650.03
          description: 'Cab & Snacks',
          category: ExpenseCategory.transport,
          paymentMode: PaymentMode.upi,
          splitType: SplitType.equal,
          payers: const [PayerEntry(memberId: 'm1', amountPaise: 165003)],
          splits: SplitCalculator.splitEqual(
            totalPaise: 165003,
            memberIds: ['m0', 'm1', 'm2', 'm3', 'm4'],
          ),
          createdAt: now,
          updatedAt: now,
          createdBy: 'm1',
          updatedBy: 'm1',
        ),
      ];

      // Partial payment from m2 to m0 of ₹1,000 (100000 paise)
      final partialSettlement = SettlementModel(
        id: 's1',
        tripId: baseTrip.id,
        fromMemberId: 'm2',
        toMemberId: 'm0',
        amountPaise: 100000,
        status: SettlementStatus.paid,
        paidAt: now,
        createdAt: now,
      );

      final summary = AccountingEngine.computeSummary(
        trip: baseTrip,
        members: members,
        expenses: expenses,
        settlements: [partialSettlement],
      );
      AccountingEngine.verifyInvariants(summary);
      expect(summary.totalSettledTransferPaise, 100000);
      expect(summary.suggestedTransfers, isNotEmpty);
      expect(summary.insights.expenseDaysCount, 2);
      expect(summary.insights.totalDaysCount, 5);
      expect(summary.insights.dailyTotalsPaise[DateTime.utc(2026, 12, 13)], 0);
      expect(summary.insights.topCategory, ExpenseCategory.stay);
      expect(summary.insights.biggestSpenderMemberId, 'm0');
    });

    test('handles empty expenses without division by zero', () {
      final members = makeMembers(2);
      final summary = AccountingEngine.computeSummary(
        trip: baseTrip,
        members: members,
        expenses: const [],
        settlements: const [],
      );
      AccountingEngine.verifyInvariants(summary);
      expect(summary.totalSpendPaise, 0);
      expect(summary.groupAveragePaise, 0);
      expect(summary.insights.avgSpendPerDayPaise, 0);
      expect(summary.insights.mostExpensiveDay, isNull);
      expect(summary.insights.topCategory, isNull);
      expect(summary.insights.biggestSpenderMemberId, isNull);
      expect(summary.suggestedTransfers, isEmpty);
    });
  });

  group('Validators & Trip Status', () {
    test('trip date and name validation rules', () {
      expect(DomainValidators.validateTripName('ab'), isNotNull);
      expect(DomainValidators.validateTripName('Goa'), isNull);
      expect(DomainValidators.validateTripName('ગોવા પ્રવાસ 🏖️'), isNull);
      expect(DomainValidators.validateTripName('a' * 51), isNotNull);

      expect(
        DomainValidators.validateTripDates(
          DateTime.utc(2026, 12, 16),
          DateTime.utc(2026, 12, 12),
        ),
        isNotNull,
      );
      // Exactly 60 days inclusive is valid (Jan 1 to Mar 1 in 2026 = 31 + 28 + 1 = 60)
      expect(
        DomainValidators.validateTripDates(
          DateTime.utc(2026, 1, 1),
          DateTime.utc(2026, 3, 1),
        ),
        isNull,
      );
      // 61 days is rejected
      expect(
        DomainValidators.validateTripDates(
          DateTime.utc(2026, 1, 1),
          DateTime.utc(2026, 3, 2),
        ),
        isNotNull,
      );
    });

    test('duplicate member names and delete-member block', () {
      expect(
        DomainValidators.validateNewMemberName('rahul ', ['You', 'Rahul']),
        isNotNull,
      );
      expect(
        DomainValidators.validateNewMemberName('राहुल', ['You', 'Rahul']),
        isNull,
      );

      final members = makeMembers(2);
      final exp = ExpenseModel(
        id: 'e1',
        tripId: baseTrip.id,
        date: DateTime.utc(2026, 12, 12),
        amountPaise: 5000,
        description: 'Tea',
        category: ExpenseCategory.food,
        paymentMode: PaymentMode.cash,
        splitType: SplitType.equal,
        payers: const [PayerEntry(memberId: 'm0', amountPaise: 5000)],
        splits: const [
          SplitEntry(memberId: 'm0', amountPaise: 2500),
          SplitEntry(memberId: 'm1', amountPaise: 2500),
        ],
        createdAt: now,
        updatedAt: now,
        createdBy: 'm0',
        updatedBy: 'm0',
      );

      expect(
        DomainValidators.canDeleteMember(
          member: members[1],
          expenses: [exp],
          settlements: const [],
        ),
        isFalse,
      );
      expect(
        DomainValidators.canDeleteMember(
          member: members[1],
          expenses: const [],
          settlements: const [],
        ),
        isTrue,
      );
    });

    test('trip lifecycle status transitions and expense date bounds', () {
      expect(baseTrip.statusAt(DateTime.utc(2026, 12, 11)), TripStatus.upcoming);
      expect(baseTrip.statusAt(DateTime.utc(2026, 12, 12)), TripStatus.ongoing);
      expect(baseTrip.statusAt(DateTime.utc(2026, 12, 17)), TripStatus.completed);
      expect(
        baseTrip.copyWith(isEnded: true).statusAt(DateTime.utc(2026, 12, 12)),
        TripStatus.ended,
      );

      expect(
        DomainValidators.validateExpenseDate(DateTime.utc(2026, 12, 11), baseTrip),
        isNotNull,
      );
      expect(
        DomainValidators.validateExpenseDate(DateTime.utc(2026, 12, 14), baseTrip),
        isNull,
      );
      expect(
        DomainValidators.validateExpenseDate(DateTime.utc(2026, 12, 17), baseTrip),
        isNotNull,
      );
    });
  });

  group('BackupSerializer', () {
    test('round-trips full backup payload and rejects corrupt/newer files', () {
      final members = makeMembers(2);
      final payload = BackupPayload(
        schemaVersion: kBackupSchemaVersion,
        exportedAt: now,
        appVersion: '1.0.0+1',
        profile: LocalProfile(
          name: 'Uchit પટેલ 🧳',
          avatarIndex: 2,
          createdAt: now,
        ),
        trips: [
          TripBackupBundle(
            trip: baseTrip,
            members: members,
            expenses: [
              ExpenseModel(
                id: 'e1',
                tripId: baseTrip.id,
                date: DateTime.utc(2026, 12, 13),
                amountPaise: 150000,
                description: 'ચાય અને નાસ્તો',
                category: ExpenseCategory.food,
                paymentMode: PaymentMode.upi,
                splitType: SplitType.equal,
                payers: const [PayerEntry(memberId: 'm0', amountPaise: 150000)],
                splits: const [
                  SplitEntry(memberId: 'm0', amountPaise: 75000),
                  SplitEntry(memberId: 'm1', amountPaise: 75000),
                ],
                createdAt: now,
                updatedAt: now,
                createdBy: 'm0',
                updatedBy: 'm0',
              ),
            ],
            settlements: [
              SettlementModel(
                id: 's1',
                tripId: baseTrip.id,
                fromMemberId: 'm1',
                toMemberId: 'm0',
                amountPaise: 75000,
                status: SettlementStatus.paid,
                paidAt: now,
                createdAt: now,
              ),
            ],
          ),
        ],
      );

      final encoded = jsonEncode(BackupSerializer.toJsonMap(payload));
      final decodedMap = jsonDecode(encoded) as Map<String, Object?>;
      final restored = BackupSerializer.fromJsonMap(decodedMap);

      expect(restored.schemaVersion, kBackupSchemaVersion);
      expect(restored.profile?.name, 'Uchit પટેલ 🧳');
      expect(restored.tripCount, 1);
      expect(restored.memberCount, 2);
      expect(restored.expenseCount, 1);
      expect(restored.settlementCount, 1);
      expect(restored.trips.first.expenses.first.description, 'ચાય અને નાસ્તો');

      // Newer schema version rejected
      final newer = Map<String, Object?>.from(decodedMap)
        ..['schemaVersion'] = kBackupSchemaVersion + 1;
      expect(
        () => BackupSerializer.fromJsonMap(newer),
        throwsA(isA<BackupException>()),
      );

      // Corrupt missing trips rejected
      final corrupt = Map<String, Object?>.from(decodedMap)..remove('trips');
      expect(
        () => BackupSerializer.fromJsonMap(corrupt),
        throwsA(isA<BackupException>()),
      );
    });
  });
}
