import 'package:intl/intl.dart';

import '../../domain/models/trip_models.dart';

/// Date formatting helpers matching TripKhata's `DD MMM` and `DD MMM YYYY` style.
class AppDateFormatters {
  const AppDateFormatters._();

  static final DateFormat _dayMonth = DateFormat('dd MMM');
  static final DateFormat _dayMonthYear = DateFormat('dd MMM yyyy');
  static final DateFormat _dateTimeStamp = DateFormat('dd MMM yyyy, h:mm a');
  static final DateFormat _timeOnly = DateFormat('h:mm a');

  static String shortDay(DateTime date) => _dayMonth.format(date.toLocal());

  static String fullDay(DateTime date) => _dayMonthYear.format(date.toLocal());

  static String dateRange(DateTime start, DateTime end) {
    final s = normalizeCalendarDate(start);
    final e = normalizeCalendarDate(end);
    if (s.year == e.year && s.month == e.month && s.day == e.day) {
      return _dayMonthYear.format(DateTime(s.year, s.month, s.day));
    }
    if (s.year == e.year) {
      return '${_dayMonth.format(DateTime(s.year, s.month, s.day))} – ${_dayMonthYear.format(DateTime(e.year, e.month, e.day))}';
    }
    return '${_dayMonthYear.format(DateTime(s.year, s.month, s.day))} – ${_dayMonthYear.format(DateTime(e.year, e.month, e.day))}';
  }

  static String timestamp(DateTime dt) => _dateTimeStamp.format(dt.toLocal());

  static String timeOnly(DateTime dt) => _timeOnly.format(dt.toLocal());
}
