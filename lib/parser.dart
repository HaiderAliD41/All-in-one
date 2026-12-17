// Offline quick-add parser: turns messy text into tasks.
// Examples:
//   "call ali tomorrow after asr"
//   "gym every mon wed fri 6pm"
//   "pay bills on 25 dec; buy milk"
//   "read quran daily after fajr"
import 'store.dart';

class ParsedTask {
  String title;
  DateTime? date;
  String? time; // HH:mm
  String? prayer; // after_asr / before_fajr
  Map<String, dynamic>? repeat;
  ParsedTask(this.title);

  Map<String, dynamic> toTask() => {
        'title': title,
        'date': date != null ? dayKey(date!) : null,
        'time': time,
        'prayer': prayer,
        'repeat': repeat,
      };

  String describe() {
    final parts = <String>[];
    if (date != null) parts.add(dayKey(date!));
    if (time != null) parts.add(time!);
    if (prayer != null) parts.add(prayer!.replaceAll('_', ' '));
    if (repeat != null) {
      final k = repeat!['kind'];
      if (k == 'weekly' && repeat!['days'] != null) {
        const n = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
        parts.add('every ${(repeat!['days'] as List).map((d) => n[d as int]).join(' ')}');
      } else {
        parts.add('repeats $k');
      }
    }
    return parts.isEmpty ? 'no date (stays on today\'s list)' : parts.join(' · ');
  }
}

const _wd = {
  'mon': 1, 'monday': 1, 'tue': 2, 'tues': 2, 'tuesday': 2, 'wed': 3, 'wednesday': 3,
  'thu': 4, 'thur': 4, 'thurs': 4, 'thursday': 4, 'fri': 5, 'friday': 5, 'jumma': 5, 'jummah': 5,
  'sat': 6, 'saturday': 6, 'sun': 7, 'sunday': 7,
};
const _mon = {
  'jan': 1, 'january': 1, 'feb': 2, 'february': 2, 'mar': 3, 'march': 3, 'apr': 4, 'april': 4,
  'may': 5, 'jun': 6, 'june': 6, 'jul': 7, 'july': 7, 'aug': 8, 'august': 8, 'sep': 9, 'sept': 9,
  'september': 9, 'oct': 10, 'october': 10, 'nov': 11, 'november': 11, 'dec': 12, 'december': 12,
};
const _prayers = {
  'fajr': 'fajr', 'fajar': 'fajr', 'zuhr': 'dhuhr', 'zohar': 'dhuhr', 'zohr': 'dhuhr', 'dhuhr': 'dhuhr',
  'duhr': 'dhuhr', 'asr': 'asr', 'maghrib': 'maghrib', 'magrib': 'maghrib', 'isha': 'isha', 'esha': 'isha',
};

final _prayerAlt = (_prayers.keys.toList()..sort((a, b) => b.length - a.length)).join('|');

