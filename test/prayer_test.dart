import 'package:all_in_one/prayer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Lahore 17 Dec 2026, Karachi method, Hanafi', () {
    // CI runs in UTC; compute with lng-based local hours, then compare minute-of-day shift-free:
    final t = calcDay(DateTime(2026, 12, 17), 31.5204, 74.3587, methodId: 'karachi', hanafi: true);
    final tz = DateTime(2026, 12, 17, 12).timeZoneOffset.inMinutes;
    int m(String k) => (t[k].hour * 60 + t[k].minute - tz + 300) % 1440; // convert to PKT (UTC+5)
    expect((m('fajr') - (5 * 60 + 28)).abs() <= 2, true, reason: 'fajr ${m('fajr')}');
    expect((m('maghrib') - (17 * 60 + 3)).abs() <= 2, true, reason: 'maghrib ${m('maghrib')}');
    expect((m('isha') - (18 * 60 + 28)).abs() <= 2, true, reason: 'isha ${m('isha')}');
    expect((m('asr') - (15 * 60 + 24)).abs() <= 2, true, reason: 'asr ${m('asr')}');
  });
}
