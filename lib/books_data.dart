// Books: EPUB import + parsing to plain paragraphs, shelves, highlights,
// reading log, goal, offline passage search (BM25) for "ask the book".
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:xml/xml.dart';

import 'store.dart';

class Para {
  final String t;
  final int h; // 0 = body, 1..6 heading level
  const Para(this.t, this.h);
}

class Chapter {
  final String title;
  final int start; // index of first paragraph in the flat list
  const Chapter(this.title, this.start);
}

class ParsedBook {
  final String title, author;
  final List<Para> paras;
  final List<Chapter> chapters;
  ParsedBook(this.title, this.author, this.paras, this.chapters);

  Map<String, dynamic> toJson() => {
        'title': title,
        'author': author,
        'p': [for (final p in paras) p.h == 0 ? p.t : [p.t, p.h]],
        'c': [for (final c in chapters) [c.title, c.start]],
      };

  static ParsedBook fromJson(Map<String, dynamic> j) => ParsedBook(
        j['title'] as String,
        j['author'] as String,
        [for (final p in j['p'] as List) p is String ? Para(p, 0) : Para(p[0] as String, (p[1] as num).toInt())],
        [for (final c in j['c'] as List) Chapter(c[0] as String, (c[1] as num).toInt())],
      );
}

// ------------------------------------------------------------------ EPUB parsing
const _entities = {
  '&nbsp;': '\u00A0', '&mdash;': '—', '&ndash;': '–', '&hellip;': '…', '&rsquo;': '’', '&lsquo;': '‘',
  '&ldquo;': '“', '&rdquo;': '”', '&copy;': '©', '&reg;': '®', '&trade;': '™', '&eacute;': 'é', '&egrave;': 'è',
  '&aacute;': 'á', '&iacute;': 'í', '&oacute;': 'ó', '&uacute;': 'ú', '&ntilde;': 'ñ', '&uuml;': 'ü', '&ouml;': 'ö',
  '&auml;': 'ä', '&ccedil;': 'ç', '&bull;': '•', '&middot;': '·', '&times;': '×', '&shy;': '',
};
const _blocks = {
  'p', 'div', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'li', 'blockquote', 'pre', 'tr', 'dt', 'dd', 'figcaption', 'section', 'article'
};

String _resolve(String base, String href) {
  final parts = base.split('/')..removeLast();
  for (final seg in Uri.decodeComponent(href.split('#').first).split('/')) {
    if (seg == '..') {
      if (parts.isNotEmpty) parts.removeLast();
    } else if (seg != '.' && seg.isNotEmpty) {
      parts.add(seg);
    }
  }
  return parts.join('/');
}

ParsedBook parseEpub(Uint8List bytes) {
  final zip = ZipDecoder().decodeBytes(bytes);
  ArchiveFile? find(String path) {
    for (final f in zip.files) {
      if (f.name == path || f.name.toLowerCase() == path.toLowerCase()) return f;
    }
    return null;
  }

  String read(ArchiveFile f) => utf8.decode(f.content as List<int>, allowMalformed: true);

  final container = XmlDocument.parse(read(find('META-INF/container.xml')!));
  final opfPath = container.findAllElements('rootfile').first.getAttribute('full-path')!;
  final opf = XmlDocument.parse(read(find(opfPath)!));
  String meta(String tag) {
    final e = opf.descendants.whereType<XmlElement>().where((e) => e.name.local == tag);
    return e.isEmpty ? '' : e.first.innerText.trim();
  }

  final title = meta('title');
  final author = meta('creator');
  final manifest = <String, String>{};
  for (final it in opf.descendants.whereType<XmlElement>().where((e) => e.name.local == 'item')) {
    manifest[it.getAttribute('id') ?? ''] = it.getAttribute('href') ?? '';
  }
  final spine = opf.descendants
      .whereType<XmlElement>()
      .where((e) => e.name.local == 'itemref')
      .map((e) => manifest[e.getAttribute('idref') ?? ''])
      .whereType<String>()
      .toList();

  final paras = <Para>[];
  final chapters = <Chapter>[];
  var n = 0;
  for (final href in spine) {
    final f = find(_resolve(opfPath, href));
    if (f == null) continue;
    final start = paras.length;
    String? chTitle;
    final html = read(f);
    final blocks = _extract(html);
    for (final b in blocks) {
      if (b.t.isEmpty) continue;
      if (b.h > 0 && chTitle == null) chTitle = b.t;
      paras.add(b);
    }
    if (paras.length > start) {
      n++;
      chapters.add(Chapter(chTitle ?? 'Section $n', start));
    }
  }
  return ParsedBook(title.isEmpty ? 'Untitled' : title, author, paras, chapters);
}

