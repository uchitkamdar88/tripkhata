import '../models/accounting_models.dart';
import '../models/enums.dart';
import '../models/trip_models.dart';

/// Pure-Dart accounting & greedy settlement engine.
///
/// Computes per-member totals, balances, minimal transfers, insights,
/// and enforces strict accounting invariants.
class AccountingEngine {
  const AccountingEngine._();

  static TripAccountingSummary computeSummary({
    required TripModel trip,
    required List<MemberModel> members,
    required List<ExpenseModel> expenses,
    required List<SettlementModel> settlements,
  }) {
    final paidMap = <String, int>{for (final m in members) m.id: 0};
    final shareMap = <String, int>{for (final m in members) m.id: 0};
    final settledOutMap = <String, int>{for (final m in members) m.id: 0};
    final settledInMap = <String, int>{for (final m in members) m.id: 0};

    final categoryTotals = <ExpenseCategory, int>{};
    final dailyTotals = <DateTime, int>{
      for (final d in trip.allDays) d: 0,
    };

    var totalSpendPaise = 0;

    for (final exp in expenses) {
      if (exp.amountPaise <= 0) {
        throw StateError('Invalid non-positive expense amount: ${exp.id}');
      }
      totalSpendPaise += exp.amountPaise;

      var expPaidSum = 0;
      for (final payer in exp.payers) {
        if (payer.amountPaise < 0) {
          throw StateError('Negative payer contribution in ${exp.id}');
        }
        paidMap[payer.memberId] =
            (paidMap[payer.memberId] ?? 0) + payer.amountPaise;
        expPaidSum += payer.amountPaise;
      }
      if (expPaidSum != exp.amountPaise) {
        throw StateError(
          'Expense ${exp.id} payers sum ($expPaidSum) != amount (${exp.amountPaise})',
        );
      }

      var expSplitSum = 0;
      for (final split in exp.splits) {
        if (split.amountPaise < 0) {
          throw StateError('Negative split allocation in ${exp.id}');
        }
        shareMap[split.memberId] =
            (shareMap[split.memberId] ?? 0) + split.amountPaise;
        expSplitSum += split.amountPaise;
      }
      if (expSplitSum != exp.amountPaise) {
        throw StateError(
          'Expense ${exp.id} splits sum ($expSplitSum) != amount (${exp.amountPaise})',
        );
      }

      categoryTotals[exp.category] =
          (categoryTotals[exp.category] ?? 0) + exp.amountPaise;

      final dayKey = normalizeCalendarDate(exp.date);
      dailyTotals[dayKey] = (dailyTotals[dayKey] ?? 0) + exp.amountPaise;
    }

    var totalSettledTransferPaise = 0;
    for (final s in settlements) {
      if (s.status == SettlementStatus.paid && s.amountPaise > 0) {
        settledOutMap[s.fromMemberId] =
            (settledOutMap[s.fromMemberId] ?? 0) + s.amountPaise;
        settledInMap[s.toMemberId] =
            (settledInMap[s.toMemberId] ?? 0) + s.amountPaise;
        totalSettledTransferPaise += s.amountPaise;
      }
    }

    // Collect all member IDs (known members + any referenced IDs).
    final allMemberIds = <String>{
      ...members.map((m) => m.id),
      ...paidMap.keys,
      ...shareMap.keys,
      ...settledOutMap.keys,
      ...settledInMap.keys,
    };

    final memberBalances = <String, MemberBalance>{};
    final remainingNets = <String, int>{};

    for (final id in allMemberIds) {
      final paid = paidMap[id] ?? 0;
      final share = shareMap[id] ?? 0;
      final net = paid - share;
      final outAmt = settledOutMap[id] ?? 0;
      final inAmt = settledInMap[id] ?? 0;
      final remNet = net + outAmt - inAmt;

      memberBalances[id] = MemberBalance(
        memberId: id,
        totalPaidPaise: paid,
        totalSharePaise: share,
        netPaise: net,
        settledOutPaise: outAmt,
        settledInPaise: inAmt,
        remainingNetPaise: remNet,
      );
      remainingNets[id] = remNet;
    }

    final suggestedTransfers = computeGreedySettlements(remainingNets);
    final totalPendingTransferPaise = suggestedTransfers.fold<int>(
      0,
      (sum, t) => sum + t.amountPaise,
    );

    final groupAveragePaise =
        members.isEmpty ? 0 : (totalSpendPaise / members.length).round();

    final insights = _computeInsights(
      trip: trip,
      totalSpendPaise: totalSpendPaise,
      groupAveragePaise: groupAveragePaise,
      categoryTotals: categoryTotals,
      dailyTotals: dailyTotals,
      paidMap: paidMap,
    );

    final summary = TripAccountingSummary(
      totalSpendPaise: totalSpendPaise,
      groupAveragePaise: groupAveragePaise,
      memberBalances: memberBalances,
      suggestedTransfers: suggestedTransfers,
      totalPendingTransferPaise: totalPendingTransferPaise,
      totalSettledTransferPaise: totalSettledTransferPaise,
      insights: insights,
    );

    assert(() {
      verifyInvariants(summary);
      return true;
    }());

    return summary;
  }

