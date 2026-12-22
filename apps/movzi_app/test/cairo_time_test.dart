import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/core/formatting/cairo_date.dart';

/// The clock is the product for a moving company: the hour the driver arrives,
/// the hour a quote expires, the hour a delivery was recorded. Every one of
/// those goes through CairoDate, so these tests pin that one place to known
/// values instead of trusting the device's zone.
void main() {
  test('a UTC instant reads as Cairo wall-clock, winter and summer', () {
    // Egypt is UTC+2 in December and UTC+3 in July since the 2023 rule.
    final DateTime winter = DateTime.utc(2026, 12, 20, 5, 6);
    final DateTime summer = DateTime.utc(2026, 7, 20, 5, 6);
    expect(CairoDate.time(winter, arabic: true), '7:06 ص');
    expect(CairoDate.time(summer, arabic: true), '8:06 ص');
    expect(CairoDate.time(winter, arabic: false), '7:06 AM');
    expect(CairoDate.dayMonth(winter, arabic: false), 'Sun 20 Dec');
  });

  test('summer time starts and ends on the last Thursday night', () {
    // 2026: the last Friday of April is the 24th, of October the 30th. The
    // change happens at midnight local, so 21:00Z the night before is still
    // standard time and 22:00Z is not.
    expect(CairoDate.offsetHoursAt(DateTime.utc(2026, 4, 23, 21)), 2);
    expect(CairoDate.offsetHoursAt(DateTime.utc(2026, 4, 23, 22)), 3);
    expect(CairoDate.offsetHoursAt(DateTime.utc(2026, 10, 29, 20)), 3);
    expect(CairoDate.offsetHoursAt(DateTime.utc(2026, 10, 29, 21)), 2);
  });

  test('wall clock in, instant out, and back to the same wall clock', () {
    for (final List<int> parts in <List<int>>[
      <int>[2026, 12, 20, 9],
      <int>[2026, 7, 20, 17],
      <int>[2026, 10, 30, 0],
    ]) {
      final DateTime instant = CairoDate.wallToInstant(parts[0], parts[1], parts[2], parts[3]);
      final DateTime back = CairoDate.toCairo(instant);
      expect(<int>[back.year, back.month, back.day, back.hour], parts);
    }
  });

  test('a wall time inside the skipped hour lands on the first real hour', () {
    // Midnight on 24 April 2026 does not exist in Cairo: the clock goes from
    // 23:59 to 01:00. A booking made for that wall time has to come out as
    // 01:00, not as an instant an hour before the customer asked for.
    final DateTime instant = CairoDate.wallToInstant(2026, 4, 24, 0);
    final DateTime back = CairoDate.toCairo(instant);
    expect(<int>[back.day, back.hour], <int>[24, 1]);
  });

  test('a picked minute survives the round trip', () {
    final DateTime instant = CairoDate.wallToInstant(2026, 12, 20, 9, 30);
    expect(CairoDate.time(instant, arabic: false), '9:30 AM');
  });

  test('the wire format is UTC with a Z', () {
    final DateTime instant = CairoDate.wallToInstant(2026, 12, 20, 9);
    expect(CairoDate.toWire(instant), '2026-12-20T07:00:00Z');
  });

  test('a timestamp with no zone designator is read as UTC, not as local', () {
    expect(CairoDate.tryParse('2026-12-20T07:00:00')!.toUtc(),
        DateTime.utc(2026, 12, 20, 7));
    expect(CairoDate.tryParse('2026-12-20T07:00:00Z')!.toUtc(),
        DateTime.utc(2026, 12, 20, 7));
  });
}
