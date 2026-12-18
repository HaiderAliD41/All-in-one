// Quran text, translations and reading progress.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'store.dart';

class Surah {
  final int n, order, count;
  final String name, ar, tr, place;
  final bool bism;
  int first = 0; // index of first verse in Quran.verses
  Surah(this.n, this.name, this.ar, this.tr, this.place, this.order, this.count, this.bism);
}

class Ayah {
  final int idx; // 0..6235
  final int s, v, juz, page;
  final String ar, en, ur;
  final bool sajdah;
  Ayah(this.idx, this.s, this.v, this.juz, this.page, this.ar, this.en, this.ur, this.sajdah);
  String get key => '$s:$v';
}

class Quran {
  static final Quran I = Quran._();
  Quran._();

  bool loaded = false;
  late List<Surah> surahs;
  late List<Ayah> ayahs;
  late Map<String, dynamic> info;
  String enName = '', urName = '';
  Future<void>? _loading;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final raw = await rootBundle.loadString('assets/quran/quran.json');
    final infoRaw = await rootBundle.loadString('assets/quran/info.json');
    final parsed = await compute(_parse, [raw, infoRaw]);
    surahs = [
      for (final c in parsed[0] as List)
        Surah(c['n'], c['name'], c['ar'], c['tr'], c['place'], c['order'], c['count'], c['bism'] ?? true)
    ];
    final vs = parsed[1] as List;
    ayahs = [
      for (var i = 0; i < vs.length; i++)
        Ayah(i, vs[i][0], vs[i][1], vs[i][2], vs[i][3], vs[i][4], vs[i][5], vs[i][6], vs[i][7] == true)
    ];
    for (var i = ayahs.length - 1; i >= 0; i--) {
      surahs[ayahs[i].s - 1].first = i;
    }
    info = parsed[2] as Map<String, dynamic>;
    enName = parsed[3] as String;
    urName = parsed[4] as String;
    loaded = true;
  }

  static List<dynamic> _parse(List<String> a) {
    final q = jsonDecode(a[0]) as Map<String, dynamic>;
    return [q['chapters'], q['verses'], jsonDecode(a[1]), q['en']['name'] ?? 'English', q['ur']['name'] ?? 'Urdu'];
  }

  Ayah byKey(String key) {
    final p = key.split(':').map(int.parse).toList();
    return ayahs[surahs[p[0] - 1].first + p[1] - 1];
  }

  List<Ayah> ofSurah(int n) {
    final s = surahs[n - 1];
    return ayahs.sublist(s.first, s.first + s.count);
  }

  List<int> juzRange(int j) {
    final first = ayahs.indexWhere((a) => a.juz == j);
    final last = ayahs.lastIndexWhere((a) => a.juz == j);
    return [first, last];
  }
}

/// Reading progress lives in the app store under 'quran'.
class QuranProgress {
  static Map<String, dynamic> get _q {
    final d = AppStore.I.data;
    return (d['quran'] ??= <String, dynamic>{
      'last': '1:1',
      'read': '', // '0'/'1' string, one char per ayah
      'days': <String, dynamic>{}, // date -> {'a': ayahs read, 'p': [pages]}
      'goalPages': 2,
      'bookmarks': <dynamic>[],
      'notes': <String, dynamic>{},
      'showEn': true,
      'showUr': true,
      'arSize': 28.0,
      'reminder': '21:00',
    }) as Map<String, dynamic>;
  }

  static Map<String, dynamic> get raw => _q;

  static String get last => _q['last'] as String;
  static int get goalPages => (_q['goalPages'] as num).toInt();

  static String _readStr() {
    var r = _q['read'] as String;
    if (r.length < 6236) r = r.padRight(6236, '0');
    return r;
  }

  static bool isRead(int idx) => _readStr().codeUnitAt(idx) == 49;

