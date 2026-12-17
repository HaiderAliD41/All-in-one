import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:url_launcher/url_launcher.dart';

import '../books_data.dart';
import '../notify.dart';
import '../store.dart';
import '../widgets.dart';

const shelves = {'reading': 'Reading', 'want': 'Want to read', 'paused': 'Paused', 'finished': 'Finished'};

class BooksScreen extends StatefulWidget {
  const BooksScreen({super.key});
  @override
  State<BooksScreen> createState() => _BooksScreenState();
}

class _BooksScreenState extends State<BooksScreen> {
  String _shelf = 'reading';
  bool _busy = false;

  Future<void> _import() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.any);
    final path = r?.files.single.path;
    if (path == null) return;
    if (!path.toLowerCase().endsWith('.epub')) {
      if (mounted) toast(context, 'Please pick an .epub file');
      return;
    }
    setState(() => _busy = true);
    try {
      final b = await Books.importEpub(path);
      if (mounted) {
        toast(context, 'Added "${b['title']}"');
        openBook(context, b['id'] as String);
      }
    } catch (e) {
      if (mounted) toast(context, 'Could not read this EPUB: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _addPhysical() async {
    final t = TextEditingController(), a = TextEditingController(), p = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add a paper book'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: t, decoration: const InputDecoration(hintText: 'Title'), autofocus: true),
          const SizedBox(height: 8),
          TextField(controller: a, decoration: const InputDecoration(hintText: 'Author')),
          const SizedBox(height: 8),
          TextField(controller: p, decoration: const InputDecoration(hintText: 'Total pages'), keyboardType: TextInputType.number),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
        ],
      ),
    );
    if (ok == true && t.text.trim().isNotEmpty) {
      Books.addPhysical(t.text.trim(), a.text.trim(), int.tryParse(p.text.trim()) ?? 0);
      Notify.rescheduleAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppStore.I,
      builder: (context, _) {
        final p = Pal.of(context);
        final now = DateTime.now();
        final today = Books.minutesOn(now);
        final goal = Books.goalMin();
        final list = Books.all.where((b) => (b['shelf'] ?? 'reading') == _shelf).toList()
          ..sort((a, b) => ((b['lastOpened'] as String?) ?? '').compareTo((a['lastOpened'] as String?) ?? ''));
        final stale = Books.stale();
        return Scaffold(
          appBar: AppBar(title: const Text('Books'), actions: [
            IconButton(
                icon: const Icon(Icons.tune),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReadingSettingsScreen()))),
          ]),
          floatingActionButton: FloatingActionButton.extended(
            icon: const Icon(Icons.add),
            label: const Text('Add book'),
            onPressed: _busy
                ? null
                : () => showModalBottomSheet(
                      context: context,
                      builder: (ctx) => SafeArea(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          ListTile(
                            leading: const Icon(Icons.upload_file),
                            title: const Text('Import EPUB'),
                            subtitle: Text('From your phone\'s files', style: muted(ctx)),
                            onTap: () {
                              Navigator.pop(ctx);
                              _import();
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.menu_book),
                            title: const Text('Add a paper book'),
                            subtitle: Text('Track by page number', style: muted(ctx)),
                            onTap: () {
                              Navigator.pop(ctx);
                              _addPhysical();
                            },
                          ),
                        ]),
                      ),
                    ),
          ),
          body: ListView(padding: const EdgeInsets.only(bottom: 90), children: [
            if (_busy) const LinearProgressIndicator(),
            // ---- goal + week ----
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  SizedBox(
                    width: 74,
                    height: 74,
                    child: Stack(alignment: Alignment.center, children: [
                      SizedBox(
                        width: 74,
                        height: 74,
                        child: CircularProgressIndicator(
                          value: (today / goal).clamp(0, 1).toDouble(),
                          strokeWidth: 7,
                          strokeCap: StrokeCap.round,
                          backgroundColor: p.faint,
                          color: p.primary,
                        ),
                      ),
                      Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('${today.round()}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text)),
                        Text('/$goal min', style: TextStyle(fontSize: 10, color: p.muted)),
                      ]),
                    ]),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Reading streak ${Books.streak()} days', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: p.text)),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 46,
                        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          for (var i = 6; i >= 0; i--)
                            Builder(builder: (ctx) {
                              final d = now.subtract(Duration(days: i));
                              final m = Books.minutesOn(d);
                              return Expanded(
                                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                                  Container(
                                    height: (m / (goal * 1.5) * 30).clamp(2, 30).toDouble(),
                                    margin: const EdgeInsets.symmetric(horizontal: 3),
                                    decoration: BoxDecoration(
                                      color: m >= goal ? p.primary : p.primary.withValues(alpha: 0.35),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(DateFormat('E').format(d).substring(0, 1), style: TextStyle(fontSize: 10, color: p.muted)),
                                ]),
                              );
                            }),
                        ]),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.summarize_outlined, size: 18),
                    label: const Text('Weekly summary'),
                    onPressed: () => showWeeklySummary(context),
                  ),
                ),
              ]),
            ),
            // ---- stale nudges ----
            for (final b in stale.take(2))
              Card(
                color: p.warn.withValues(alpha: 0.12),
                child: ListTile(
                  leading: Icon(Icons.hourglass_bottom, color: p.warn),
                  title: Text('Pick up "${b['title']}" again?'),
                  subtitle: Text('Not opened for ${DateTime.now().difference(DateTime.parse(b['lastOpened'] as String)).inDays} days · ${(Books.progress(b) * 100).round()}% done',
                      style: muted(context)),
                  onTap: () => openBook(context, b['id'] as String),
                ),
              ),
            // ---- shelves ----
            SizedBox(
              height: 52,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(14, 8, 14, 4), children: [
                for (final e in shelves.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${e.value} (${Books.all.where((b) => (b['shelf'] ?? 'reading') == e.key).length})'),
                      selected: _shelf == e.key,
                      onSelected: (_) => setState(() => _shelf = e.key),
                    ),
                  ),
              ]),
            ),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_shelf == 'reading' ? 'No books yet. Tap "Add book" to import an EPUB or add a paper book.' : 'Nothing on this shelf.',
                    style: muted(context)),
              ),
            for (final b in list) _BookCard(b: b),
          ]),
        );
      },
    );
  }
}

