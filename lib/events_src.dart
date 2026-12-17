// Upcoming events from three sources: in-app events, phone calendar, Islamic days.
import 'package:device_calendar/device_calendar.dart';

import 'hijri.dart';
import 'store.dart';

class Upcoming {
  final DateTime date;
  final String title;
  final String source; // app / phone / islamic
  Upcoming(this.date, this.title, this.source);
}

final _dc = DeviceCalendarPlugin();

Future<bool> ensureCalendarPermission() async {
  try {
    var p = await _dc.hasPermissions();
    if (p.isSuccess && p.data == true) return true;
    p = await _dc.requestPermissions();
    return p.isSuccess && p.data == true;
  } catch (_) {
    return false;
  }
}

Future<List<Upcoming>> phoneEvents(DateTime from, DateTime to) async {
  final out = <Upcoming>[];
  try {
    final p = await _dc.hasPermissions();
    if (!(p.isSuccess && p.data == true)) return out;
    final cals = await _dc.retrieveCalendars();
    for (final c in cals.data ?? <Calendar>[]) {
      if (c.id == null) continue;
      final r = await _dc.retrieveEvents(c.id, RetrieveEventsParams(startDate: from, endDate: to));
      for (final e in r.data ?? <Event>[]) {
        final st = e.start;
        if (st == null) continue;
        out.add(Upcoming(DateTime(st.year, st.month, st.day, st.hour, st.minute), e.title ?? '(event)', 'phone'));
      }
    }
  } catch (_) {}
  return out;
}

Future<List<Upcoming>> upcomingEvents({int days = 30}) async {
  final s = AppStore.I;
  final now = DateTime.now();
  final from = DateTime(now.year, now.month, now.day);
  final to = from.add(Duration(days: days));
  final out = <Upcoming>[];
  for (final e in s.events) {
    final n = AppStore.nextOccurrence(e, from);
    if (n != null && !n.isAfter(to)) out.add(Upcoming(n, e['title'] as String, 'app'));
  }
  for (final e in islamicDaysBetween(from, to, offset: (s.settings['hijriOffset'] as num).toInt())) {
    out.add(Upcoming(e.key, e.value, 'islamic'));
  }
  if (s.settings['phoneCalendar'] == true) out.addAll(await phoneEvents(from, to));
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}