  static int readCount([int from = 0, int to = 6235]) {
    final r = _readStr();
    var n = 0;
    for (var i = from; i <= to; i++) {
      if (r.codeUnitAt(i) == 49) n++;
    }
    return n;
  }

  /// Mark ayahs as read (new ones count toward today's goal).
  static void markRead(Iterable<Ayah> list, {bool notify = true}) {
    final r = _readStr().split('');
    final day = (_q['days'] as Map<String, dynamic>)
        .putIfAbsent(dayKey(DateTime.now()), () => <String, dynamic>{'a': 0, 'p': <dynamic>[]}) as Map<String, dynamic>;
    final pages = List<int>.from((day['p'] as List).map((e) => (e as num).toInt()));
    var changed = false;
    for (final a in list) {
      if (r[a.idx] != '1') {
        r[a.idx] = '1';
        day['a'] = (day['a'] as num).toInt() + 1;
        changed = true;
      }
      if (!pages.contains(a.page)) {
        pages.add(a.page);
        changed = true;
      }
    }
    if (!changed) return;
    day['p'] = pages;
    _q['read'] = r.join();
    AppStore.I.changed(notify: notify);
  }

  static void setLast(Ayah a, {bool notify = false}) {
    if (_q['last'] == a.key) return;
    _q['last'] = a.key;
    AppStore.I.changed(notify: notify);
  }

  /// Reading time, stored in seconds per day under 's'.
  static void addSeconds(int secs) {
    if (secs < 3) return;
    final day = (_q['days'] as Map<String, dynamic>)
        .putIfAbsent(dayKey(DateTime.now()), () => <String, dynamic>{'a': 0, 'p': <dynamic>[]}) as Map<String, dynamic>;
    day['s'] = ((day['s'] as num?) ?? 0).toInt() + secs;
    AppStore.I.changed(notify: false);
  }

  static int secondsOn(DateTime d) => (((_q['days'] as Map)[dayKey(d)]?['s']) as num?)?.toInt() ?? 0;
  static int minutesOn(DateTime d) => (secondsOn(d) / 60).round();
  static int secondsLastDays(int n) {
    final now = DateTime.now();
    var t = 0;
    for (var i = 0; i < n; i++) {
      t += secondsOn(now.subtract(Duration(days: i)));
    }
    return t;
  }

  static int pagesOn(DateTime d) => ((_q['days'] as Map)[dayKey(d)]?['p'] as List?)?.length ?? 0;
  static int ayahsOn(DateTime d) => (((_q['days'] as Map)[dayKey(d)]?['a']) as num?)?.toInt() ?? 0;