class _BookCard extends StatelessWidget {
  final Map<String, dynamic> b;
  const _BookCard({required this.b});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final prog = Books.progress(b);
    final physical = b['kind'] == 'physical';
    final hue = (b['title'] as String).codeUnits.fold<int>(0, (a, c) => a + c) % 360;
    final last = DateTime.tryParse(b['lastOpened'] as String? ?? '');
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => physical ? updatePage(context, b) : openBook(context, b['id'] as String),
        onLongPress: () => bookMenu(context, b),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Container(
              width: 56,
              height: 80,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [HSLColor.fromAHSL(1, hue.toDouble(), 0.45, 0.45).toColor(), HSLColor.fromAHSL(1, (hue + 40) % 360.0, 0.5, 0.3).toColor()],
                ),
              ),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(4),
              child: Text((b['title'] as String).split(' ').take(3).join('\n'),
                  textAlign: TextAlign.center, maxLines: 3, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b['title'] as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: p.text)),
                if ((b['author'] as String? ?? '').isNotEmpty) Text(b['author'] as String, style: muted(context)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: prog, minHeight: 5, color: p.primary, backgroundColor: p.faint),
                ),
                const SizedBox(height: 4),
                Text(
                    '${(prog * 100).round()}%'
                    '${physical ? ' · page ${b['page']} of ${b['pages']}' : ''}'
                    '${last != null ? ' · opened ${_ago(last)}' : ''}'
                    '${((b['highlights'] as List?)?.length ?? 0) > 0 ? ' · ${(b['highlights'] as List).length} highlights' : ''}',
                    style: muted(context).copyWith(fontSize: 12)),
              ]),
            ),
            IconButton(icon: const Icon(Icons.more_vert), onPressed: () => bookMenu(context, b)),
          ]),
        ),
      ),
    );
  }

  String _ago(DateTime d) {
    final days = DateTime.now().difference(d).inDays;
    return days == 0 ? 'today' : days == 1 ? 'yesterday' : '$days days ago';
  }
}

