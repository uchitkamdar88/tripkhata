import 'enums.dart';

/// Per-member financial ledger summary (all amounts in integer paise).
class MemberBalance {
  const MemberBalance({
    required this.memberId,
    required this.totalPaidPaise,
    required this.totalSharePaise,
    required this.netPaise,
    required this.settledOutPaise,
    required this.settledInPaise,
    required this.remainingNetPaise,
  });

  final String memberId;

  /// Total paid toward shared expenses.
  final int totalPaidPaise;

  /// Actual cost consumed by this member across all shared expenses.
  final int totalSharePaise;

  /// Net balance before recorded settlements: Paid - Share.
  /// Positive = owed back (+ receives); Negative = owes (-).
  final int netPaise;

  /// Total already paid by this member in recorded settlements.
  final int settledOutPaise;

  /// Total already received by this member in recorded settlements.
  final int settledInPaise;

  /// Remaining unsettled net balance after recorded paid settlements.
  final int remainingNetPaise;
}

/// A suggested minimal settlement transfer produced by the greedy solver.
class SuggestedTransfer {
  const SuggestedTransfer({
    required this.fromMemberId,
    required this.toMemberId,
    required this.amountPaise,
  });

  final String fromMemberId;
  final String toMemberId;
  final int amountPaise;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SuggestedTransfer &&
          fromMemberId == other.fromMemberId &&
          toMemberId == other.toMemberId &&
          amountPaise == other.amountPaise;

  @override
  int get hashCode => Object.hash(fromMemberId, toMemberId, amountPaise);
}

/// Trip-wide insights and analytics (all amounts in integer paise).
class TripInsights {
  const TripInsights({
    required this.totalSpendPaise,
    required this.groupAveragePaise,
    required this.expenseDaysCount,
    required this.totalDaysCount,
    required this.avgSpendPerDayPaise,
    this.mostExpensiveDay,
    required this.mostExpensiveDayAmountPaise,
    this.topCategory,
    required this.topCategoryAmountPaise,
    this.biggestSpenderMemberId,
    required this.biggestSpenderAmountPaise,
    required this.categoryTotalsPaise,
    required this.dailyTotalsPaise,
  });

  final int totalSpendPaise;
  final int groupAveragePaise;
  final int expenseDaysCount;
  final int totalDaysCount;
  final int avgSpendPerDayPaise;
  final DateTime? mostExpensiveDay;
  final int mostExpensiveDayAmountPaise;
  final ExpenseCategory? topCategory;
  final int topCategoryAmountPaise;
  final String? biggestSpenderMemberId;
  final int biggestSpenderAmountPaise;
  final Map<ExpenseCategory, int> categoryTotalsPaise;
  final Map<DateTime, int> dailyTotalsPaise;
}

/// Complete computed accounting snapshot for a trip.
class TripAccountingSummary {
  const TripAccountingSummary({
    required this.totalSpendPaise,
    required this.groupAveragePaise,
    required this.memberBalances,
    required this.suggestedTransfers,
    required this.totalPendingTransferPaise,
    required this.totalSettledTransferPaise,
    required this.insights,
  });

  final int totalSpendPaise;
  final int groupAveragePaise;
  final Map<String, MemberBalance> memberBalances;
  final List<SuggestedTransfer> suggestedTransfers;
  final int totalPendingTransferPaise;
  final int totalSettledTransferPaise;
  final TripInsights insights;

  bool get isFullySettled => suggestedTransfers.isEmpty;
}
