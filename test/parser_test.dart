import 'package:all_in_one/parser.dart';
import 'package:all_in_one/store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Wednesday 16 Dec 2026, 10:00
  final now = DateTime(2026, 12, 16, 10, 0);

  ParsedTask one(String s) {
    final r = parseQuickAdd(s, now: now);
    expect(r.length, 1, reason: s);
    return r.first;
  }

  test('tomorrow after asr', () {
    final t = one('call ali tomorrow after asr');
    expect(t.title, 'Call ali');
    expect(dayKey(t.date!), '2026-12-17');
    expect(t.prayer, 'after_asr');
    expect(t.time, isNull);
  });

  test('weekly days with time', () {
    final t = one('gym every mon wed fri 6pm');
    expect(t.title, 'Gym');
    expect(t.repeat!['kind'], 'weekly');
    expect(t.repeat!['days'], [1, 3, 5]);
    expect(t.time, '18:00');
  });

  test('date with month name', () {
    final t = one('pay bills on 25 dec');
    expect(t.title, 'Pay bills');
    expect(dayKey(t.date!), '2026-12-25');
  });

  test('daily after fajr', () {
    final t = one('read quran daily after fajr');
    expect(t.title, 'Read quran');
    expect(t.repeat!['kind'], 'daily');
    expect(t.prayer, 'after_fajr');
  });

  test('multiple lines', () {
    final r = parseQuickAdd('buy milk\nemail tahir friday 3:30 pm; dentist 5/1', now: now);
    expect(r.length, 3);
    expect(r[1].title, 'Email tahir');
    expect(dayKey(r[1].date!), '2026-12-18');
    expect(r[1].time, '15:30');
    expect(dayKey(r[2].date!), '2027-01-05');
  });

  test('remind me + time today', () {
    final t = one('remind me to submit report at 5');
    expect(t.title, 'Submit report');
    expect(t.time, '17:00');
    expect(dayKey(t.date!), '2026-12-16');
  });

  test('roman urdu', () {
    final t = one('ammi ko call karna kal maghrib ke baad');
    expect(t.prayer, 'after_maghrib');
    expect(dayKey(t.date!), '2026-12-17');
  });
}