void openBook(BuildContext context, String id) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => ReaderScreen(bookId: id)));
}

Future<void> updatePage(BuildContext context, Map<String, dynamic> b) async {
  final c = TextEditingController(text: '${b['page']}');
  final v = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(b['title'] as String),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: 'I\'m on page… (of ${b['pages']})'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text.trim())), child: const Text('Save')),
      ],
    ),
  );
  if (v == null) return;
  final old = (b['page'] as num).toInt();
  final pages = (b['pages'] as num?)?.toInt() ?? 0;
  if (v > old) Books.addPages(v - old, bookId: b['id'] as String);
  Books.update(b['id'] as String, {
    'page': v,
    'lastOpened': DateTime.now().toIso8601String(),
    if (pages > 0 && v >= pages) 'shelf': 'finished',
  });
  Notify.rescheduleAll();
}

Future<void> bookMenu(BuildContext context, Map<String, dynamic> b) async {
  await showModalBottomSheet(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: Text(b['title'] as String, maxLines: 1), subtitle: Text('Move to shelf', style: muted(ctx))),
        Wrap(spacing: 8, children: [
          for (final e in shelves.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: (b['shelf'] ?? 'reading') == e.key,
              onSelected: (_) {
                Books.update(b['id'] as String, {'shelf': e.key});
                Navigator.pop(ctx);
              },
            ),
        ]),
        if (b['kind'] == 'physical')
          ListTile(
            leading: const Icon(Icons.edit),
            title: const Text('Update page'),
            onTap: () {
              Navigator.pop(ctx);
              updatePage(context, b);
            },
          ),
        if (((b['highlights'] as List?)?.isNotEmpty ?? false) || ((b['bookmarks'] as List?)?.isNotEmpty ?? false))
          ListTile(
            leading: const Icon(Icons.format_quote),
            title: const Text('Highlights & bookmarks'),
            onTap: () {
              Navigator.pop(ctx);
              openBook(context, b['id'] as String);
            },
          ),
        ListTile(
          leading: const Icon(Icons.delete_outline),
          title: const Text('Remove book'),
          onTap: () async {
            final ok = await showDialog<bool>(
              context: ctx,
              builder: (d) => AlertDialog(
                title: const Text('Remove this book?'),
                content: const Text('Its highlights and notes will be removed too.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Remove')),
                ],
              ),
            );
            if (ok == true) {
              await Books.delete(b['id'] as String);
              if (ctx.mounted) Navigator.pop(ctx);
            }
          },
        ),
      ]),
    ),
  );
}

Future<void> showWeeklySummary(BuildContext context) async {
  final text = Books.weeklySummary();
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('This week', style: Theme.of(ctx).textTheme.titleLarge),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.5),
          child: SingleChildScrollView(child: SelectableText(text, style: const TextStyle(fontSize: 14, height: 1.5))),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          icon: const Icon(Icons.email_outlined),
          label: const Text('Email it to me'),
          onPressed: () => emailSummary(text),
        ),
      ]),
    ),
  );
}

Future<void> emailSummary(String text) async {
  final to = (AppStore.I.settings['account'] as String?) ?? '';
  final uri = Uri.parse(
      'mailto:$to?subject=${Uri.encodeComponent('Weekly reading summary')}&body=${Uri.encodeComponent(text)}');
  await launchUrl(uri);
}

// ===================================================================== reader
const _hlColors = [Color(0xFFFFE066), Color(0xFF8CE99A), Color(0xFF74C0FC), Color(0xFFFFA8A8)];

class ReaderScreen extends StatefulWidget {
  final String bookId;
  const ReaderScreen({super.key, required this.bookId});
  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> with WidgetsBindingObserver {
  ParsedBook? _book;
  String? _err;
  final _items = ItemScrollController();
  final _pos = ItemPositionsListener.create();
  final _watch = Stopwatch();
  int _cur = 0;
  Timer? _saveT;

  Map<String, dynamic> get _b => Books.byId(widget.bookId)!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Books.content(widget.bookId).then((pb) {
      if (!mounted) return;
      setState(() {
        _book = pb;
        if (pb == null) _err = 'Book file missing';
      });
    });
    _cur = (_b['pos'] as num?)?.toInt() ?? 0;
    Books.update(widget.bookId, {'lastOpened': DateTime.now().toIso8601String(), if (_b['shelf'] == 'want') 'shelf': 'reading'},
        notify: false);
    _pos.itemPositions.addListener(_onScroll);
    _watch.start();
  }

