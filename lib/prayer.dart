// Prayer time calculation (PrayTimes.org algorithm), fully offline.
import 'dart:math' as math;

const prayerKeys = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
const prayerNames = {
  'fajr': 'Fajr',
  'sunrise': 'Sunrise',
  'dhuhr': 'Zuhr',
  'asr': 'Asr',
  'maghrib': 'Maghrib',
  'isha': 'Isha',
};

class CalcMethod {
  final String id;
  final String name;
  final double fajrAngle;
  final double? ishaAngle; // null -> ishaMinutes after maghrib
  final int ishaMinutes;
  final double? maghribAngle;
  const CalcMethod(this.id, this.name, this.fajrAngle, this.ishaAngle,
      {this.ishaMinutes = 0, this.maghribAngle});
}

const calcMethods = <CalcMethod>[
  CalcMethod('karachi', 'Karachi (Univ. of Islamic Sciences)', 18, 18),
  CalcMethod('mwl', 'Muslim World League', 18, 17),
  CalcMethod('isna', 'ISNA (North America)', 15, 15),
  CalcMethod('egypt', 'Egyptian General Authority', 19.5, 17.5),
  CalcMethod('makkah', 'Umm al-Qura (Makkah)', 18.5, null, ishaMinutes: 90),
  CalcMethod('dubai', 'Dubai', 18.2, 18.2),
  CalcMethod('tehran', 'Tehran', 17.7, 14, maghribAngle: 4.5),
];

CalcMethod methodById(String id) =>
    calcMethods.firstWhere((m) => m.id == id, orElse: () => calcMethods.first);

double _d2r(double d) => d * math.pi / 180.0;
double _r2d(double r) => r * 180.0 / math.pi;
double _fixA(double a) => a - 360.0 * (a / 360.0).floorToDouble();
double _fixH(double a) => a - 24.0 * (a / 24.0).floorToDouble();

double _julian(int y, int m, int d) {
  if (m <= 2) {
    y -= 1;
    m += 12;
  }
  final a = (y / 100).floorToDouble();
  final b = 2 - a + (a / 4).floorToDouble();
  return (365.25 * (y + 4716)).floorToDouble() +
      (30.6001 * (m + 1)).floorToDouble() +
      d +
      b -
      1524.5;
}

/// Returns [declination, equation of time]
List<double> _sunPos(double jd) {
  final dd = jd - 2451545.0;
  final g = _fixA(357.529 + 0.98560028 * dd);
  final q = _fixA(280.459 + 0.98564736 * dd);
  final l = _fixA(q + 1.915 * math.sin(_d2r(g)) + 0.020 * math.sin(_d2r(2 * g)));
  final e = 23.439 - 0.00000036 * dd;
  final ra = _r2d(math.atan2(math.cos(_d2r(e)) * math.sin(_d2r(l)), math.cos(_d2r(l)))) / 15.0;
  final eqt = q / 15.0 - _fixH(ra);
  final decl = _r2d(math.asin(math.sin(_d2r(e)) * math.sin(_d2r(l))));
  return [decl, eqt];
}

class DayTimes {
  final DateTime date;
  final Map<String, DateTime> times; // fajr, sunrise, dhuhr, asr, maghrib, isha
  DayTimes(this.date, this.times);
  DateTime operator [](String k) => times[k]!;
}

