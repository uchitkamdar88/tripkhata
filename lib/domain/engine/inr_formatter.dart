/// Pure-Dart Indian Rupee (INR) formatter and parser using integer paise.
///
/// Never uses `double` for money values, avoiding IEEE-754 precision loss.
class InrFormatter {
  const InrFormatter._();

  /// Formats integer [paise] using Indian numbering system (e.g. `₹1,23,456.75`).
  ///
  /// When [paise] is an exact multiple of 100 and [alwaysShowDecimals] is false,
  /// trailing `.00` is omitted (`₹1,23,456`).
  /// When [showPlusSign] is true and [paise] > 0, prefixes `+₹...`.
  static String format(
    int paise, {
    bool alwaysShowDecimals = false,
    bool showPlusSign = false,
  }) {
    final isNegative = paise < 0;
    final absPaise = paise.abs();
    final rupees = absPaise ~/ 100;
    final remPaise = absPaise % 100;

    final groupedRupees = _formatIndianInt(rupees);
    final decimalPart = (alwaysShowDecimals || remPaise != 0)
        ? '.${remPaise.toString().padLeft(2, '0')}'
        : '';

    final prefix = isNegative
        ? '-'
        : (showPlusSign && paise > 0 ? '+' : '');

    return '$prefix₹$groupedRupees$decimalPart';
  }

  /// Formats a signed balance (`+₹1,450`, `-₹1,250`, or `₹0`).
  static String formatSigned(int paise, {bool alwaysShowDecimals = false}) {
    return format(
      paise,
      alwaysShowDecimals: alwaysShowDecimals,
      showPlusSign: true,
    );
  }

  /// Formats an integer rupee amount with Indian grouping (`123456` -> `1,23,456`).
  static String _formatIndianInt(int value) {
    final s = value.toString();
    if (s.length <= 3) return s;

    final lastThree = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.add(rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) {
      groups.add(rest);
    }
    return '${groups.reversed.join(',')},$lastThree';
  }

  /// Parses a user-entered INR string (e.g. `"1,250.50"`, `"₹499"`) into integer paise.
  ///
  /// Returns `null` if empty, negative, non-numeric, or has > 2 decimal digits.
  static int? parseToPaise(String raw) {
    var cleaned = raw.trim().replaceAll('₹', '').replaceAll(',', '').trim();
    if (cleaned.isEmpty) return null;
    if (cleaned.startsWith('-')) return null;
    if (cleaned.startsWith('+')) {
      cleaned = cleaned.substring(1).trim();
    }
    if (cleaned.isEmpty) return null;

    final match = RegExp(r'^(\d+)(?:\.(\d{0,2}))?$').firstMatch(cleaned);
    if (match == null) {
      // Also allow leading dot like ".50"
      final dotMatch = RegExp(r'^\.(\d{1,2})$').firstMatch(cleaned);
      if (dotMatch == null) return null;
      final decStr = dotMatch.group(1)!.padRight(2, '0');
      return int.tryParse(decStr);
    }

    final rupeeStr = match.group(1)!;
    final decStr = (match.group(2) ?? '').padRight(2, '0');
    final rupees = int.tryParse(rupeeStr);
    final paisePart = int.tryParse(decStr);
    if (rupees == null || paisePart == null) return null;

    // Guard against overflow for absurd inputs (> 100 billion rupees)
    if (rupees > 100000000000) return null;
    return rupees * 100 + paisePart;
  }

  /// Formats integer paise for an editable text field (`235000` -> `"2350"`, `235050` -> `"2350.50"`).
  static String formatForInput(int paise) {
    if (paise <= 0) return '';
    final rupees = paise ~/ 100;
    final rem = paise % 100;
    if (rem == 0) return rupees.toString();
    return '$rupees.${rem.toString().padLeft(2, '0')}';
  }
}
