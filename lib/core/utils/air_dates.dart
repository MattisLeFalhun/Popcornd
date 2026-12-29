/// Helpers for TMDb air dates (`yyyy-MM-dd`), treated as local calendar days.
library;

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Parses a TMDb date. Returns null if missing or invalid.
DateTime? parseAirDate(String? raw) {
  if (raw == null) return null;
  final date = DateTime.tryParse(raw);
  if (date == null) return null;
  // DateTime rolls out-of-range values over (month 13 => next January).
  return date.toIso8601String().startsWith(raw) ? date : null;
}

/// Whether [raw] is a day after [now]'s. An unknown date is not future.
bool isFutureAirDate(String? raw, DateTime now) {
  final date = parseAirDate(raw);
  return date != null && date.isAfter(DateTime(now.year, now.month, now.day));
}

/// Formats a date as `Mar 14, 2027`.
String formatAirDate(DateTime date) =>
    '${_months[date.month - 1]} ${date.day}, ${date.year}';
