import '../models/trip_models.dart';

/// Pure-Dart domain validation rules for profiles, trips, members, and expenses.
class DomainValidators {
  const DomainValidators._();

  static const int minTripNameLength = 3;
  static const int maxTripNameLength = 50;
  static const int maxTripDays = 60;
  static const int minTripMembers = 2;
  static const int maxMemberNameLength = 30;
  static const int maxExpenseDescriptionLength = 80;
  static const int maxDestinationLength = 80;

  static int _charCount(String text) => text.trim().runes.length;

  static String? validateProfileName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Enter your name to continue.';
    if (_charCount(trimmed) > maxMemberNameLength) {
      return 'Name must be at most $maxMemberNameLength characters.';
    }
    return null;
  }

  static String? validateTripName(String raw) {
    final count = _charCount(raw);
    if (count < minTripNameLength || count > maxTripNameLength) {
      return 'Trip name must be between $minTripNameLength and $maxTripNameLength characters.';
    }
    return null;
  }

  static String? validateTripDates(DateTime? start, DateTime? end) {
    if (start == null || end == null) {
      return 'Select both start and end dates.';
    }
    final s = normalizeCalendarDate(start);
    final e = normalizeCalendarDate(end);
    if (e.isBefore(s)) {
      return 'End date cannot be before start date.';
    }
    final days = e.difference(s).inDays + 1;
    if (days > maxTripDays) {
      return 'Trips are limited to $maxTripDays days ($days selected).';
    }
    return null;
  }

  static String? validateNewMemberName(
    String raw,
    Iterable<String> existingNames,
  ) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Enter a member name.';
    if (_charCount(trimmed) > maxMemberNameLength) {
      return 'Member name must be at most $maxMemberNameLength characters.';
    }
    final lower = trimmed.toLowerCase();
    for (final existing in existingNames) {
      if (existing.trim().toLowerCase() == lower) {
        return 'Member names must be unique within the trip.';
      }
    }
    return null;
  }

  static String? validateMembersCount(int count) {
    if (count < minTripMembers) {
      return 'Add at least $minTripMembers members (including you).';
    }
    return null;
  }

  static String? validateExpenseAmount(int? amountPaise) {
    if (amountPaise == null || amountPaise <= 0) {
      return 'Enter an amount greater than ₹0.';
    }
    return null;
  }

  static String? validateExpenseDescription(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Description is required.';
    }
    if (_charCount(trimmed) > maxExpenseDescriptionLength) {
      return 'Description must be at most $maxExpenseDescriptionLength characters.';
    }
    return null;
  }

  static String? validateExpenseDate(DateTime date, TripModel trip) {
    final d = normalizeCalendarDate(date);
    final s = normalizeCalendarDate(trip.startDate);
    final e = normalizeCalendarDate(trip.endDate);
    if (d.isBefore(s) || d.isAfter(e)) {
      return 'Expense date must be within the trip dates.';
    }
    return null;
  }

  static String? validatePayers({
    required int totalPaise,
    required List<PayerEntry> payers,
  }) {
    if (payers.isEmpty) return 'Select at least one payer.';
    var sum = 0;
    for (final p in payers) {
      if (p.amountPaise <= 0) {
        return 'Each selected payer must have an amount > ₹0.';
      }
      sum += p.amountPaise;
    }
    if (sum != totalPaise) {
      return 'Payer contributions must equal total expense amount.';
    }
    return null;
  }

  static String? validateSplits({
    required int totalPaise,
    required List<SplitEntry> splits,
  }) {
    if (splits.isEmpty) return 'Select at least one member to split with.';
    var sum = 0;
    for (final s in splits) {
      if (s.amountPaise < 0) {
        return 'Split amounts cannot be negative.';
      }
      sum += s.amountPaise;
    }
    if (sum != totalPaise) {
      return 'Split amounts must equal total expense amount.';
    }
    return null;
  }

  /// Returns true only if [member] has zero financial records in [expenses] or [settlements].
  static bool canDeleteMember({
    required MemberModel member,
    required List<ExpenseModel> expenses,
    required List<SettlementModel> settlements,
  }) {
    if (member.isOwner) return false;
    for (final exp in expenses) {
      if (exp.payers.any((p) => p.memberId == member.id)) return false;
      if (exp.splits.any((s) => s.memberId == member.id)) return false;
    }
    for (final s in settlements) {
      if (s.fromMemberId == member.id || s.toMemberId == member.id) {
        return false;
      }
    }
    return true;
  }
}
