import 'package:flutter_test/flutter_test.dart';
import 'package:popcornd/core/utils/air_dates.dart';

void main() {
  final now = DateTime(2026, 12, 29, 15);

  group('parseAirDate', () {
    test('parses a TMDb date as a local calendar day', () {
      expect(parseAirDate('2027-03-14'), DateTime(2027, 3, 14));
    });

    test('is null for missing or invalid input', () {
      expect(parseAirDate(null), isNull);
      expect(parseAirDate(''), isNull);
      expect(parseAirDate('oops'), isNull);
      expect(parseAirDate('2026-13-45'), isNull);
    });
  });

  test('isFutureAirDate compares calendar days', () {
    expect(isFutureAirDate('2026-12-28', now), isFalse);
    expect(isFutureAirDate('2026-12-29', now), isFalse);
    expect(isFutureAirDate('2026-12-30', now), isTrue);
    expect(isFutureAirDate(null, now), isFalse);
    expect(isFutureAirDate('oops', now), isFalse);
  });

  test('formatAirDate reads like Mar 14, 2027', () {
    expect(formatAirDate(DateTime(2027, 3, 14)), 'Mar 14, 2027');
    expect(formatAirDate(DateTime(2026, 1, 1)), 'Jan 1, 2026');
    expect(formatAirDate(DateTime(2026, 12, 29)), 'Dec 29, 2026');
  });
}