  void _flushTime() {
    final m = _watch.elapsed.inSeconds / 60.0;
    _watch.reset();
    if (m > 0.1) Books.addMinutes(m, bookId: widget.bookId);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _watch.stop();
      _flushTime();
    } else if (state == AppLifecycleState.resumed) {
      _watch.start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pos.itemPositions.removeListener(_onScroll);
    _watch.stop();
    _flushTime();
    _saveT?.cancel();
    Books.update(widget.bookId, {'pos': _cur}, notify: false);
    AppStore.I.changed();
    super.dispose();
  }

  void _onScroll() {
    final v = _pos.itemPositions.value.where((p) => p.itemTrailingEdge > 0.02).toList();
    if (v.isEmpty) return;
    v.sort((a, b) => a.index.compareTo(b.index));
    final i = v.first.index;
    if (i != _cur) {
      setState(() => _cur = i);
      _saveT?.cancel();
      _saveT = Timer(const Duration(seconds: 2), () {
        final n = _book?.paras.length ?? 1;
        Books.update(widget.bookId, {'pos': _cur, if (_cur >= n - 2) 'shelf': 'finished'}, notify: false);
      });
    }
  }

  Map<String, dynamic> get _rs => Books.settings;

  ({Color bg, Color fg}) _colors(BuildContext c) {
    final p = Pal.of(c);
    return switch (_rs['page'] as String? ?? 'auto') {
      'paper' => (bg: const Color(0xFFF4ECD8), fg: const Color(0xFF3B2F20)),
      'white' => (bg: Colors.white, fg: const Color(0xFF1B1B1B)),
      'black' => (bg: Colors.black, fg: const Color(0xFFCFCFCF)),
      _ => (bg: p.bg, fg: p.text),
    };
  }

  String _chapterOf(int i) {
    final b = _book!;
    var t = '';
    for (final c in b.chapters) {
      if (c.start <= i) t = c.title;
    }
    return t;
  }

  List<dynamic> get _hls => (_b['highlights'] as List?) ?? [];

