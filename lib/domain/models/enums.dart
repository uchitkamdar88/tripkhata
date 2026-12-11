/// Domain enums for TripKhata accounting.
///
/// Pure Dart only — no Flutter or database dependencies.
library;

enum TripStatus {
  upcoming,
  ongoing,
  completed,
  ended;

  String get label => switch (this) {
        TripStatus.upcoming => 'Upcoming',
        TripStatus.ongoing => 'Ongoing',
        TripStatus.completed => 'Completed',
        TripStatus.ended => 'Ended',
      };
}

enum ExpenseCategory {
  food,
  stay,
  transport,
  fuelToll,
  tickets,
  groceries,
  shopping,
  other;

  String get label => switch (this) {
        ExpenseCategory.food => 'Food',
        ExpenseCategory.stay => 'Stay',
        ExpenseCategory.transport => 'Transport',
        ExpenseCategory.fuelToll => 'Fuel/Toll',
        ExpenseCategory.tickets => 'Tickets',
        ExpenseCategory.groceries => 'Groceries',
        ExpenseCategory.shopping => 'Shopping',
        ExpenseCategory.other => 'Other',
      };

  static ExpenseCategory fromNameOrDefault(String value) {
    return ExpenseCategory.values.firstWhere(
      (e) => e.name == value || e.label.toLowerCase() == value.toLowerCase(),
      orElse: () => ExpenseCategory.other,
    );
  }
}

enum PaymentMode {
  cash,
  upi,
  card;

  String get label => switch (this) {
        PaymentMode.cash => 'Cash',
        PaymentMode.upi => 'UPI',
        PaymentMode.card => 'Card',
      };

  static PaymentMode fromNameOrDefault(String value) {
    return PaymentMode.values.firstWhere(
      (e) => e.name == value || e.label.toLowerCase() == value.toLowerCase(),
      orElse: () => PaymentMode.upi,
    );
  }
}

enum SplitType {
  equal,
  exact,
  percentage,
  shares;

  String get label => switch (this) {
        SplitType.equal => 'Equal',
        SplitType.exact => 'Exact ₹',
        SplitType.percentage => '%',
        SplitType.shares => 'Shares',
      };

  static SplitType fromNameOrDefault(String value) {
    return SplitType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => SplitType.equal,
    );
  }
}

enum SettlementStatus {
  pending,
  paid;

  String get label => switch (this) {
        SettlementStatus.pending => 'Pending',
        SettlementStatus.paid => 'Settled',
      };
}

enum DefaultSplitRule {
  equal,
  custom;

  String get label => switch (this) {
        DefaultSplitRule.equal => 'Equal among all (default)',
        DefaultSplitRule.custom => 'Custom per expense',
      };
}