List<Para> _extract(String html) {
  var s = html;
  _entities.forEach((k, v) => s = s.replaceAll(k, v));
  final out = <Para>[];
  try {
    final doc = XmlDocument.parse(s);
    final body = doc.descendants.whereType<XmlElement>().firstWhere((e) => e.name.local == 'body', orElse: () => doc.rootElement);
    final buf = StringBuffer();
    var level = 0;
    void flush() {
      final t = buf.toString().replaceAll(RegExp(r'[ \t\r\f]+'), ' ').replaceAll(RegExp(r' *\n *'), '\n').trim();
      if (t.isNotEmpty) out.add(Para(t, level));
      buf.clear();
      level = 0;
    }

    void walk(XmlNode node) {
      for (final c in node.children) {
        if (c is XmlText) {
          buf.write(c.value);
        } else if (c is XmlCDATA) {
          buf.write(c.value);
        } else if (c is XmlElement) {
          final tag = c.name.local.toLowerCase();
          if (tag == 'script' || tag == 'style' || tag == 'head') continue;
          if (tag == 'br') {
            buf.write('\n');
            continue;
          }
          if (_blocks.contains(tag)) {
            flush();
            if (tag.length == 2 && tag[0] == 'h' && int.tryParse(tag[1]) != null) level = int.parse(tag[1]);
            walk(c);
            flush();
          } else {
            walk(c);
          }
        }
      }
    }

    walk(body);
    flush();
  } catch (_) {
    // not well-formed: fall back to tag stripping
    final body = RegExp(r'<body[^>]*>([\s\S]*)</body>', caseSensitive: false).firstMatch(s)?.group(1) ?? s;
    for (final chunk in body.split(RegExp(r'</(p|div|h\d|li|blockquote)>', caseSensitive: false))) {
      final t = chunk.replaceAll(RegExp(r'<[^>]+>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
      if (t.isNotEmpty) out.add(Para(t, 0));
    }
  }
  return out;
}

ParsedBook _decodeBook(String s) => ParsedBook.fromJson(jsonDecode(s) as Map<String, dynamic>);

// ------------------------------------------------------------------ library
class Books {
  static List<dynamic> get _raw => (AppStore.I.data['books'] ??= <dynamic>[]) as List<dynamic>;
  static List<Map<String, dynamic>> get all => _raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();

  static Map<String, dynamic>? byId(String id) {
    for (final b in _raw) {
      if (b['id'] == id) return b as Map<String, dynamic>;
    }
    return null;
  }

  static void update(String id, Map<String, dynamic> patch, {bool notify = true}) {
    byId(id)?.addAll(patch);
    AppStore.I.changed(notify: notify);
  }

  static Map<String, dynamic> get settings =>
      (AppStore.I.data['readSettings'] ??= <String, dynamic>{'goalMin': 20, 'staleDays': 5, 'font': 18.0, 'line': 1.6, 'page': 'auto'})
          as Map<String, dynamic>;

  static Future<Directory> _dir() async {
    final d = Directory('${(await getApplicationDocumentsDirectory()).path}/books');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static Future<Map<String, dynamic>> importEpub(String path) async {
    final bytes = await File(path).readAsBytes();
    final pb = await compute(parseEpub, bytes);
    if (pb.paras.isEmpty) throw Exception('No readable text found in this EPUB');
    final id = newId();
    final dir = await _dir();
    await File('${dir.path}/$id.json').writeAsString(jsonEncode(pb.toJson()));
    final words = pb.paras.fold<int>(0, (a, p) => a + p.t.split(' ').length);
    final b = <String, dynamic>{
      'id': id,
      'kind': 'epub',
      'title': pb.title,
      'author': pb.author,
      'shelf': 'reading',
      'pos': 0,
      'paras': pb.paras.length,
      'words': words,
      'added': DateTime.now().toIso8601String(),
      'lastOpened': DateTime.now().toIso8601String(),
      'highlights': <dynamic>[],
      'bookmarks': <dynamic>[],
    };
    _raw.add(b);
    AppStore.I.changed();
    return b;
  }

  static void addPhysical(String title, String author, int pages) {
    _raw.add(<String, dynamic>{
      'id': newId(),
      'kind': 'physical',
      'title': title,
      'author': author,
      'shelf': 'reading',
      'page': 0,
      'pages': pages,
      'added': DateTime.now().toIso8601String(),
      'lastOpened': DateTime.now().toIso8601String(),
      'highlights': <dynamic>[],
      'bookmarks': <dynamic>[],
    });
    AppStore.I.changed();
  }

  static Future<void> delete(String id) async {
    _raw.removeWhere((b) => b['id'] == id);
    final f = File('${(await _dir()).path}/$id.json');
    if (await f.exists()) await f.delete();
    _cache.remove(id);
    AppStore.I.changed();
  }

  static final _cache = <String, ParsedBook>{};
  static Future<ParsedBook?> content(String id) async {
    if (_cache.containsKey(id)) return _cache[id];
    final f = File('${(await _dir()).path}/$id.json');
    if (!await f.exists()) return null;
    final pb = await compute(_decodeBook, await f.readAsString());
    _cache[id] = pb;
    return pb;
  }

  static double progress(Map b) {
    if (b['kind'] == 'physical') {
      final pages = (b['pages'] as num?)?.toInt() ?? 0;
      return pages == 0 ? 0 : ((b['page'] as num).toInt() / pages).clamp(0, 1).toDouble();
    }
    final n = (b['paras'] as num?)?.toInt() ?? 1;
    return n <= 1 ? 0 : ((b['pos'] as num).toInt() / (n - 1)).clamp(0, 1).toDouble();
  }

  // ---- reading log ----
  static Map<String, dynamic> get log => (AppStore.I.data['readingLog'] ??= <String, dynamic>{}) as Map<String, dynamic>;

  static void addMinutes(double minutes, {String? bookId}) {
    final d = (log[dayKey(DateTime.now())] ??= <String, dynamic>{'min': 0.0, 'pages': 0}) as Map<String, dynamic>;
    d['min'] = ((d['min'] as num?) ?? 0).toDouble() + minutes;
    if (bookId != null) {
      final per = (d['books'] ??= <String, dynamic>{}) as Map<String, dynamic>;
      per[bookId] = ((per[bookId] as num?) ?? 0).toDouble() + minutes;
    }
    AppStore.I.changed(notify: false);
  }

  static void addPages(int pages, {String? bookId}) {
    final d = (log[dayKey(DateTime.now())] ??= <String, dynamic>{'min': 0.0, 'pages': 0}) as Map<String, dynamic>;
    d['pages'] = ((d['pages'] as num?) ?? 0).toInt() + pages;
    // a physical page is counted as about 2 minutes toward the goal
    d['min'] = ((d['min'] as num?) ?? 0).toDouble() + pages * 2;
    if (bookId != null) {
      final per = (d['books'] ??= <String, dynamic>{}) as Map<String, dynamic>;
      per[bookId] = ((per[bookId] as num?) ?? 0).toDouble() + pages * 2;
    }
    AppStore.I.changed();
  }

  static double minutesOn(DateTime d) => ((log[dayKey(d)]?['min'] as num?) ?? 0).toDouble();
  static int goalMin() => ((settings['goalMin'] as num?) ?? 20).toInt();

  static int streak() {
    var d = DateTime.now();
    if (minutesOn(d) < goalMin()) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (minutesOn(d) >= goalMin()) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  static List<Map<String, dynamic>> stale() {
    final days = ((settings['staleDays'] as num?) ?? 5).toInt();
    return all.where((b) {
      if (b['shelf'] != 'reading') return false;
      final last = DateTime.tryParse(b['lastOpened'] as String? ?? '') ?? DateTime.now();
      return DateTime.now().difference(last).inDays >= days;
    }).toList();
  }

  /// Plain-text weekly summary (used in the notification and the email).
  static String weeklySummary() {
    final now = DateTime.now();
    var mins = 0.0, pages = 0, goalDays = 0;
    final per = <String, double>{};
    for (var i = 0; i < 7; i++) {
      final d = now.subtract(Duration(days: i));
      final e = log[dayKey(d)] as Map?;
      if (e == null) continue;
      mins += ((e['min'] as num?) ?? 0).toDouble();
      pages += ((e['pages'] as num?) ?? 0).toInt();
      if (((e['min'] as num?) ?? 0) >= goalMin()) goalDays++;
      (e['books'] as Map?)?.forEach((k, v) => per['$k'] = (per['$k'] ?? 0) + (v as num).toDouble());
    }
    final lines = <String>[
      'Reading summary, ${dayKey(now.subtract(const Duration(days: 6)))} to ${dayKey(now)}',
      '',
      'Time read: ${mins.round()} min (goal met on $goalDays of 7 days, streak ${streak()} days)',
      if (pages > 0) 'Physical pages: $pages',
      '',
      'By book:',
      for (final e in per.entries)
        if (byId(e.key) != null) '- ${byId(e.key)!['title']}: ${e.value.round()} min, ${(progress(byId(e.key)!) * 100).round()}% done',
      '',
      'Currently reading:',
      for (final b in all.where((b) => b['shelf'] == 'reading')) '- ${b['title']} (${(progress(b) * 100).round()}%)',
      if (stale().isNotEmpty) ...['', 'Not opened lately:', for (final b in stale()) '- ${b['title']}'],
    ];
    return lines.join('\n');
  }
}

// ------------------------------------------------------------------ ask the book (offline BM25)
const _stop = {
  'the', 'and', 'for', 'are', 'was', 'were', 'what', 'who', 'why', 'how', 'when', 'where', 'which', 'with', 'that',
  'this', 'from', 'about', 'into', 'does', 'did', 'his', 'her', 'their', 'them', 'they', 'you', 'your', 'has', 'have',
  'had', 'not', 'but', 'all', 'can', 'will', 'would', 'should', 'could', 'there', 'than', 'then', 'its', 'is', 'of',
  'to', 'in', 'on', 'a', 'an', 'it', 'be', 'as', 'at', 'by', 'or', 'do', 'he', 'she', 'we', 'i', 'me', 'my', 'so', 'if',
  'tell', 'explain', 'mean', 'means', 'book', 'author', 'say', 'says',
};

String _stem(String w) {
  for (final suf in ['ing', 'edly', 'ed', 'ies', 'es', 's', 'ly']) {
    if (w.length > suf.length + 3 && w.endsWith(suf)) return w.substring(0, w.length - suf.length);
  }
  return w;
}

List<String> _tokens(String s) => RegExp(r"[a-z0-9\u0600-\u06FF']+")
    .allMatches(s.toLowerCase())
    .map((m) => m.group(0)!)
    .where((w) => w.length > 2 && !_stop.contains(w))
    .map(_stem)
    .toList();

class Hit {
  final int index;
  final double score;
  Hit(this.index, this.score);
}

/// Ranks paragraphs (each joined with its neighbour for context) by BM25.
List<Hit> askBook(ParsedBook b, String question, {int top = 8}) {
  final q = _tokens(question).toSet();
  if (q.isEmpty) return [];
  final docs = <List<String>>[];
  for (var i = 0; i < b.paras.length; i++) {
    final next = i + 1 < b.paras.length ? b.paras[i + 1].t : '';
    docs.add(_tokens('${b.paras[i].t} $next'));
  }
  final avg = docs.fold<int>(0, (a, d) => a + d.length) / math.max(1, docs.length);
  final df = <String, int>{};
  for (final d in docs) {
    for (final t in d.toSet()) {
      if (q.contains(t)) df[t] = (df[t] ?? 0) + 1;
    }
  }
  final hits = <Hit>[];
  const k1 = 1.4, bb = 0.75;
  for (var i = 0; i < docs.length; i++) {
    final d = docs[i];
    if (d.isEmpty) continue;
    var s = 0.0;
    var matched = 0;
    for (final t in q) {
      final f = d.where((x) => x == t).length;
      if (f == 0) continue;
      matched++;
      final idf = math.log(1 + (docs.length - df[t]! + 0.5) / (df[t]! + 0.5));
      s += idf * f * (k1 + 1) / (f + k1 * (1 - bb + bb * d.length / avg));
    }
    if (s > 0) hits.add(Hit(i, s * (1 + 0.5 * matched / q.length)));
  }
  hits.sort((a, b) => b.score.compareTo(a.score));
  // drop near-duplicates (neighbouring paragraphs)
  final out = <Hit>[];
  for (final h in hits) {
    if (out.any((o) => (o.index - h.index).abs() <= 1)) continue;
    out.add(h);
    if (out.length >= top) break;
  }
  return out;
}

List<String> queryTerms(String q) => _tokens(q);