  void _addHighlight(int para, int s, int e, int color, {String note = ''}) {
    if (e <= s) return;
    final l = List<dynamic>.from(_hls)
      ..add({'p': para, 's': s, 'e': e, 'c': color, 'note': note, 'created': DateTime.now().toIso8601String()});
    Books.update(widget.bookId, {'highlights': l});
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    if (_book == null) {
      return Scaffold(appBar: AppBar(), body: Center(child: _err != null ? Text(_err!) : const CircularProgressIndicator()));
    }
    final b = _book!;
    final cols = _colors(context);
    final fs = ((_rs['font'] as num?) ?? 18).toDouble();
    final lh = ((_rs['line'] as num?) ?? 1.6).toDouble();
    final prog = b.paras.length <= 1 ? 0.0 : _cur / (b.paras.length - 1);
    final wordsLeft = b.paras.skip(_cur).fold<int>(0, (a, x) => a + x.t.split(' ').length);
    final bms = ((_b['bookmarks'] as List?) ?? []).map((e) => (e['p'] as num).toInt()).toSet();
    return Scaffold(
      backgroundColor: cols.bg,
      appBar: AppBar(
        backgroundColor: cols.bg,
        foregroundColor: cols.fg,
        title: Text(_b['title'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, color: cols.fg)),
        actions: [
          IconButton(icon: const Icon(Icons.question_answer_outlined), tooltip: 'Ask the book', onPressed: () => _ask(context)),
          IconButton(icon: const Icon(Icons.toc), tooltip: 'Contents', onPressed: () => _contents(context)),
          IconButton(
            icon: Icon(bms.contains(_cur) ? Icons.bookmark : Icons.bookmark_border),
            onPressed: () {
              final l = List<dynamic>.from((_b['bookmarks'] as List?) ?? []);
              final i = l.indexWhere((e) => e['p'] == _cur);
              if (i >= 0) {
                l.removeAt(i);
              } else {
                l.add({'p': _cur, 'label': _chapterOf(_cur), 'created': DateTime.now().toIso8601String()});
              }
              Books.update(widget.bookId, {'bookmarks': l});
              setState(() {});
            },
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'notes') _notes(context);
              if (v == 'look') _look(context);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'notes', child: Text('Highlights, notes & bookmarks')),
              PopupMenuItem(value: 'look', child: Text('Text size & page colour')),
            ],
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ScrollablePositionedList.builder(
            itemScrollController: _items,
            itemPositionsListener: _pos,
            initialScrollIndex: _cur.clamp(0, b.paras.length - 1),
            itemCount: b.paras.length,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            itemBuilder: (ctx, i) => _para(ctx, i, b.paras[i], cols.fg, fs, lh, bms.contains(i)),
          ),
        ),
        Container(
          color: cols.bg,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Column(children: [
            Row(children: [
              Expanded(
                  child: Text(_chapterOf(_cur), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: cols.fg.withValues(alpha: 0.6)))),
              Text('${(prog * 100).toStringAsFixed(0)}% · ${(wordsLeft / 230).round()} min left',
                  style: TextStyle(fontSize: 12, color: cols.fg.withValues(alpha: 0.6))),
            ]),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(trackHeight: 3, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6)),
              child: Slider(
                value: prog.clamp(0, 1).toDouble(),
                activeColor: p.primary,
                onChanged: (v) {
                  final i = (v * (b.paras.length - 1)).round();
                  _items.jumpTo(index: i);
                  setState(() => _cur = i);
                },
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _para(BuildContext context, int i, Para para, Color fg, double fs, double lh, bool bookmarked) {
    final hl = _hls.where((h) => (h['p'] as num).toInt() == i).toList()
      ..sort((a, b) => (a['s'] as num).compareTo(b['s'] as num));
    final t = para.t;
    final spans = <TextSpan>[];
    var at = 0;
    for (final h in hl) {
      final s = (h['s'] as num).toInt().clamp(0, t.length), e = (h['e'] as num).toInt().clamp(0, t.length);
      if (s < at || e <= s) continue;
      if (s > at) spans.add(TextSpan(text: t.substring(at, s)));
      spans.add(TextSpan(
        text: t.substring(s, e),
        style: TextStyle(backgroundColor: _hlColors[(h['c'] as num).toInt() % 4].withValues(alpha: 0.55), color: const Color(0xFF1B1B1B)),
      ));
      at = e;
    }
    if (at < t.length) spans.add(TextSpan(text: t.substring(at)));
    final style = para.h > 0
        ? TextStyle(fontSize: fs * (para.h <= 2 ? 1.45 : 1.2), fontWeight: FontWeight.w700, height: 1.3, color: fg, fontFamily: 'Literata')
        : TextStyle(fontSize: fs, height: lh, color: fg, fontFamily: 'Literata');
    final notes = hl.where((h) => (h['note'] as String? ?? '').isNotEmpty).toList();
    return Padding(
      padding: EdgeInsets.only(top: para.h > 0 ? 22 : 0, bottom: para.h > 0 ? 10 : 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (bookmarked) Align(alignment: Alignment.centerRight, child: Icon(Icons.bookmark, size: 16, color: Pal.of(context).accent)),
        SelectableText.rich(
          TextSpan(style: style, children: spans),
          contextMenuBuilder: (ctx, state) {
            final sel = state.textEditingValue.selection;
            final s = sel.start, e = sel.end;
            final word = (s >= 0 && e > s && e <= t.length) ? t.substring(s, e).trim() : '';
            return AdaptiveTextSelectionToolbar.buttonItems(
              anchors: state.contextMenuAnchors,
              buttonItems: [
                ContextMenuButtonItem(
                  label: 'Highlight',
                  onPressed: () {
                    state.hideToolbar();
                    _addHighlight(i, s, e, 0);
                  },
                ),
                ContextMenuButtonItem(
                  label: 'Note',
                  onPressed: () async {
                    state.hideToolbar();
                    final n = await _noteDialog(context, '');
                    if (n != null) _addHighlight(i, s, e, 2, note: n);
                  },
                ),
                if (word.isNotEmpty && !word.contains(' '))
                  ContextMenuButtonItem(
                    label: 'Define',
                    onPressed: () {
                      state.hideToolbar();
                      showDefinition(context, word);
                    },
                  ),
                ContextMenuButtonItem(
                  label: 'Ask',
                  onPressed: () {
                    state.hideToolbar();
                    _ask(context, initial: word);
                  },
                ),
                ContextMenuButtonItem(
                  label: 'Copy',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: word));
                    state.hideToolbar();
                  },
                ),
              ],
            );
          },
        ),
        for (final n in notes)
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: _hlColors[2].withValues(alpha: 0.18), borderRadius: BorderRadius.circular(10)),
            child: Text('✎ ${n['note']}', style: TextStyle(fontSize: fs * 0.85, color: fg)),
          ),
      ]),
    );
  }

  Future<String?> _noteDialog(BuildContext context, String initial) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Note'),
        content: TextField(controller: c, maxLines: 5, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Save')),
        ],
      ),
    );
  }

  void _jump(int i) {
    _items.scrollTo(index: i, duration: const Duration(milliseconds: 350));
    setState(() => _cur = i);
  }

  Future<void> _contents(BuildContext context) async {
    final b = _book!;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (ctx, sc) => ListView(controller: sc, children: [
          for (final c in b.chapters)
            ListTile(
              title: Text(c.title, maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: Text('${(c.start * 100 / b.paras.length).round()}%', style: muted(ctx)),
              selected: _chapterOf(_cur) == c.title,
              onTap: () {
                Navigator.pop(ctx);
                _jump(c.start);
              },
            ),
        ]),
      ),
    );
  }

  Future<void> _notes(BuildContext context) async {
    final b = _book!;
    final hls = List<dynamic>.from(_hls)..sort((a, b) => (a['p'] as num).compareTo(b['p'] as num));
    final bms = List<dynamic>.from((_b['bookmarks'] as List?) ?? [])..sort((a, b) => (a['p'] as num).compareTo(b['p'] as num));
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        builder: (ctx, sc) => ListView(controller: sc, padding: const EdgeInsets.only(bottom: 30), children: [
          if (bms.isNotEmpty) const SectionTitle('Bookmarks'),
          for (final m in bms)
            ListTile(
              leading: const Icon(Icons.bookmark_outline),
              title: Text(m['label'] as String? ?? ''),
              subtitle: Text(b.paras[(m['p'] as num).toInt().clamp(0, b.paras.length - 1)].t, maxLines: 2, overflow: TextOverflow.ellipsis, style: muted(ctx)),
              onTap: () {
                Navigator.pop(ctx);
                _jump((m['p'] as num).toInt());
              },
            ),
          SectionTitle('Highlights (${hls.length})'),
          if (hls.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text('Long-press text while reading to highlight or add a note.', style: muted(ctx))),
          for (final h in hls)
            Builder(builder: (c2) {
              final pi = (h['p'] as num).toInt().clamp(0, b.paras.length - 1);
              final t = b.paras[pi].t;
              final s = (h['s'] as num).toInt().clamp(0, t.length), e = (h['e'] as num).toInt().clamp(0, t.length);
              return Dismissible(
                key: ValueKey(h['created']),
                direction: DismissDirection.endToStart,
                onDismissed: (_) {
                  final l = List<dynamic>.from(_hls)..removeWhere((x) => x['created'] == h['created']);
                  Books.update(widget.bookId, {'highlights': l});
                  setState(() {});
                },
                background: Container(color: Pal.of(c2).bad, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 20), child: const Icon(Icons.delete, color: Colors.white)),
                child: ListTile(
                  leading: Container(width: 6, height: 40, color: _hlColors[(h['c'] as num).toInt() % 4]),
                  title: Text('"${t.substring(s, e)}"', maxLines: 3, overflow: TextOverflow.ellipsis),
                  subtitle: Text([if ((h['note'] as String? ?? '').isNotEmpty) '✎ ${h['note']}', _chapterOf(pi)].join('\n'), style: muted(c2)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _jump(pi);
                  },
                ),
              );
            }),
          if (hls.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.copy),
                label: const Text('Copy all highlights'),
                onPressed: () {
                  final text = [
                    '${_b['title']} - highlights',
                    for (final h in hls)
                      () {
                        final t = b.paras[(h['p'] as num).toInt().clamp(0, b.paras.length - 1)].t;
                        final q = t.substring((h['s'] as num).toInt().clamp(0, t.length), (h['e'] as num).toInt().clamp(0, t.length));
                        return '• "$q"${(h['note'] as String? ?? '').isNotEmpty ? '\n  Note: ${h['note']}' : ''}';
                      }(),
                  ].join('\n\n');
                  Clipboard.setData(ClipboardData(text: text));
                  toast(ctx, 'Copied');
                },
              ),
            ),
        ]),
      ),
    );
  }

  Future<void> _look(BuildContext context) async {
    await showModalBottomSheet(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        final fs = ((_rs['font'] as num?) ?? 18).toDouble();
        final lh = ((_rs['line'] as num?) ?? 1.6).toDouble();
        void set(String k, dynamic v) {
          _rs[k] = v;
          AppStore.I.changed(notify: false);
          setS(() {});
          setState(() {});
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Text size ${fs.round()}'),
            Slider(value: fs, min: 13, max: 30, divisions: 17, onChanged: (v) => set('font', v)),
            Text('Line spacing ${lh.toStringAsFixed(1)}'),
            Slider(value: lh, min: 1.2, max: 2.2, divisions: 10, onChanged: (v) => set('line', v)),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'auto', label: Text('Auto')),
                ButtonSegment(value: 'paper', label: Text('Paper')),
                ButtonSegment(value: 'white', label: Text('White')),
                ButtonSegment(value: 'black', label: Text('Black')),
              ],
              selected: {(_rs['page'] as String?) ?? 'auto'},
              onSelectionChanged: (v) => set('page', v.first),
            ),
            const SizedBox(height: 6),
            Text('Auto follows the day / evening / night theme.', style: muted(ctx)),
          ]),
        );
      }),
    );
  }

  Future<void> _ask(BuildContext context, {String initial = ''}) async {
    final b = _book!;
    final c = TextEditingController(text: initial);
    List<Hit> hits = initial.isEmpty ? [] : askBook(b, initial);
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        final terms = queryTerms(c.text);
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          builder: (ctx, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(16, 0, 16, 30), children: [
            Text('Ask the book', style: Theme.of(ctx).textTheme.titleLarge),
            Text('Finds the passages that best answer your question. Works offline.', style: muted(ctx)),
            const SizedBox(height: 10),
            TextField(
              controller: c,
              autofocus: initial.isEmpty,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'e.g. What does he say about habits?',
                suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: () => setS(() => hits = askBook(b, c.text))),
              ),
              onSubmitted: (v) => setS(() => hits = askBook(b, v)),
            ),
            const SizedBox(height: 10),
            if (hits.isEmpty && c.text.isNotEmpty) Text('No matching passages.', style: muted(ctx)),
            for (final h in hits)
              Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    Navigator.pop(ctx);
                    _jump(h.index);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${_chapterOf(h.index)} · ${(h.index * 100 / b.paras.length).round()}%', style: muted(ctx).copyWith(fontSize: 11)),
                      const SizedBox(height: 6),
                      _marked(ctx, '${b.paras[h.index].t}${h.index + 1 < b.paras.length ? '\n${b.paras[h.index + 1].t}' : ''}', terms),
                    ]),
                  ),
                ),
              ),
          ]),
        );
      }),
    );
  }

  Widget _marked(BuildContext context, String text, List<String> terms) {
    final p = Pal.of(context);
    final t = text.length > 700 ? '${text.substring(0, 700)}…' : text;
    if (terms.isEmpty) return Text(t);
    final re = RegExp('\\b(${terms.map(RegExp.escape).join('|')})\\w*', caseSensitive: false);
    final spans = <TextSpan>[];
    var at = 0;
    for (final m in re.allMatches(t)) {
      if (m.start > at) spans.add(TextSpan(text: t.substring(at, m.start)));
      spans.add(TextSpan(text: m.group(0), style: TextStyle(backgroundColor: p.accent.withValues(alpha: 0.35), fontWeight: FontWeight.w600)));
      at = m.end;
    }
    if (at < t.length) spans.add(TextSpan(text: t.substring(at)));
    return Text.rich(TextSpan(style: TextStyle(fontSize: 14, height: 1.45, color: p.text), children: spans));
  }
}

