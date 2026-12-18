// Local notifications: prayer times, Surah Kahf, task reminders, event reminders.
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'books_data.dart';
import 'prayer.dart';
import 'quran_data.dart';
import 'adhkar.dart';
import 'ramadan.dart';
import 'store.dart';

class Notify {
  static final _p = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> init() async {
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Karachi'));
    }
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _p.initialize(settings);
    _ready = true;
  }

  static Future<void> requestPermissions() async {
    final a = _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await a?.requestNotificationsPermission();
    await a?.requestExactAlarmsPermission();
  }

  static NotificationDetails _details(String channel, String name) => NotificationDetails(
        android: AndroidNotificationDetails(channel, name,
            importance: Importance.high, priority: Priority.high, styleInformation: const BigTextStyleInformation('')),
      );

  static Future<void> _at(int id, DateTime when, String title, String body, String channel, String chName) async {
    if (when.isBefore(DateTime.now())) return;
    await _p.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(when, tz.local),
      _details(channel, chName),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  static Future<void> showNow(String title, String body) async {
    if (!_ready) return;
    await _p.show(9999, title, body, _details('general', 'General'));
  }

  /// One-off reminder (e.g. Tahajjud tonight); kept across reschedules.
  static Future<void> scheduleOne(DateTime when, String title, String body) async {
    final s = AppStore.I;
    final list = List<dynamic>.from((s.settings['oneOffs'] as List?) ?? []);
    list.add({'when': when.toIso8601String(), 'title': title, 'body': body});
    s.setSetting('oneOffs', list);
    await rescheduleAll();
  }

  /// Rebuild every scheduled notification for the next 7 days.
  static Future<void> rescheduleAll() async {
    if (!_ready) return;
    final s = AppStore.I;
    await _p.cancelAll();
    final now = DateTime.now();
    var id = 100;

    // Prayer times
    if (s.setting<bool>('prayerNotif')) {
      for (var i = 0; i < 7; i++) {
        final t = s.timesFor(now.add(Duration(days: i)));
        for (final k in prayerKeys) {
          await _at(id++, t[k], '${prayerLabel(k, t[k])} time', 'It\'s time for ${prayerLabel(k, t[k])} · ${hhmm(t[k])}',
              'prayer', 'Prayer times');
        }
      }
    }

    // Surah Kahf: Friday, 20 min after Fajr
    if (s.setting<bool>('kahf')) {
      for (var i = 0; i < 14; i++) {
        final d = now.add(Duration(days: i));
        if (d.weekday == DateTime.friday) {
          final f = s.timesFor(d)['fajr'].add(const Duration(minutes: 20));
          await _at(id++, f, 'Jumu\'ah Mubarak - Surah Al-Kahf',
              'Read Surah Al-Kahf today. A light between the two Fridays.', 'reminders', 'Reminders');
        }
      }
    }

    // Jumu'ah: 45 min before the khutbah time set in Settings
    if (s.settings['jumuahRemind'] != false) {
      final jt = ((s.settings['jumuahTime'] as String?) ?? '13:30').split(':');
      for (var i = 0; i < 14; i++) {
        final d = now.add(Duration(days: i));
        if (d.weekday == DateTime.friday) {
          final at = DateTime(d.year, d.month, d.day, int.parse(jt[0]), int.parse(jt[1]));
          await _at(id++, at.subtract(const Duration(minutes: 45)), "Jumu'ah at ${hhmm(at)}",
              'Ghusl, best clothes, go early and send salawat on the Prophet ﷺ.', 'reminders', 'Reminders');
        }
      }
    }

    // Ramadan: sehri (45 min before Fajr) and iftar (Maghrib)
    if (s.settings['ramadanNotif'] != false) {
      for (var i = 0; i < 7; i++) {
        final d = now.add(Duration(days: i));
        if (!Ramadan.isRamadanDay(d)) continue;
        final t = s.timesFor(d);
        await _at(id++, t['fajr'].subtract(const Duration(minutes: 45)), 'Sehri ends at ${hhmm(t['fajr'])}',
            'Time for sehri. 45 minutes left.', 'reminders', 'Reminders');
        await _at(id++, t['maghrib'], 'Iftar time', 'Dhahaba az-zama\'u wabtallatil-\'urooqu wa thabatal-ajru in sha Allah',
            'reminders', 'Reminders');
      }
    }

    // Morning adhkar 30 min after Fajr, evening adhkar 30 min after Asr (skipped once done)
    if (s.settings['adhkarNotif'] != false) {
      for (var i = 0; i < 7; i++) {
        final d = now.add(Duration(days: i));
        final t = s.timesFor(d);
        if (!Adhkar.done(d, 'm')) {
          await _at(id++, t['fajr'].add(const Duration(minutes: 30)), 'Morning adhkar', 'A few minutes of remembrance to start the day.',
              'reminders', 'Reminders');
        }
        if (!Adhkar.done(d, 'e')) {
          await _at(id++, t['asr'].add(const Duration(minutes: 30)), 'Evening adhkar', 'Your evening adhkar are waiting.',
              'reminders', 'Reminders');
        }
      }
    }

    // Task reminders (one-off and repeating), next 7 days
    for (final t in s.tasks) {
      if (t['time'] == null && t['prayer'] == null) continue;
      for (var i = 0; i < 7; i++) {
        final d = DateTime(now.year, now.month, now.day).add(Duration(days: i));
        if (!AppStore.occursOn(t, d) || s.isDoneOn(t, d)) continue;
        final when = s.taskTime(t, d);
        if (when == null) continue;
        await _at(id++, when, t['title'] as String,
            t['prayer'] != null ? (t['prayer'] as String).replaceAll('_', ' ') : 'Reminder · ${hhmm(when)}',
            'tasks', 'Task reminders');
        if (id > 450) break;
      }
    }

    // Books: weekly summary (Friday 20:00) and stale-book nudges (19:00)
    final rs = Books.settings;
    if (rs['weekly'] != false) {
      for (var i = 0; i < 8; i++) {
        final d = DateTime(now.year, now.month, now.day).add(Duration(days: i));
        if (d.weekday == DateTime.friday) {
          final lines = Books.weeklySummary().split('\n');
          await _at(id++, DateTime(d.year, d.month, d.day, 20), 'Your weekly reading summary',
              '${lines.length > 2 ? lines[2] : ''}\nOpen Books → Weekly summary to email it.', 'books', 'Reading');
          break;
        }
      }
    }
    final staleDays = ((rs['staleDays'] as num?) ?? 5).toInt();
    for (final b in Books.all.where((b) => b['shelf'] == 'reading')) {
      final last = DateTime.tryParse(b['lastOpened'] as String? ?? '');
      if (last == null) continue;
      var due = DateTime(last.year, last.month, last.day, 19).add(Duration(days: staleDays));
      if (due.isBefore(now)) due = DateTime(now.year, now.month, now.day, 19);
      if (due.isBefore(now)) due = due.add(const Duration(days: 1));
      await _at(id++, due, 'Pick up "${b['title']}"?',
          'You haven\'t opened it for a while. ${(Books.progress(b) * 100).round()}% done.', 'books', 'Reading');
    }

    // Quran: daily reminder if the goal isn't done
    final qr = (QuranProgress.raw['reminder'] as String?) ?? '21:00';
    final qp = qr.split(':');
    for (var i = 0; i < 7; i++) {
      final d = DateTime(now.year, now.month, now.day).add(Duration(days: i));
      if (i == 0 && QuranProgress.pagesOn(now) >= QuranProgress.goalPages) continue;
      await _at(id++, DateTime(d.year, d.month, d.day, int.parse(qp[0]), int.parse(qp[1])), 'Quran goal',
          'Read your ${QuranProgress.goalPages} pages today. Continue from ${QuranProgress.last}.', 'quran', 'Quran');
    }

    // One-off reminders
    final keep = <dynamic>[];
    for (final o in (s.settings['oneOffs'] as List?) ?? []) {
      final when = DateTime.parse(o['when'] as String);
      if (when.isAfter(now)) {
        keep.add(o);
        await _at(id++, when, o['title'] as String, o['body'] as String, 'reminders', 'Reminders');
      }
    }
    s.settings['oneOffs'] = keep;

    // In-app events: remind N days before, at 9:00
    for (final e in s.events) {
      final next = AppStore.nextOccurrence(e, now);
      if (next == null || next.difference(now).inDays > 40) continue;
      for (final before in ((e['remind'] as List?) ?? [1]).map((x) => (x as num).toInt())) {
        final when = DateTime(next.year, next.month, next.day, 9).subtract(Duration(days: before));
        final label = before == 0 ? 'today' : before == 1 ? 'tomorrow' : 'in $before days';
        await _at(id++, when, e['title'] as String, '${e['title']} is $label', 'events', 'Events');
      }
    }
  }
}
