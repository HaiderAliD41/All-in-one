// Pushes data to the Android home-screen widgets.
import 'dart:async';
import 'dart:convert';

import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

import 'adhkar.dart';
import 'books_data.dart';
import 'ramadan.dart';
import 'notable_ayahs.dart';
import 'hijri.dart';
import 'quran_data.dart';
import 'store.dart';
import 'widgets.dart' show taskWhen;

const _providers = ['PrayerWidgetProvider', 'NextPrayerWidgetProvider', 'TodayWidgetProvider', 'AyahWidgetProvider', 'TasbihWidgetProvider'];

Timer? _debounce;

/// Apply taps made on the widgets while the app was closed (queued natively in "pending").
Future<void> applyWidgetActions() async {
  try {
    final tp = int.tryParse(await HomeWidget.getWidgetData<String>('tasbih_pending') ?? '0') ?? 0;
    if (tp > 0) {
      await HomeWidget.saveWidgetData<String>('tasbih_pending', '0');
      Adhkar.addTasbih(tp);
    }
  } catch (_) {}
  try {
    final raw = await HomeWidget.getWidgetData<String>('pending');
    if (raw == null || raw.isEmpty || raw == '[]') return;
    await HomeWidget.saveWidgetData<String>('pending', '[]');
    final s = AppStore.I;
    for (final op in (jsonDecode(raw) as List).cast<Map>()) {
      final day = parseDay(op['d'] as String);
      final at = DateTime.fromMillisecondsSinceEpoch((op['at'] as num).toInt());
      if (op['t'] == 'prayer') {
        final k = op['k'] as String;
        final cur = s.peek(day, k)['s'];
        if (op['v'] == 'p') {
          if (cur != 'prayed') s.setPrayerStatus(day, k, 'prayed', time: hhmm(at));
        } else if (cur == 'prayed') {
          s.setPrayerStatus(day, k, null);
        }
      } else if (op['t'] == 'task') {
        final want = op['v'] == true;
        for (final t in s.tasks) {
          if (t['id'] == op['id']) {
            if (s.isDoneOn(t, day) != want) s.toggleTaskDone(t['id'] as String, day);
            break;
          }
        }
      }
    }
  } catch (_) {}
}
void scheduleWidgetSync() {
  _debounce?.cancel();
  _debounce = Timer(const Duration(seconds: 2), syncWidgets);
}

Future<void> syncWidgets() async {
  try {
    final s = AppStore.I;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final off = (s.settings['hijriOffset'] as num).toInt();

    // a week of prayer times so the widgets keep working without the app
    final days = <Map<String, dynamic>>[];
    for (var i = -1; i < 8; i++) {
      final d = today.add(Duration(days: i));
      final t = s.timesFor(d);
      days.add({
        'd': dayKey(d),
        't': [for (final k in ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha']) t[k].millisecondsSinceEpoch],
        'h': toHijri(d, offset: off).label,
      });
    }
    await HomeWidget.saveWidgetData<String>('prayers', jsonEncode(days));
    await HomeWidget.saveWidgetData<String>('themeMode', s.settings['themeMode'] as String? ?? 'auto');

    // today's prayer marks: p / m / q / -
    final st = StringBuffer();
    for (final k in ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']) {
      final v = s.peek(now, k)['s'];
      st.write(v == 'prayed' ? 'p' : v == 'missed' ? 'm' : v == 'qaza' ? 'q' : '-');
    }
    await HomeWidget.saveWidgetData<String>('status_date', dayKey(now));
    await HomeWidget.saveWidgetData<String>('status', st.toString());

    // today summary + tasks
    final tasks = s.tasksForDay(now);
    final done = tasks.where((t) => s.isDoneOn(t, now)).length;
    final open = tasks.where((t) => !s.isDoneOn(t, now)).toList();
    final ordered = [...open, ...tasks.where((t) => s.isDoneOn(t, now))];
    final items = [
      for (final t in ordered)
        {'id': t['id'], 'title': t['title'], 'sub': taskWhen(t, now), 'done': s.isDoneOn(t, now)}
    ];
    final extra = [
      'Quran ${QuranProgress.pagesOn(now)}/${QuranProgress.goalPages} pg',
      'Read ${Books.minutesOn(now).round()}/${Books.goalMin()} min',
    ].join(' · ');
    await HomeWidget.saveWidgetData<String>('today_date', dayKey(now));
    await HomeWidget.saveWidgetData<String>('today_title', 'Today · ${DateFormat('EEE d MMM').format(now)}');
    await HomeWidget.saveWidgetData<String>('today_items', jsonEncode(items));
    await HomeWidget.saveWidgetData<String>('today_extra', extra);
    await HomeWidget.saveWidgetData<String>('today_stats', 'Salah ${s.prayedCount(now)}/5 · Tasks $done/${tasks.length} · $extra');

    // ayah of the day for the next week (translation from the built-in Quran text)
    try {
      await Quran.I.load();
    } catch (_) {}
    List<String> ayahOf(DateTime d) {
      final n = dailyNotable(d);
      var text = n.title;
      if (Quran.I.loaded) {
        text = [for (var i = 0; i < n.count && i < 3; i++) Quran.I.byKey('${n.surah}:${n.ayah + i}').en].join(' ');
      }
      final sname = Quran.I.loaded ? Quran.I.surahs[n.surah - 1].name : 'Quran';
      return [dayKey(d), text, '$sname · ${n.ref}'];
    }

    final ay = [for (var i = 0; i < 8; i++) ayahOf(today.add(Duration(days: i)))];
    await HomeWidget.saveWidgetData<String>('ayahs', jsonEncode(ay));
    await HomeWidget.saveWidgetData<String>('ayah_text', ay[0][1]);
    await HomeWidget.saveWidgetData<String>('ayah_ref', ay[0][2]);

    // tasbih + Ramadan days (for "Sehri ends" / "Iftar" labels)
    final ph = tasbihPhrases[Adhkar.phrase];
    await HomeWidget.saveWidgetData<String>('tasbih_phrase', ph.$1);
    await HomeWidget.saveWidgetData<String>('tasbih_phrase_ar', ph.$2);
    await HomeWidget.saveWidgetData<String>('tasbih_target', '${Adhkar.target}');
    await HomeWidget.saveWidgetData<String>('tasbih_today', '${Adhkar.todayCount()}');
    await HomeWidget.saveWidgetData<String>(
        'ramadan_days', jsonEncode([for (final d in days) if (Ramadan.isRamadanDay(parseDay(d['d'] as String))) d['d']]));

    for (final p in _providers) {
      await HomeWidget.updateWidget(qualifiedAndroidName: 'com.haider.all_in_one.$p');
    }
  } catch (_) {}
}

/// Tab index for a widget tap (allinone://tasks etc.)
int? tabForWidgetUri(Uri? uri) => switch (uri?.host) {
      'today' => 0,
      'tasbih' => 5,
      'books' => 1,
      'salah' => 2,
      'quran' => 3,
      'tasks' => 4,
      _ => null,
    };
