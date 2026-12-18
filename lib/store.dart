// Single JSON-file data store. Everything the app keeps lives in one map,
// which makes Drive backup/restore a single file.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'prayer.dart';

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDay(String k) {
  final p = k.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

String hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

class AppStore extends ChangeNotifier {
  AppStore._();
  static final AppStore I = AppStore._();

  Map<String, dynamic> data = {};
  File? _file;
  Timer? _saveTimer;

  static Map<String, dynamic> _defaults() => {
        'version': 1,
        'settings': <String, dynamic>{
          'lat': 31.5204, // Lahore until GPS is read
          'lng': 74.3587,
          'locName': 'Lahore (default)',
          'method': 'karachi',
          'hanafi': true,
          'hijriOffset': 0,
          'offsets': <String, dynamic>{},
          'prayerNotif': true,
          'kahf': true,
          'askSunnah': true,
          'jumuahTime': '13:30',
          'jumuahRemind': true,
          'ramadanNotif': true,
          'ramadanPreview': false,
          'adhkarNotif': true,
          'autoBackup': true,
          'phoneCalendar': false,
          'lastBackup': null,
          'account': null,
          'name': 'Haider',
          'themeMode': 'auto',
          'oneOffs': <dynamic>[],
        },
        'salah': <String, dynamic>{},
        'qaza': <String, dynamic>{'initial': 0, 'madeUpOld': 0},
        'tasks': <dynamic>[],
        'journal': <String, dynamic>{},
        'events': <dynamic>[],
        'updatedAt': DateTime.now().toIso8601String(),
      };

  Future<void> load() async {
    final dir = await getApplicationDocumentsDirectory();
    _file = File('${dir.path}/allinone_data.json');
    data = _defaults();
    if (await _file!.exists()) {
      try {
        final m = jsonDecode(await _file!.readAsString()) as Map<String, dynamic>;
        _merge(m);
      } catch (_) {}
    }
  }

  void _merge(Map<String, dynamic> m) {
    final d = _defaults();
    m.forEach((k, v) {
      if (k == 'settings' && v is Map) {
        (d['settings'] as Map<String, dynamic>).addAll(Map<String, dynamic>.from(v));
      } else {
        d[k] = v;
      }
    });
    data = d;
  }

  /// Replace everything with a backup (keeps this phone's location settings).
  Future<void> restoreFrom(Map<String, dynamic> m) async {
    _merge(m);
    await saveNow();
    notifyListeners();
  }

  String exportJson() => jsonEncode(data);

  void changed({bool notify = true}) {
    data['updatedAt'] = DateTime.now().toIso8601String();
    if (notify) notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 600), saveNow);
  }

  Future<void> saveNow() async {
    if (_file == null) return;
    final tmp = File('${_file!.path}.tmp');
    await tmp.writeAsString(jsonEncode(data));
    await tmp.rename(_file!.path);
  }

  // ---------------- settings ----------------
  Map<String, dynamic> get settings => data['settings'] as Map<String, dynamic>;
  T setting<T>(String k) => settings[k] as T;
  void setSetting(String k, dynamic v) {
    settings[k] = v;
    changed();
  }

  // ---------------- prayer times ----------------
  DayTimes timesFor(DateTime day) {
    final off = <String, int>{};
    (settings['offsets'] as Map).forEach((k, v) => off['$k'] = (v as num).toInt());
    return calcDay(day, (settings['lat'] as num).toDouble(), (settings['lng'] as num).toDouble(),
        methodId: settings['method'] as String, hanafi: settings['hanafi'] as bool, offsets: off);
  }

  /// Next upcoming prayer (key, time) from now.
  MapEntry<String, DateTime> nextPrayer() {
    final now = DateTime.now();
    for (var i = 0; i < 2; i++) {
      final t = timesFor(now.add(Duration(days: i)));
      for (final k in prayerKeys) {
        if (t[k].isAfter(now)) return MapEntry(k, t[k]);
      }
    }
    final t = timesFor(now.add(const Duration(days: 1)));
    return MapEntry('fajr', t['fajr']);
  }

  // ---------------- salah log ----------------
  Map<String, dynamic> salahDay(DateTime d) {
    final s = data['salah'] as Map<String, dynamic>;
    return (s[dayKey(d)] ??= <String, dynamic>{}) as Map<String, dynamic>;
  }

  /// Read-only views (do not create entries while building UI).
  Map peekDay(DateTime d) => ((data['salah'] as Map)[dayKey(d)] as Map?) ?? const {};
  Map peek(DateTime d, String k) => (peekDay(d)[k] as Map?) ?? const {};

  Map<String, dynamic> prayerRec(DateTime d, String k) {
    final day = salahDay(d);
    return (day[k] ??= <String, dynamic>{}) as Map<String, dynamic>;
  }

  void setPrayerStatus(DateTime d, String k, String? status, {String? time}) {
    final r = prayerRec(d, k);
    if (status == null) {
      r.remove('s');
      r.remove('t');
    } else {
      r['s'] = status;
      if (status == 'prayed') r['t'] = time ?? r['t'] ?? hhmm(DateTime.now());
      if (status == 'qaza') r['qt'] = DateTime.now().toIso8601String();
    }
    changed();
  }

  void togglePrayerFlag(DateTime d, String k, String flag) {
    final r = prayerRec(d, k);
    r[flag] = !(r[flag] == true);
    changed();
  }

  /// Sunnah / nafl done with a fard prayer. Witr is stored on the day (shared with the Extra prayers card).
  bool extraDone(DateTime d, String k, String id) {
    if (id == 'witr') return peekDay(d)['witr'] == true;
    return ((peek(d, k)['x'] as List?) ?? const []).contains(id);
  }

  void toggleExtraRakat(DateTime d, String k, String id) {
    if (id == 'witr') return toggleExtra(d, 'witr');
    final r = prayerRec(d, k);
    final l = List<String>.from((r['x'] as List?) ?? const []);
    l.contains(id) ? l.remove(id) : l.add(id);
    r['x'] = l;
    changed();
  }

  void setPrayerTime(DateTime d, String k, String time) {
    prayerRec(d, k)['t'] = time;
    changed();
  }

  void toggleExtra(DateTime d, String k) {
    final day = salahDay(d);
    day[k] = !(day[k] == true);
    changed();
  }

  int get missedCount {
    var n = 0;
    (data['salah'] as Map).forEach((_, day) {
      if (day is Map) {
        for (final k in prayerKeys) {
          final r = day[k];
          if (r is Map && r['s'] == 'missed') n++;
        }
      }
    });
    return n;
  }

  int get qazaOutstanding {
    final q = data['qaza'] as Map;
    final v = (q['initial'] as num).toInt() + missedCount - (q['madeUpOld'] as num).toInt();
    return v < 0 ? 0 : v;
  }

  void adjustQaza(String field, int delta) {
    final q = data['qaza'] as Map<String, dynamic>;
    final v = (q[field] as num).toInt() + delta;
    q[field] = v < 0 ? 0 : v;
    changed();
  }

  int prayedCount(DateTime d) {
    final day = peekDay(d);
    var n = 0;
    for (final k in prayerKeys) {
      final r = day[k];
      if (r is Map && (r['s'] == 'prayed' || r['s'] == 'qaza')) n++;
    }
    return n;
  }

  /// consecutive days (ending yesterday or today) with all 5 prayed
  int salahStreak() {
    var d = DateTime.now();
    if (prayedCount(d) < 5) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (prayedCount(d) == 5) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  // ---------------- tasks ----------------
  List<Map<String, dynamic>> get tasks =>
      (data['tasks'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  List<dynamic> get _rawTasks => data['tasks'] as List;

  void addTask(Map<String, dynamic> t) {
    t['id'] ??= newId();
    t['created'] ??= DateTime.now().toIso8601String();
    t['done'] ??= false;
    t['doneDates'] ??= <String>[];
    _rawTasks.add(t);
    changed();
  }

  void updateTask(String id, Map<String, dynamic> patch) {
    for (final t in _rawTasks) {
      if (t['id'] == id) {
        (t as Map).addAll(patch);
        break;
      }
    }
    changed();
  }

  void deleteTask(String id) {
    _rawTasks.removeWhere((t) => t['id'] == id);
    changed();
  }

  static bool occursOn(Map t, DateTime d) {
    final rep = t['repeat'];
    final start = t['date'] != null ? parseDay(t['date']) : parseDay((t['created'] as String).substring(0, 10));
    final day = DateTime(d.year, d.month, d.day);
    if (rep == null) return t['date'] != null && dayKey(start) == dayKey(day);
    if (day.isBefore(start)) return false;
    switch (rep['kind']) {
      case 'daily':
        return true;
      case 'weekdays':
        return day.weekday <= 5;
      case 'weekly':
        final days = (rep['days'] as List?)?.map((e) => (e as num).toInt()).toList() ?? [start.weekday];
        return days.contains(day.weekday);
      case 'monthly':
        return day.day == start.day;
      case 'yearly':
        return day.day == start.day && day.month == start.month;
    }
    return false;
  }

  bool isDoneOn(Map t, DateTime d) {
    if (t['repeat'] == null) return t['done'] == true;
    return (t['doneDates'] as List? ?? []).contains(dayKey(d));
  }

  void toggleTaskDone(String id, DateTime d) {
    for (final t in _rawTasks) {
      if (t['id'] == id) {
        if (t['repeat'] == null) {
          t['done'] = !(t['done'] == true);
          t['doneAt'] = t['done'] == true ? DateTime.now().toIso8601String() : null;
        } else {
          final dd = List<String>.from((t['doneDates'] as List?) ?? []);
          final k = dayKey(d);
          dd.contains(k) ? dd.remove(k) : dd.add(k);
          t['doneDates'] = dd;
        }
      }
    }
    changed();
  }

  /// Tasks to show for a day: occurrences on that day + (for today) undated
  /// and overdue one-off tasks that are still open (they roll over).
  List<Map<String, dynamic>> tasksForDay(DateTime d) {
    final today = DateTime.now();
    final isToday = dayKey(d) == dayKey(today);
    final out = <Map<String, dynamic>>[];
    for (final t in tasks) {
      if (occursOn(t, d)) {
        out.add(t);
      } else if (isToday && t['repeat'] == null && t['done'] != true) {
        if (t['date'] == null || parseDay(t['date']).isBefore(DateTime(d.year, d.month, d.day))) {
          out.add(t);
        }
      }
    }
    out.sort((a, b) => taskSortKey(a, d).compareTo(taskSortKey(b, d)));
    return out;
  }

  int doneCountOn(DateTime d) => tasks.where((t) => occursOn(t, d) && isDoneOn(t, d)).length +
      tasks.where((t) => t['repeat'] == null && t['doneAt'] != null &&
          (t['doneAt'] as String).startsWith(dayKey(d)) && !occursOn(t, d)).length;

  /// Resolve the clock time of a task on a day (fixed time or prayer-linked).
  DateTime? taskTime(Map t, DateTime d) {
    if (t['time'] != null) {
      final p = (t['time'] as String).split(':');
      return DateTime(d.year, d.month, d.day, int.parse(p[0]), int.parse(p[1]));
    }
    if (t['prayer'] != null) {
      final parts = (t['prayer'] as String).split('_'); // after_asr / before_fajr
      final times = timesFor(d);
      final k = parts[1] == 'zuhr' ? 'dhuhr' : parts[1];
      final base = times.times[k];
      if (base == null) return null;
      return parts[0] == 'before' ? base.subtract(const Duration(minutes: 15)) : base.add(const Duration(minutes: 15));
    }
    return null;
  }

  String taskSortKey(Map t, DateTime d) {
    final tt = taskTime(t, d);
    return '${isDoneOn(t, d) ? 1 : 0}${tt != null ? hhmm(tt) : '99:99'}';
  }

  // ---------------- journal ----------------
  Map<String, dynamic> get journal => data['journal'] as Map<String, dynamic>;
  String journalText(DateTime d) => (journal[dayKey(d)]?['text'] as String?) ?? '';
  void setJournal(DateTime d, String text, {bool notify = true}) {
    if (text.trim().isEmpty) {
      journal.remove(dayKey(d));
    } else {
      journal[dayKey(d)] = {'text': text, 'updated': DateTime.now().toIso8601String()};
    }
    changed(notify: notify);
  }

  // ---------------- events ----------------
  List<Map<String, dynamic>> get events =>
      (data['events'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  void addEvent(Map<String, dynamic> e) {
    e['id'] ??= newId();
    (data['events'] as List).add(e);
    changed();
  }

  void deleteEvent(String id) {
    (data['events'] as List).removeWhere((e) => e['id'] == id);
    changed();
  }

  /// Next occurrence of an in-app event on/after [from].
  static DateTime? nextOccurrence(Map e, DateTime from) {
    final m = (e['month'] as num).toInt(), d = (e['day'] as num).toInt();
    final f = DateTime(from.year, from.month, from.day);
    if (e['yearly'] == true) {
      var x = DateTime(f.year, m, d);
      if (x.isBefore(f)) x = DateTime(f.year + 1, m, d);
      return x;
    }
    final x = DateTime((e['year'] as num).toInt(), m, d);
    return x.isBefore(f) ? null : x;
  }
}