  /// Greedy settlement solver: repeatedly pairs largest creditor with largest debtor.
  static List<SuggestedTransfer> computeGreedySettlements(
    Map<String, int> netBalancesPaise,
  ) {
    final creditors = <_BalanceNode>[];
    final debtors = <_BalanceNode>[];

    for (final entry in netBalancesPaise.entries) {
      if (entry.value > 0) {
        creditors.add(_BalanceNode(entry.key, entry.value));
      } else if (entry.value < 0) {
        debtors.add(_BalanceNode(entry.key, -entry.value));
      }
    }

    final transfers = <SuggestedTransfer>[];

    while (creditors.isNotEmpty && debtors.isNotEmpty) {
      creditors.sort((a, b) {
        final cmp = b.amount.compareTo(a.amount);
        return cmp != 0 ? cmp : a.memberId.compareTo(b.memberId);
      });
      debtors.sort((a, b) {
        final cmp = b.amount.compareTo(a.amount);
        return cmp != 0 ? cmp : a.memberId.compareTo(b.memberId);
      });

      final creditor = creditors.first;
      final debtor = debtors.first;
      final transferAmount =
          creditor.amount < debtor.amount ? creditor.amount : debtor.amount;

      if (transferAmount > 0 && debtor.memberId != creditor.memberId) {
        transfers.add(
          SuggestedTransfer(
            fromMemberId: debtor.memberId,
            toMemberId: creditor.memberId,
            amountPaise: transferAmount,
          ),
        );
      }

      creditor.amount -= transferAmount;
      debtor.amount -= transferAmount;

      if (creditor.amount == 0) creditors.removeAt(0);
      if (debtor.amount == 0) debtors.removeAt(0);
    }

    return transfers;
  }

  /// Verifies all mathematical accounting invariants; throws [StateError] on any violation.
  static void verifyInvariants(TripAccountingSummary summary) {
    var totalPaid = 0;
    var totalShares = 0;
    var sumRawNet = 0;
    var sumRemainingNet = 0;
    final simulatedAfterSettlements = <String, int>{};

    for (final b in summary.memberBalances.values) {
      if (b.totalPaidPaise < 0 || b.totalSharePaise < 0) {
        throw StateError('Negative total paid or share for ${b.memberId}');
      }
      totalPaid += b.totalPaidPaise;
      totalShares += b.totalSharePaise;
      sumRawNet += b.netPaise;
      sumRemainingNet += b.remainingNetPaise;
      simulatedAfterSettlements[b.memberId] = b.remainingNetPaise;
    }

    if (totalPaid != summary.totalSpendPaise) {
      throw StateError(
        'Total paid ($totalPaid) != total spend (${summary.totalSpendPaise})',
      );
    }
    if (totalShares != summary.totalSpendPaise) {
      throw StateError(
        'Total shares ($totalShares) != total spend (${summary.totalSpendPaise})',
      );
    }
    if (sumRawNet != 0) {
      throw StateError('Sum of raw nets ($sumRawNet) != 0');
    }
    if (sumRemainingNet != 0) {
      throw StateError('Sum of remaining nets ($sumRemainingNet) != 0');
    }

    for (final t in summary.suggestedTransfers) {
      if (t.amountPaise <= 0) {
        throw StateError('Non-positive suggested transfer: ${t.amountPaise}');
      }
      if (t.fromMemberId == t.toMemberId) {
        throw StateError('Self-transfer detected: ${t.fromMemberId}');
      }
      simulatedAfterSettlements[t.fromMemberId] =
          (simulatedAfterSettlements[t.fromMemberId] ?? 0) + t.amountPaise;
      simulatedAfterSettlements[t.toMemberId] =
          (simulatedAfterSettlements[t.toMemberId] ?? 0) - t.amountPaise;
    }

    for (final entry in simulatedAfterSettlements.entries) {
      if (entry.value != 0) {
        throw StateError(
          'Settlements failed to clear balance for ${entry.key}: ${entry.value}',
        );
      }
    }
  }

  static TripInsights _computeInsights({
    required TripModel trip,
    required int totalSpendPaise,
    required int groupAveragePaise,
    required Map<ExpenseCategory, int> categoryTotals,
    required Map<DateTime, int> dailyTotals,
    required Map<String, int> paidMap,
  }) {
    final totalDays = trip.totalDays > 0 ? trip.totalDays : 1;
    final expenseDaysCount =
        dailyTotals.values.where((amount) => amount > 0).length;
    final avgSpendPerDayPaise =
        totalSpendPaise == 0 ? 0 : (totalSpendPaise / totalDays).round();

    DateTime? mostExpensiveDay;
    var mostExpensiveDayAmount = 0;
    for (final entry in dailyTotals.entries) {
      if (entry.value > mostExpensiveDayAmount) {
        mostExpensiveDayAmount = entry.value;
        mostExpensiveDay = entry.key;
      }
    }

    ExpenseCategory? topCategory;
    var topCategoryAmount = 0;
    for (final entry in categoryTotals.entries) {
      if (entry.value > topCategoryAmount) {
        topCategoryAmount = entry.value;
        topCategory = entry.key;
      }
    }

    String? biggestSpenderId;
    var biggestSpenderAmount = 0;
    for (final entry in paidMap.entries) {
      if (entry.value > biggestSpenderAmount) {
        biggestSpenderAmount = entry.value;
        biggestSpenderId = entry.key;
      }
    }

    return TripInsights(
      totalSpendPaise: totalSpendPaise,
      groupAveragePaise: groupAveragePaise,
      expenseDaysCount: expenseDaysCount,
      totalDaysCount: totalDays,
      avgSpendPerDayPaise: avgSpendPerDayPaise,
      mostExpensiveDay: mostExpensiveDay,
      mostExpensiveDayAmountPaise: mostExpensiveDayAmount,
      topCategory: topCategory,
      topCategoryAmountPaise: topCategoryAmount,
      biggestSpenderMemberId: biggestSpenderId,
      biggestSpenderAmountPaise: biggestSpenderAmount,
      categoryTotalsPaise: Map.unmodifiable(categoryTotals),
      dailyTotalsPaise: Map.unmodifiable(dailyTotals),
    );
  }
}

class _BalanceNode {
  _BalanceNode(this.memberId, this.amount);
  final String memberId;
  int amount;
}
