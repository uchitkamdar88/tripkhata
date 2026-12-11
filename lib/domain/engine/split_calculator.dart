import '../models/trip_models.dart';

/// Pure-Dart split calculator using integer paise and largest-remainder rounding.
///
/// Guarantees that the sum of generated [SplitEntry.amountPaise] equals
/// `totalPaise` exactly down to the last paise.
class SplitCalculator {
  const SplitCalculator._();

  /// Splits [totalPaise] equally among [memberIds].
  ///
  /// Remainder paise (`totalPaise % n`) are distributed 1 paise at a time
  /// starting from the first member in [memberIds].
  static List<SplitEntry> splitEqual({
    required int totalPaise,
    required List<String> memberIds,
  }) {
    if (totalPaise <= 0) {
      throw ArgumentError.value(totalPaise, 'totalPaise', 'Must be > 0');
    }
    if (memberIds.isEmpty) {
      throw ArgumentError.value(memberIds, 'memberIds', 'Must not be empty');
    }
    final unique = memberIds.toSet();
    if (unique.length != memberIds.length) {
      throw ArgumentError('Duplicate member IDs in equal split');
    }

    final n = memberIds.length;
    final base = totalPaise ~/ n;
    final remainder = totalPaise % n;

    final result = <SplitEntry>[
      for (var i = 0; i < n; i++)
        SplitEntry(
          memberId: memberIds[i],
          amountPaise: base + (i < remainder ? 1 : 0),
        ),
    ];

    assert(_sumSplits(result) == totalPaise);
    return result;
  }

  /// Validates and builds an exact split from [memberAmountsPaise].
  ///
  /// Only members with `amount >= 0` are accepted; at least one must be `> 0`
  /// and the sum must equal [totalPaise].
  static List<SplitEntry> splitExact({
    required int totalPaise,
    required Map<String, int> memberAmountsPaise,
  }) {
    if (totalPaise <= 0) {
      throw ArgumentError.value(totalPaise, 'totalPaise', 'Must be > 0');
    }
    if (memberAmountsPaise.isEmpty) {
      throw ArgumentError('Exact split must include at least one member');
    }

    var sum = 0;
    final entries = <SplitEntry>[];
    for (final entry in memberAmountsPaise.entries) {
      if (entry.value < 0) {
        throw ArgumentError('Exact split amount cannot be negative');
      }
      sum += entry.value;
      entries.add(
        SplitEntry(
          memberId: entry.key,
          amountPaise: entry.value,
          inputValue: entry.value,
        ),
      );
    }

    if (sum != totalPaise) {
      throw ArgumentError(
        'Exact split sum ($sum) does not equal total ($totalPaise)',
      );
    }

    assert(_sumSplits(entries) == totalPaise);
    return entries;
  }

  /// Splits [totalPaise] by percentages expressed in integer basis points (`10000` = 100.00%).
  ///
  /// Uses Hamilton / Largest Remainder rounding so sum == [totalPaise] exactly.
  static List<SplitEntry> splitPercentage({
    required int totalPaise,
    required Map<String, int> memberBasisPoints,
  }) {
    if (totalPaise <= 0) {
      throw ArgumentError.value(totalPaise, 'totalPaise', 'Must be > 0');
    }
    if (memberBasisPoints.isEmpty) {
      throw ArgumentError('Percentage split must include at least one member');
    }

    var totalBps = 0;
    for (final bps in memberBasisPoints.values) {
      if (bps < 0) {
        throw ArgumentError('Percentage cannot be negative');
      }
      totalBps += bps;
    }
    if (totalBps != 10000) {
      throw ArgumentError(
        'Percentages must sum to 100.00% (10000 bps), got $totalBps bps',
      );
    }

    return _largestRemainderAllocate(
      totalPaise: totalPaise,
      orderedWeights: memberBasisPoints.entries.toList(),
      totalWeight: 10000,
    );
  }

  /// Splits [totalPaise] proportionally by positive integer [memberShares].
  ///
  /// Uses Hamilton / Largest Remainder rounding so sum == [totalPaise] exactly.
  static List<SplitEntry> splitShares({
    required int totalPaise,
    required Map<String, int> memberShares,
  }) {
    if (totalPaise <= 0) {
      throw ArgumentError.value(totalPaise, 'totalPaise', 'Must be > 0');
    }
    if (memberShares.isEmpty) {
      throw ArgumentError('Shares split must include at least one member');
    }

    var totalShares = 0;
    for (final share in memberShares.values) {
      if (share < 0) {
        throw ArgumentError('Share weight cannot be negative');
      }
      totalShares += share;
    }
    if (totalShares <= 0) {
      throw ArgumentError('Total shares must be > 0');
    }

    return _largestRemainderAllocate(
      totalPaise: totalPaise,
      orderedWeights: memberShares.entries.toList(),
      totalWeight: totalShares,
    );
  }

  static List<SplitEntry> _largestRemainderAllocate({
    required int totalPaise,
    required List<MapEntry<String, int>> orderedWeights,
    required int totalWeight,
  }) {
    final floors = <int>[];
    final remainders = <int>[];
    var allocated = 0;

    for (final entry in orderedWeights) {
      final numerator = totalPaise * entry.value;
      final floorVal = numerator ~/ totalWeight;
      final rem = numerator % totalWeight;
      floors.add(floorVal);
      remainders.add(rem);
      allocated += floorVal;
    }

    final leftover = totalPaise - allocated;
    assert(leftover >= 0 && leftover < orderedWeights.length);

    final indices = List<int>.generate(orderedWeights.length, (i) => i)
      ..sort((a, b) {
        final cmp = remainders[b].compareTo(remainders[a]);
        return cmp != 0 ? cmp : a.compareTo(b);
      });

    for (var i = 0; i < leftover; i++) {
      floors[indices[i]] += 1;
    }

    final result = <SplitEntry>[
      for (var i = 0; i < orderedWeights.length; i++)
        SplitEntry(
          memberId: orderedWeights[i].key,
          amountPaise: floors[i],
          inputValue: orderedWeights[i].value,
        ),
    ];

    assert(_sumSplits(result) == totalPaise);
    return result;
  }

  static int _sumSplits(List<SplitEntry> entries) =>
      entries.fold<int>(0, (sum, e) => sum + e.amountPaise);
}