List<ParsedTask> parseQuickAdd(String input, {DateTime? now}) {
  now ??= DateTime.now();
  final chunks = input
      .split(RegExp(r'[\n;]+|\s+&\s+|\s+and then\s+|\s*\|\s*'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  return chunks.map((c) => _parseOne(c, now!)).where((t) => t.title.isNotEmpty).toList();
}

ParsedTask _parseOne(String raw, DateTime now) {
  var s = ' ${raw.toLowerCase()} ';
  final today = DateTime(now.year, now.month, now.day);
  DateTime? date;
  String? time;
  String? prayer;
  Map<String, dynamic>? repeat;

  String cut(RegExp re, void Function(Match m) f) {
    final m = re.firstMatch(s);
    if (m != null) {
      f(m);
      s = s.replaceRange(m.start, m.end, ' ');
    }
    return s;
  }

  // ---- repeats ----
  cut(RegExp(r'\s(every\s*day|daily|har\s*roz|everyday)\s'), (_) => repeat = {'kind': 'daily'});
  cut(RegExp(r'\s(every\s*weekday|weekdays|on weekdays)\s'), (_) => repeat = {'kind': 'weekdays'});
  cut(RegExp(r'\s(every\s*month|monthly)\s'), (_) => repeat = {'kind': 'monthly'});
  cut(RegExp(r'\s(every\s*year|yearly|annually)\s'), (_) => repeat = {'kind': 'yearly'});
  final dayNames = (_wd.keys.toList()..sort((a, b) => b.length - a.length)).join('|');
  cut(RegExp('\\s(?:every|each|on every|har)\\s+((?:(?:$dayNames)s?(?:\\s*,\\s*|\\s+and\\s+|\\s+|\\s*/\\s*))+)'),
      (m) {
    final ds = RegExp(dayNames).allMatches(m.group(1)!).map((x) => _wd[x.group(0)]!).toSet().toList()..sort();
    repeat = {'kind': 'weekly', 'days': ds};
  });
  cut(RegExp(r'\s(every\s*week|weekly)\s'), (_) => repeat = {'kind': 'weekly', 'days': [now.weekday]});

  // ---- prayer links ----
  cut(RegExp('\\s(before|after|baad|bad|pehle|qabl)\\s+(${_prayerAlt})\\b'), (m) {
    var w = m.group(1)!;
    w = (w == 'before' || w == 'pehle' || w == 'qabl') ? 'before' : 'after';
    prayer = '${w}_${_prayers[m.group(2)]}';
  });
  cut(RegExp('\\s(${_prayerAlt})\\s+(ke\\s+)?(baad|bad|after)\\b'), (m) {
    prayer = 'after_${_prayers[m.group(1)]}';
  });
  cut(RegExp('\\sat\\s+(${_prayerAlt})\\b'), (m) {
    prayer = 'after_${_prayers[m.group(1)]}';
  });

  // ---- dates ----
  cut(RegExp(r'\s(day after tomorrow|parson)\s'), (_) => date = today.add(const Duration(days: 2)));
  cut(RegExp(r'\s(tomorrow|tmrw|tmr|tomorow|kal)\s'), (_) => date = today.add(const Duration(days: 1)));
  cut(RegExp(r'\s(today|tonight|aaj)\s'), (m) {
    date = today;
    if (m.group(1) == 'tonight') time ??= '21:00';
  });
  cut(RegExp(r'\sin\s+(\d+)\s+(day|days|week|weeks)\s'), (m) {
    final n = int.parse(m.group(1)!);
    date = today.add(Duration(days: m.group(2)!.startsWith('week') ? n * 7 : n));
  });
  cut(RegExp(r'\snext\s+week\s'), (_) => date = today.add(Duration(days: 8 - today.weekday)));
  if (repeat == null) {
    cut(RegExp('\\s(?:on\\s+|this\\s+|next\\s+)?($dayNames)\\b'), (m) {
      final target = _wd[m.group(1)]!;
      var diff = (target - today.weekday) % 7;
      if (diff == 0) diff = 7;
      date = today.add(Duration(days: diff));
    });
  }
  final monNames = (_mon.keys.toList()..sort((a, b) => b.length - a.length)).join('|');
  cut(RegExp('\\s(?:on\\s+)?(\\d{1,2})(?:st|nd|rd|th)?\\s+(?:of\\s+)?($monNames)\\b'), (m) {
    date = _future(today, _mon[m.group(2)]!, int.parse(m.group(1)!));
  });
  cut(RegExp('\\s(?:on\\s+)?($monNames)\\s+(\\d{1,2})(?:st|nd|rd|th)?\\b'), (m) {
    date = _future(today, _mon[m.group(1)]!, int.parse(m.group(2)!));
  });
  cut(RegExp(r'\s(?:on\s+)?(\d{1,2})[/.-](\d{1,2})(?:[/.-](\d{2,4}))?\b'), (m) {
    final d = int.parse(m.group(1)!), mo = int.parse(m.group(2)!);
    if (mo >= 1 && mo <= 12 && d >= 1 && d <= 31) {
      if (m.group(3) != null) {
        var y = int.parse(m.group(3)!);
        if (y < 100) y += 2000;
        date = DateTime(y, mo, d);
      } else {
        date = _future(today, mo, d);
      }
    }
  });

  // ---- times ----
  cut(RegExp(r'\s(?:at\s+|@\s*)?(\d{1,2})(?::|\.)(\d{2})\s*(am|pm)?\b'), (m) {
    time = _hm(int.parse(m.group(1)!), int.parse(m.group(2)!), m.group(3));
  });
  cut(RegExp(r'\s(?:at\s+|@\s*)?(\d{1,2})\s*(am|pm|baje)\b'), (m) {
    time ??= _hm(int.parse(m.group(1)!), 0, m.group(2) == 'baje' ? null : m.group(2));
  });
  cut(RegExp(r'\sat\s+(\d{1,2})\b'), (m) {
    time ??= _hm(int.parse(m.group(1)!), 0, null);
  });
  cut(RegExp(r'\s(in the morning|morning|subah)\s'), (_) => time ??= '09:00');
  cut(RegExp(r'\s(afternoon|dopahar)\s'), (_) => time ??= '14:00');
  cut(RegExp(r'\s(in the evening|evening|shaam|sham)\s'), (_) => time ??= '18:00');
  cut(RegExp(r'\s(at night|night|raat)\s'), (_) => time ??= '21:00');

  if (prayer != null) time = null;
  // A time with no date and no repeat -> today (or tomorrow if already past)
  if (date == null && repeat == null && (time != null || prayer != null)) {
    date = today;
    if (time != null) {
      final p = time!.split(':');
      final dt = DateTime(today.year, today.month, today.day, int.parse(p[0]), int.parse(p[1]));
      if (dt.isBefore(now)) date = today.add(const Duration(days: 1));
    }
  }

  // ---- title ----
  var title = s
      .replaceAll(RegExp(r'^\s*(remind me to|remind me|reminder to|reminder|todo|to do|i need to|i have to|need to|have to|must|please|pls)\s+'), ' ')
      .replaceAll(RegExp(r'\s(on|at|by|for|ko|on the)\s*$'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  title = title.replaceAll(RegExp(r'^(and|then|also)\s+'), '').replaceAll(RegExp(r'[\s,.-]+$'), '');
  if (title.isNotEmpty) title = title[0].toUpperCase() + title.substring(1);
  final t = ParsedTask(title)
    ..date = date
    ..time = time
    ..prayer = prayer
    ..repeat = repeat;
  return t;
}

DateTime _future(DateTime today, int m, int d) {
  var x = DateTime(today.year, m, d);
  if (x.isBefore(today)) x = DateTime(today.year + 1, m, d);
  return x;
}

String _hm(int h, int m, String? ap) {
  if (ap == 'pm' && h < 12) h += 12;
  if (ap == 'am' && h == 12) h = 0;
  if (ap == null && h >= 1 && h <= 7) h += 12; // "at 5" most likely means 5 pm
  if (h > 23) h = 23;
  if (m > 59) m = 59;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}