Future<void> showDefinition(BuildContext context, String word) async {
  final w = word.replaceAll(RegExp(r"[^A-Za-z'-]"), '').toLowerCase();
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      builder: (ctx, sc) => FutureBuilder<http.Response>(
        future: http.get(Uri.parse('https://api.dictionaryapi.dev/api/v2/entries/en/$w')),
        builder: (ctx, snap) {
          final p = Pal.of(ctx);
          final children = <Widget>[Text(w, style: Theme.of(ctx).textTheme.headlineSmall)];
          if (snap.hasError) {
            children.add(Text('Dictionary needs internet.', style: muted(ctx)));
          } else if (!snap.hasData) {
            children.add(const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())));
          } else if (snap.data!.statusCode != 200) {
            children.add(Text('No definition found.', style: muted(ctx)));
          } else {
            final entries = jsonDecode(snap.data!.body) as List;
            final ph = (entries.first as Map)['phonetic'];
            if (ph != null) children.add(Text('$ph', style: muted(ctx)));
            for (final e in entries.take(2)) {
              for (final m in (e['meanings'] as List)) {
                children.add(Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 4),
                  child: Text('${m['partOfSpeech']}', style: TextStyle(fontStyle: FontStyle.italic, color: p.primary)),
                ));
                var n = 1;
                for (final d in (m['definitions'] as List).take(3)) {
                  children.add(Text('${n++}. ${d['definition']}', style: const TextStyle(fontSize: 15, height: 1.4)));
                  if (d['example'] != null) {
                    children.add(Padding(
                      padding: const EdgeInsets.only(left: 14, top: 2, bottom: 4),
                      child: Text('"${d['example']}"', style: muted(ctx).copyWith(fontStyle: FontStyle.italic)),
                    ));
                  }
                }
              }
            }
          }
          return ListView(controller: sc, padding: const EdgeInsets.fromLTRB(18, 0, 18, 30), children: children);
        },
      ),
    ),
  );
}

