// Tabular (civil) Hijri calendar with a user day-offset for local moon sighting.

const hijriMonths = [
  'Muharram', 'Safar', 'Rabi ul Awwal', 'Rabi ul Akhir', 'Jumada al Ula',
  'Jumada al Akhirah', 'Rajab', 'Shaban', 'Ramadan', 'Shawwal',
  'Dhul Qadah', 'Dhul Hijjah'
];

class HDate {
  final int y, m, d;
  const HDate(this.y, this.m, this.d);
  String get label => '$d ${hijriMonths[m - 1]} $y AH';
}

const _epoch = 1948439.5;

double _islamicToJd(int y, int m, int d) =>
    d + (29.5 * (m - 1)).ceilToDouble() + (y - 1) * 354 +
    ((3 + 11 * y) / 30).floorToDouble() + _epoch - 1;

double _gregToJd(DateTime g) =>
    DateTime.utc(g.year, g.month, g.day).millisecondsSinceEpoch / 86400000.0 + 2440587.5;

DateTime _jdToGreg(double jd) {
  final days = (jd - 2440587.5).round();
  final u = DateTime.utc(1970, 1, 1).add(Duration(days: days));
  return DateTime(u.year, u.month, u.day);
}

HDate toHijri(DateTime g, {int offset = 0}) {
  final jd = _gregToJd(g) + offset;
  final y = ((30 * (jd - _epoch) + 10646) / 10631).floor();
  var m = (((jd - (29 + _islamicToJd(y, 1, 1))) / 29.5).ceil() + 1);
  if (m > 12) m = 12;
  if (m < 1) m = 1;
  final d = (jd - _islamicToJd(y, m, 1) + 1).floor();
  return HDate(y, m, d);
}

DateTime fromHijri(int y, int m, int d, {int offset = 0}) =>
    _jdToGreg(_islamicToJd(y, m, d) - offset);

class IslamicDay {
  final int m, d;
  final String name;
  const IslamicDay(this.m, this.d, this.name);
}

const islamicDays = [
  IslamicDay(1, 1, 'Islamic New Year'),
  IslamicDay(1, 10, 'Ashura'),
  IslamicDay(3, 12, '12 Rabi ul Awwal'),
  IslamicDay(7, 27, 'Shab-e-Miraj'),
  IslamicDay(8, 15, 'Shab-e-Barat'),
  IslamicDay(9, 1, 'Ramadan begins'),
  IslamicDay(9, 27, 'Laylat al-Qadr (27th night)'),
  IslamicDay(10, 1, 'Eid ul-Fitr'),
  IslamicDay(12, 9, 'Day of Arafah'),
  IslamicDay(12, 10, 'Eid ul-Adha'),
];

/// Islamic days between [from] and [to] (inclusive), as (date, name).
List<MapEntry<DateTime, String>> islamicDaysBetween(DateTime from, DateTime to, {int offset = 0}) {
  final out = <MapEntry<DateTime, String>>[];
  final h0 = toHijri(from, offset: offset).y;
  for (var y = h0; y <= h0 + 1; y++) {
    for (final e in islamicDays) {
      final g = fromHijri(y, e.m, e.d, offset: offset);
      if (!g.isBefore(DateTime(from.year, from.month, from.day)) && !g.isAfter(to)) {
        out.add(MapEntry(g, e.name));
      }
    }
  }
  out.sort((a, b) => a.key.compareTo(b.key));
  return out;
}
