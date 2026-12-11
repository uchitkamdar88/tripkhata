import 'enums.dart';

/// Normalizes a [DateTime] to a calendar-only UTC midnight date.
DateTime normalizeCalendarDate(DateTime dt) =>
    DateTime.utc(dt.year, dt.month, dt.day);

/// Pure-Dart domain model for a Trip.
class TripModel {
  const TripModel({
    required this.id,
    required this.name,
    this.destination,
    required this.emoji,
    required this.startDate,
    required this.endDate,
    required this.defaultSplitRule,
    required this.isEnded,
    this.endedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String? destination;
  final String emoji;
  final DateTime startDate;
  final DateTime endDate;
  final DefaultSplitRule defaultSplitRule;
  final bool isEnded;
  final DateTime? endedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Inclusive calendar day count (minimum 1).
  int get totalDays {
    final s = normalizeCalendarDate(startDate);
    final e = normalizeCalendarDate(endDate);
    return e.difference(s).inDays + 1;
  }

  /// Generates every calendar date in [startDate, endDate] inclusive.
  List<DateTime> get allDays {
    final s = normalizeCalendarDate(startDate);
    final count = totalDays;
    return List<DateTime>.generate(
      count > 0 ? count : 0,
      (i) => s.add(Duration(days: i)),
    );
  }

  /// Computes current lifecycle status against [referenceDate] (defaults to now).
  TripStatus statusAt([DateTime? referenceDate]) {
    if (isEnded) return TripStatus.ended;
    final today = normalizeCalendarDate(referenceDate ?? DateTime.now());
    final s = normalizeCalendarDate(startDate);
    final e = normalizeCalendarDate(endDate);
    if (today.isBefore(s)) return TripStatus.upcoming;
    if (today.isAfter(e)) return TripStatus.completed;
    return TripStatus.ongoing;
  }

  bool get isReadOnly => isEnded;

  TripModel copyWith({
    String? id,
    String? name,
    String? destination,
    bool clearDestination = false,
    String? emoji,
    DateTime? startDate,
    DateTime? endDate,
    DefaultSplitRule? defaultSplitRule,
    bool? isEnded,
    DateTime? endedAt,
    bool clearEndedAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TripModel(
      id: id ?? this.id,
      name: name ?? this.name,
      destination: clearDestination ? null : (destination ?? this.destination),
      emoji: emoji ?? this.emoji,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      defaultSplitRule: defaultSplitRule ?? this.defaultSplitRule,
      isEnded: isEnded ?? this.isEnded,
      endedAt: clearEndedAt ? null : (endedAt ?? this.endedAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Pure-Dart domain model for a Trip Member.
class MemberModel {
  const MemberModel({
    required this.id,
    required this.tripId,
    required this.name,
    this.contact,
    required this.isOwner,
    required this.isGuest,
    required this.avatarColorIndex,
    required this.createdAt,
  });

  final String id;
  final String tripId;
  final String name;
  final String? contact;
  final bool isOwner;
  final bool isGuest;
  final int avatarColorIndex;
  final DateTime createdAt;

  /// Safe first grapheme/character for avatar badge (works with Gujarati/Hindi/emoji).
  String get initial {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    final firstRune = trimmed.runes.first;
    return String.fromCharCode(firstRune).toUpperCase();
  }

  MemberModel copyWith({
    String? id,
    String? tripId,
    String? name,
    String? contact,
    bool clearContact = false,
    bool? isOwner,
    bool? isGuest,
    int? avatarColorIndex,
    DateTime? createdAt,
  }) {
    return MemberModel(
      id: id ?? this.id,
      tripId: tripId ?? this.tripId,
      name: name ?? this.name,
      contact: clearContact ? null : (contact ?? this.contact),
      isOwner: isOwner ?? this.isOwner,
      isGuest: isGuest ?? this.isGuest,
      avatarColorIndex: avatarColorIndex ?? this.avatarColorIndex,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

/// One payer contribution in an expense (amount in integer paise).
class PayerEntry {
  const PayerEntry({
    required this.memberId,
    required this.amountPaise,
  });

  final String memberId;
  final int amountPaise;
}

/// One participant's split share in an expense (amount in integer paise).
class SplitEntry {
  const SplitEntry({
    required this.memberId,
    required this.amountPaise,
    this.inputValue,
  });

  final String memberId;
  final int amountPaise;

  /// Optional raw input (e.g., percentage basis points or share weight).
  final int? inputValue;
}

/// Pure-Dart domain model for a shared group expense.
class ExpenseModel {
  const ExpenseModel({
    required this.id,
    required this.tripId,
    required this.date,
    required this.amountPaise,
    required this.description,
    required this.category,
    required this.paymentMode,
    this.note,
    this.receiptPath,
    required this.splitType,
    required this.payers,
    required this.splits,
    required this.createdAt,
    required this.updatedAt,
    required this.createdBy,
    required this.updatedBy,
  });

  final String id;
  final String tripId;
  final DateTime date;
  final int amountPaise;
  final String description;
  final ExpenseCategory category;
  final PaymentMode paymentMode;
  final String? note;
  final String? receiptPath;
  final SplitType splitType;
  final List<PayerEntry> payers;
  final List<SplitEntry> splits;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;
  final String updatedBy;
}

/// Pure-Dart domain model for a recorded settlement transfer.
class SettlementModel {
  const SettlementModel({
    required this.id,
    required this.tripId,
    required this.fromMemberId,
    required this.toMemberId,
    required this.amountPaise,
    required this.status,
    this.paidAt,
    required this.createdAt,
  });

  final String id;
  final String tripId;
  final String fromMemberId;
  final String toMemberId;
  final int amountPaise;
  final SettlementStatus status;
  final DateTime? paidAt;
  final DateTime createdAt;
}

/// Local user profile (stored offline, no network/auth).
class LocalProfile {
  const LocalProfile({
    required this.name,
    required this.avatarIndex,
    required this.createdAt,
  });

  final String name;
  final int avatarIndex;
  final DateTime createdAt;
}