// ===================================================================== reading settings
class ReadingSettingsScreen extends StatelessWidget {
  const ReadingSettingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppStore.I,
      builder: (context, _) {
        final rs = Books.settings;
        void set(String k, dynamic v) {
          rs[k] = v;
          AppStore.I.changed();
          Notify.rescheduleAll();
        }

        final goal = Books.goalMin();
        final stale = ((rs['staleDays'] as num?) ?? 5).toInt();
        return Scaffold(
          appBar: AppBar(title: const Text('Reading settings')),
          body: ListView(children: [
            const SectionTitle('Daily goal'),
            Card(
              child: ListTile(
                title: Text('$goal minutes a day'),
                subtitle: Text('Paper books count about 2 minutes per page', style: muted(context)),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(icon: const Icon(Icons.remove), onPressed: () => set('goalMin', (goal - 5).clamp(5, 240))),
                  IconButton(icon: const Icon(Icons.add), onPressed: () => set('goalMin', (goal + 5).clamp(5, 240))),
                ]),
              ),
            ),
            const SectionTitle('Nudges'),
            Card(
              child: Column(children: [
                ListTile(
                  title: Text('Remind me after $stale days without opening a book'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(icon: const Icon(Icons.remove), onPressed: () => set('staleDays', (stale - 1).clamp(1, 30))),
                    IconButton(icon: const Icon(Icons.add), onPressed: () => set('staleDays', (stale + 1).clamp(1, 30))),
                  ]),
                ),
                SwitchListTile(
                  title: const Text('Weekly summary notification'),
                  subtitle: Text('Fridays at 8 pm. Open it in Books → Weekly summary to email it.', style: muted(context)),
                  value: rs['weekly'] != false,
                  onChanged: (v) => set('weekly', v),
                ),
              ]),
            ),
          ]),
        );
      },
    );
  }
}