/// Calculate prayer times for [day] (local date) at lat/lng.
/// [hanafi]: Asr shadow factor 2 (Hanafi) or 1 (Shafi/Maliki/Hanbali).
/// [offsets]: minute adjustments per prayer key.
DayTimes calcDay(DateTime day, double lat, double lng,
    {String methodId = 'karachi', bool hanafi = true, Map<String, int> offsets = const {}}) {
  final m = methodById(methodId);
  final tz = DateTime(day.year, day.month, day.day, 12).timeZoneOffset.inMinutes / 60.0;
  final jd = _julian(day.year, day.month, day.day) - lng / (15.0 * 24.0);

  double midDay(double t) => _fixH(12 - _sunPos(jd + t / 24.0)[1]);
  double sunAngleTime(double angle, double t, {bool ccw = false}) {
    final decl = _sunPos(jd + t / 24.0)[0];
    final noon = midDay(t);
    final x = (-math.sin(_d2r(angle)) - math.sin(_d2r(decl)) * math.sin(_d2r(lat))) /
        (math.cos(_d2r(decl)) * math.cos(_d2r(lat)));
    if (x.abs() > 1) return double.nan;
    final tt = _r2d(math.acos(x)) / 15.0;
    return noon + (ccw ? -tt : tt);
  }

  double asrTime(double factor, double t) {
    final decl = _sunPos(jd + t / 24.0)[0];
    final angle = -_r2d(math.atan(1 / (factor + math.tan(_d2r((lat - decl).abs())))));
    return sunAngleTime(angle, t);
  }

  var t = <String, double>{
    'fajr': 5, 'sunrise': 6, 'dhuhr': 12, 'asr': 13, 'sunset': 18, 'maghrib': 18, 'isha': 18
  };
  t = {
    'fajr': sunAngleTime(m.fajrAngle, t['fajr']!, ccw: true),
    'sunrise': sunAngleTime(0.833, t['sunrise']!, ccw: true),
    'dhuhr': midDay(t['dhuhr']!),
    'asr': asrTime(hanafi ? 2 : 1, t['asr']!),
    'sunset': sunAngleTime(0.833, t['sunset']!),
    'maghrib': sunAngleTime(m.maghribAngle ?? 0.833, t['maghrib']!),
    'isha': m.ishaAngle != null ? sunAngleTime(m.ishaAngle!, t['isha']!) : 0,
  };
  // to local clock hours
  final adj = tz - lng / 15.0;
  t.updateAll((k, v) => v + adj);
  if (m.ishaAngle == null) t['isha'] = t['maghrib']! + m.ishaMinutes / 60.0;

  // High-latitude fallback (angle-based) when twilight never reaches the angle
  final night = 24 - (t['sunset']! - t['sunrise']!);
  if (t['fajr']!.isNaN) t['fajr'] = t['sunrise']! - m.fajrAngle / 60.0 * night;
  if (t['isha']!.isNaN) t['isha'] = t['sunset']! + (m.ishaAngle ?? 18) / 60.0 * night;

  final base = DateTime(day.year, day.month, day.day);
  DateTime at(double hours, int extraMin) {
    final mins = (hours * 60).round() + extraMin;
    return base.add(Duration(minutes: mins));
  }

  return DayTimes(base, {
    'fajr': at(t['fajr']!, offsets['fajr'] ?? 0),
    'sunrise': at(t['sunrise']!, offsets['sunrise'] ?? 0),
    'dhuhr': at(t['dhuhr']!, offsets['dhuhr'] ?? 1),
    'asr': at(t['asr']!, offsets['asr'] ?? 0),
    'maghrib': at(t['maghrib']!, offsets['maghrib'] ?? 1),
    'isha': at(t['isha']!, offsets['isha'] ?? 0),
  });
}

/// Prayer name for a given day: Zuhr becomes Jumu'ah on Fridays.
String prayerLabel(String k, DateTime d) =>
    k == 'dhuhr' && d.weekday == DateTime.friday ? "Jumu'ah" : (prayerNames[k] ?? k);

/// A voluntary or wajib prayer said with a fard prayer.
class ExtraRakat {
  final String id, label, kind; // kind: muakkadah, ghair, wajib, nafl
  const ExtraRakat(this.id, this.label, this.kind);
  String get kindLabel => switch (kind) {
        'muakkadah' => 'Sunnah muakkadah',
        'ghair' => 'Sunnah ghair muakkadah',
        'wajib' => 'Wajib',
        _ => 'Nafl',
      };
}

/// Hanafi rak'at around each fard prayer.
List<ExtraRakat> extrasFor(String k, DateTime d) {
  if (k == 'dhuhr' && d.weekday == DateTime.friday) {
    return const [
      ExtraRakat('b4', '4 Sunnah before', 'muakkadah'),
      ExtraRakat('a4', '4 Sunnah after', 'muakkadah'),
      ExtraRakat('a2', '2 Sunnah after', 'ghair'),
      ExtraRakat('n2', '2 Nafl', 'nafl'),
    ];
  }
  return switch (k) {
    'fajr' => const [ExtraRakat('b2', '2 Sunnah before', 'muakkadah')],
    'dhuhr' => const [
        ExtraRakat('b4', '4 Sunnah before', 'muakkadah'),
        ExtraRakat('a2', '2 Sunnah after', 'muakkadah'),
        ExtraRakat('n2', '2 Nafl', 'nafl'),
      ],
    'asr' => const [ExtraRakat('b4', '4 Sunnah before', 'ghair')],
    'maghrib' => const [
        ExtraRakat('a2', '2 Sunnah after', 'muakkadah'),
        ExtraRakat('n2', '2 Nafl', 'nafl'),
      ],
    'isha' => const [
        ExtraRakat('b4', '4 Sunnah before', 'ghair'),
        ExtraRakat('a2', '2 Sunnah after', 'muakkadah'),
        ExtraRakat('witr', '3 Witr', 'wajib'),
        ExtraRakat('n2', '2 Nafl', 'nafl'),
      ],
    _ => const [],
  };
}