  static int streak() {
    var d = DateTime.now();
    if (pagesOn(d) < goalPages) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (pagesOn(d) >= goalPages && goalPages > 0) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  static List<Map<String, dynamic>> get bookmarks =>
      (_q['bookmarks'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  static bool isBookmarked(String key) => bookmarks.any((b) => b['key'] == key);

  static void toggleBookmark(String key) {
    final l = _q['bookmarks'] as List;
    final i = l.indexWhere((b) => b['key'] == key);
    if (i >= 0) {
      l.removeAt(i);
    } else {
      l.add({'key': key, 'created': DateTime.now().toIso8601String()});
    }
    AppStore.I.changed();
  }

  static String note(String key) => ((_q['notes'] as Map)[key] as String?) ?? '';
  static void setNote(String key, String text) {
    final n = _q['notes'] as Map;
    text.trim().isEmpty ? n.remove(key) : n[key] = text.trim();
    AppStore.I.changed();
  }

  static void set(String k, dynamic v) {
    _q[k] = v;
    AppStore.I.changed();
  }
}

// ---------------------------------------------------------------- downloads
/// Tafsir / extra translations downloaded from quran.com, stored per resource.
class QuranDownloads {
  static const api = 'https://api.quran.com/api/v4';

  static Future<Directory> _dir() async {
    final d = Directory('${(await getApplicationDocumentsDirectory()).path}/quran_dl');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static Future<List<Map<String, dynamic>>> listTafsirs() async {
    final r = await http.get(Uri.parse('$api/resources/tafsirs'));
    final l = (jsonDecode(r.body)['tafsirs'] as List).cast<Map<String, dynamic>>();
    l.sort((a, b) => '${a['language_name']}${a['name']}'.compareTo('${b['language_name']}${b['name']}'));
    return l;
  }

  static Future<List<Map<String, dynamic>>> listTranslations() async {
    final r = await http.get(Uri.parse('$api/resources/translations'));
    final l = (jsonDecode(r.body)['translations'] as List).cast<Map<String, dynamic>>();
    l.sort((a, b) => '${a['language_name']}${a['name']}'.compareTo('${b['language_name']}${b['name']}'));
    return l;
  }

  static Map<String, dynamic> get installed =>
      (QuranProgress.raw['downloads'] ??= <String, dynamic>{}) as Map<String, dynamic>;

  /// Downloads a whole tafsir or translation (all 114 surahs) to a file.
  static Future<void> download(String kind, int id, String name, void Function(double) progress) async {
    final out = <String, String>{};
    for (var ch = 1; ch <= 114; ch++) {
      var page = 1;
      while (true) {
        final url = kind == 'tafsir'
            ? '$api/tafsirs/$id/by_chapter/$ch?per_page=50&page=$page'
            : '$api/verses/by_chapter/$ch?translations=$id&fields=verse_key&per_page=50&page=$page';
        final r = await http.get(Uri.parse(url));
        if (r.statusCode != 200) throw Exception('quran.com error ${r.statusCode}');
        final j = jsonDecode(r.body) as Map<String, dynamic>;
        if (kind == 'tafsir') {
          for (final t in j['tafsirs'] as List) {
            out[t['verse_key'] as String] = t['text'] as String;
          }
        } else {
          for (final v in j['verses'] as List) {
            final tl = v['translations'] as List;
            if (tl.isNotEmpty) out[v['verse_key'] as String] = _strip(tl.first['text'] as String);
          }
        }
        final next = (j['pagination'] as Map?)?['next_page'];
        if (next == null) break;
        page++;
      }
      progress(ch / 114);
    }
    final f = File('${(await _dir()).path}/${kind}_$id.json');
    await f.writeAsString(jsonEncode(out));
    installed['${kind}_$id'] = {'kind': kind, 'id': id, 'name': name};
    AppStore.I.changed();
    _cache.remove('${kind}_$id');
  }

  static Future<void> remove(String key) async {
    final f = File('${(await _dir()).path}/$key.json');
    if (await f.exists()) await f.delete();
    installed.remove(key);
    _cache.remove(key);
    AppStore.I.changed();
  }

  static final _cache = <String, Map<String, dynamic>>{};
  static Future<String?> text(String key, String verseKey) async {
    if (!_cache.containsKey(key)) {
      final f = File('${(await _dir()).path}/$key.json');
      if (!await f.exists()) return null;
      _cache[key] = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    }
    return _cache[key]![verseKey] as String?;
  }

  /// Online tafsir for one ayah (when nothing is downloaded).
  static Future<String?> onlineTafsir(int id, String verseKey) async {
    final r = await http.get(Uri.parse('$api/tafsirs/$id/by_ayah/$verseKey'));
    if (r.statusCode != 200) return null;
    return (jsonDecode(r.body)['tafsir'] as Map?)?['text'] as String?;
  }

  static String _strip(String t) =>
      t.replaceAll(RegExp(r'<sup[^>]*>.*?</sup>'), '').replaceAll(RegExp(r'<[^>]+>'), '').trim();
}

String htmlToText(String html) => html
    .replaceAll(RegExp(r'<(br|/p|/h\d|/li)[^>]*>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'<h\d[^>]*>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'<[^>]+>'), '')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll(RegExp(r'\n\s*\n\s*\n+'), '\n\n')
    .trim();
