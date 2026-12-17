// Local notifications: prayer times, Surah Kahf, task reminders, event reminders.
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'prayer.dart';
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
          await _at(id++, t[k], '${prayerNames[k]} time', 'It\'s time for ${prayerNames[k]} · ${hhmm(t[k])}',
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
