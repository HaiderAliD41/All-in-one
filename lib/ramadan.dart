// Ramadan: dates from the Hijri calendar (with the user's offset), fasts, taraweeh and qaza fasts.
import 'hijri.dart';
import 'store.dart';

class RamadanInfo {
  final bool active; // today is in Ramadan (or preview is on)
  final int day; // 1..30 when active
  final DateTime start, end; // first and last day of this / the next Ramadan
  final int hYear;
  const RamadanInfo(this.active, this.day, this.start, this.end, this.hYear);
  int get length => end.difference(start).inDays + 1;
  int daysUntil(DateTime now) => start.difference(DateTime(now.year, now.month, now.day)).inDays;
  int get daysLeft => length - day + 1;
}

class Ramadan {
  static int get _off => (AppStore.I.settings['hijriOffset'] as num).toInt();

  static DateTime _d(DateTime x) => DateTime(x.year, x.month, x.day);

  static RamadanInfo info([DateTime? at]) {
    final now = _d(at ?? DateTime.now());
    final h = toHijri(now, offset: _off);
    final y = h.m > 9 ? h.y + 1 : h.y;
    final start = _d(fromHijri(y, 9, 1, offset: _off));
    final end = _d(fromHijri(y, 10, 1, offset: _off)).subtract(const Duration(days: 1));
    if (h.m == 9) return RamadanInfo(true, h.d, start, end, y);
    if (preview) {
      // Pretend today is the first day so the screens can be tried out before Ramadan.
      return RamadanInfo(true, 1, now, now.add(const Duration(days: 29)), y);
    }
    return RamadanInfo(false, 0, start, end, y);
  }

  static bool isRamadanDay(DateTime d) => toHijri(_d(d), offset: _off).m == 9;

  static bool get preview => AppStore.I.settings['ramadanPreview'] == true;

  static Map<String, dynamic> get _r {
    final data = AppStore.I.data;
    final r = (data['ramadan'] ??= <String, dynamic>{}) as Map<String, dynamic>;
    r.putIfAbsent('fasts', () => <String, dynamic>{});
    r.putIfAbsent('taraweeh', () => <String, dynamic>{});
    r.putIfAbsent('qaza', () => <String, dynamic>{'initial': 0, 'madeUp': 0});
    return r;
  }

  /// 'f' fasted, 'm' missed, 'e' excused (travel / illness), null = not set
  static String? fast(DateTime d) => (_r['fasts'] as Map)[dayKey(d)] as String?;

  static void setFast(DateTime d, String? v) {
    final f = _r['fasts'] as Map;
    v == null ? f.remove(dayKey(d)) : f[dayKey(d)] = v;
    AppStore.I.changed();
  }

  static String? cycle(String? v) => switch (v) { null => 'f', 'f' => 'm', 'm' => 'e', _ => null };

  static int taraweeh(DateTime d) => (((_r['taraweeh'] as Map)[dayKey(d)]) as num?)?.toInt() ?? 0;

  static void setTaraweeh(DateTime d, int rakat) {
    final t = _r['taraweeh'] as Map;
    rakat == 0 ? t.remove(dayKey(d)) : t[dayKey(d)] = rakat;
    AppStore.I.changed();
  }

  static int countFasts(RamadanInfo i, String v) {
    var n = 0;
    for (var k = 0; k < i.length; k++) {
      if (fast(i.start.add(Duration(days: k))) == v) n++;
    }
    return n;
  }

  static int taraweehNights(RamadanInfo i) {
    var n = 0;
    for (var k = 0; k < i.length; k++) {
      if (taraweeh(i.start.add(Duration(days: k))) > 0) n++;
    }
    return n;
  }

  static Map get qaza => _r['qaza'] as Map;

  /// Missed or excused fasts (all Ramadans recorded) + earlier ones entered by hand − made up.
  static int qazaOutstanding() {
    final missed = (_r['fasts'] as Map).values.where((v) => v == 'm' || v == 'e').length;
    final v = (qaza['initial'] as num).toInt() + missed - (qaza['madeUp'] as num).toInt();
    return v < 0 ? 0 : v;
  }

  static void adjQaza(String k, int d) {
    final q = qaza;
    q[k] = ((q[k] as num).toInt() + d).clamp(0, 9999);
    AppStore.I.changed();
  }
}
