import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:just_audio/just_audio.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../notable_ayahs.dart';
import '../quran_data.dart';
import '../store.dart';
import '../ui.dart';
import '../widgets.dart';

const reciters = {
  'Alafasy_128kbps': 'Mishary Alafasy',
  'Abdul_Basit_Murattal_192kbps': 'Abdul Basit (Murattal)',
  'Husary_128kbps': 'Mahmoud Al-Husary',
  'Minshawy_Murattal_128kbps': 'Al-Minshawi (Murattal)',
  'Abdurrahmaan_As-Sudais_192kbps': 'Abdur-Rahman As-Sudais',
  'Saood_ash-Shuraym_128kbps': 'Saud Ash-Shuraym',
};

String audioUrl(String reciter, Ayah a) =>
    'https://everyayah.com/data/$reciter/${a.s.toString().padLeft(3, '0')}${a.v.toString().padLeft(3, '0')}.mp3';

const _muqattaat = {2, 3, 7, 10, 11, 12, 13, 14, 15, 19, 20, 26, 27, 28, 29, 30, 31, 32, 36, 38, 40, 41, 42, 43, 44, 45, 46, 50, 68};

class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});
  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: Quran.I.load(),
      builder: (context, snap) {
        if (!Quran.I.loaded) {
          return Scaffold(
            appBar: AppBar(title: const Text('Quran')),
            body: Center(
                child: snap.hasError ? Text('Could not load Quran data: ${snap.error}') : const CircularProgressIndicator()),
          );
        }
        return ListenableBuilder(listenable: AppStore.I, builder: (context, _) => _home(context));
      },
    );
  }

  Widget _home(BuildContext context) {
    final p = Pal.of(context);
    final q = Quran.I;
    final last = q.byKey(QuranProgress.last);
    final lastS = q.surahs[last.s - 1];
    final today = QuranProgress.pagesOn(DateTime.now());
    final goal = QuranProgress.goalPages;
    final total = QuranProgress.readCount();
    return Scaffold(
      body: LargeTitlePage(title: 'Quran', actions: [
          IconButton(
              icon: const Icon(Icons.search),
              onPressed: () => showSearch(context: context, delegate: _AyahSearch())),
          IconButton(
              icon: const Icon(Icons.tune),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const QuranSettingsScreen()))),
        ], children: [
        // continue card
        Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: () => openReader(context, last.s, ayah: last.v),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: LinearGradient(colors: [p.primary.withValues(alpha: 0.25), p.accent.withValues(alpha: 0.12)]),
              ),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('CONTINUE READING', style: TextStyle(fontSize: 11, letterSpacing: 1.2, color: p.muted)),
                    const SizedBox(height: 4),
                    Text(lastS.name, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: p.text)),
                    Text('Ayah ${last.v} of ${lastS.count} · Juz ${last.juz} · Page ${last.page}', style: muted(context)),
                  ]),
                ),
                Text(lastS.ar, style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 30, color: p.primary)),
              ]),
            ),
          ),
        ),
        // goal + stats
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(children: [
            _mini(context, '$today/$goal', 'pages today', goal == 0 ? 0 : (today / goal).clamp(0, 1).toDouble(), p.primary),
            _mini(context, '${QuranProgress.streak()}d', 'goal streak', null, p.accent),
            _mini(context, '${(total * 100 / 6236).toStringAsFixed(1)}%', 'Quran read', total / 6236, p.good),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(children: [
            _mini(context, fmtMins(QuranProgress.secondsOn(DateTime.now())), 'reading today', null, const Color(0xFFFF9500)),
            _mini(context, fmtMins(QuranProgress.secondsLastDays(7)), 'last 7 days', null, const Color(0xFF8E6BE8)),
            _mini(context, '${QuranProgress.ayahsOn(DateTime.now())}', 'new ayahs today', null, p.primary),
          ]),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0, label: Text('Surahs')),
              ButtonSegment(value: 1, label: Text('Juz')),
              ButtonSegment(value: 3, label: Text('Facts')),
              ButtonSegment(value: 2, label: Text('Saved')),
            ],
            selected: {_tab},
            onSelectionChanged: (v) => setState(() => _tab = v.first),
          ),
        ),
        const SizedBox(height: 6),
        if (_tab == 0) ..._surahList(context),
        if (_tab == 1) _juzMap(context),
        if (_tab == 2) ..._bookmarks(context),
        if (_tab == 3) ..._facts(context),
      ]),
    );
  }

  List<Widget> _facts(BuildContext context) {
    final q = Quran.I;
    return [
      for (final cat in notableCats.values) ...[
        SectionTitle(cat.name),
        GroupSection(children: [
          for (final n in notables.where((n) => n.cat == cat.id))
            SettingsTile(
              icon: cat.icon,
              color: cat.color,
              title: n.title,
              subtitle: '${q.surahs[n.surah - 1].name} · ${n.ref}',
              onTap: () => showNotable(context, n),
            ),
        ]),
      ],
    ];
  }

  Widget _mini(BuildContext c, String v, String label, double? prog, Color col) {
    final p = Pal.of(c);
    return Expanded(
      child: Card(
        margin: const EdgeInsets.all(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(children: [
            Text(v, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: col)),
            Text(label, style: TextStyle(fontSize: 11, color: p.muted)),
            if (prog != null) ...[
              const SizedBox(height: 6),
              ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: prog, minHeight: 4, color: col, backgroundColor: p.faint)),
            ],
          ]),
        ),
      ),
    );
  }

  List<Widget> _surahList(BuildContext context) {
    final p = Pal.of(context);
    return [
      for (final s in Quran.I.surahs)
        ListTile(
          leading: Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.surfaceHi,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.primary.withValues(alpha: 0.4)),
            ),
            child: Text('${s.n}', style: TextStyle(color: p.primary, fontWeight: FontWeight.w600)),
          ),
          title: Text(s.name),
          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${s.tr} · ${s.place == 'makkah' ? 'Makki' : 'Madani'} · ${s.count} ayahs', style: muted(context)),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: QuranProgress.readCount(s.first, s.first + s.count - 1) / s.count,
                minHeight: 3,
                color: p.primary,
                backgroundColor: p.faint,
              ),
            ),
          ]),
          trailing: Text(s.ar, style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 20, color: p.text)),
          onTap: () => openReader(context, s.n),
          onLongPress: () => showSurahInfo(context, s),
        ),
    ];
  }

  Widget _juzMap(BuildContext context) {
    final p = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(children: [
        GridView.count(
          crossAxisCount: 5,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (var j = 1; j <= 30; j++)
              Builder(builder: (ctx) {
                final r = Quran.I.juzRange(j);
                final frac = QuranProgress.readCount(r[0], r[1]) / (r[1] - r[0] + 1);
                return InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    final a = Quran.I.ayahs[r[0]];
                    openReader(context, a.s, ayah: a.v);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      color: Color.lerp(p.surfaceHi, p.primary, frac),
                      border: Border.all(color: p.faint),
                    ),
                    alignment: Alignment.center,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text('$j',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w600, color: frac > 0.55 ? p.bg : p.text)),
                      Text('${(frac * 100).round()}%', style: TextStyle(fontSize: 10, color: frac > 0.55 ? p.bg : p.muted)),
                    ]),
                  ),
                );
              }),
          ],
        ),
        const SizedBox(height: 10),
        Text('Colour fills as you read. Tap a juz to open it.', style: muted(context)),
      ]),
    );
  }

  List<Widget> _bookmarks(BuildContext context) {
    final bms = QuranProgress.bookmarks..sort((a, b) => (b['created'] as String).compareTo(a['created'] as String));
    final notes = (QuranProgress.raw['notes'] as Map).keys.cast<String>().where((k) => !bms.any((b) => b['key'] == k));
    if (bms.isEmpty && notes.isEmpty) {
      return [
        Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Tap an ayah while reading to bookmark it or add a note.', style: muted(context)))
      ];
    }
    return [
      for (final key in [...bms.map((b) => b['key'] as String), ...notes])
        Builder(builder: (ctx) {
          final a = Quran.I.byKey(key);
          final note = QuranProgress.note(key);
          return Card(
            child: ListTile(
              leading: Icon(QuranProgress.isBookmarked(key) ? Icons.bookmark : Icons.sticky_note_2_outlined,
                  color: Pal.of(ctx).primary),
              title: Text('${Quran.I.surahs[a.s - 1].name} ${a.key}'),
              subtitle: Text(note.isNotEmpty ? note : a.en, maxLines: 2, overflow: TextOverflow.ellipsis, style: muted(ctx)),
              onTap: () => openReader(context, a.s, ayah: a.v),
            ),
          );
        }),
    ];
  }
}

void openReader(BuildContext context, int surah, {int ayah = 1}) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => QuranReader(surah: surah, startAyah: ayah)));
}

// ===================================================================== reader
class QuranReader extends StatefulWidget {
  final int surah, startAyah;
  const QuranReader({super.key, required this.surah, this.startAyah = 1});
  @override
  State<QuranReader> createState() => _QuranReaderState();
}

class _QuranReaderState extends State<QuranReader> with WidgetsBindingObserver {
  final _items = ItemScrollController();
  final _pos = ItemPositionsListener.create();
  late int _surah;
  AudioPlayer? _player;
  int? _playing; // ayah index in Quran.I.ayahs
  Timer? _saveT;
  DateTime? _since; // reading-time clock
  Timer? _tick;

  void _flushTime() {
    if (_since != null) {
      QuranProgress.addSeconds(DateTime.now().difference(_since!).inSeconds.clamp(0, 3600));
      _since = DateTime.now();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _since = DateTime.now();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _flushTime();
      _since = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _surah = widget.surah;
    _pos.itemPositions.addListener(_onScroll);
    WidgetsBinding.instance.addObserver(this);
    _since = DateTime.now();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) => _flushTime());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    _flushTime();
    _pos.itemPositions.removeListener(_onScroll);
    _player?.dispose();
    _saveT?.cancel();
    AppStore.I.changed();
    super.dispose();
  }

  List<Ayah> get _ayahs => Quran.I.ofSurah(_surah);

  void _onScroll() {
    final pos = _pos.itemPositions.value;
    if (pos.isEmpty) return;
    final list = _ayahs;
    final visible = pos.where((p) => p.index > 0 && p.itemTrailingEdge > 0.05).toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    if (visible.isEmpty) return;
    final top = list[visible.first.index - 1];
    QuranProgress.setLast(top);
    // anything scrolled past the middle of the screen counts as read
    final read = <Ayah>[];
    for (final p in pos) {
      if (p.index > 0 && p.itemTrailingEdge < 0.55) read.add(list[p.index - 1]);
    }
    // reaching the bottom marks the rest as read
    final lastVisible = pos.map((p) => p.index).reduce((a, b) => a > b ? a : b);
    if (lastVisible == list.length && pos.firstWhere((p) => p.index == lastVisible).itemTrailingEdge <= 1.0) {
      for (final p in pos) {
        if (p.index > 0) read.add(list[p.index - 1]);
      }
    }
    if (read.isNotEmpty) {
      QuranProgress.markRead(read, notify: false);
      _saveT?.cancel();
      _saveT = Timer(const Duration(seconds: 2), () => AppStore.I.changed());
    }
  }

  Future<void> _play(Ayah a) async {
    final reciter = (QuranProgress.raw['reciter'] as String?) ?? 'Alafasy_128kbps';
    _player ??= AudioPlayer()
      ..playerStateStream.listen((st) {
        if (st.processingState == ProcessingState.completed) _next();
      });
    setState(() => _playing = a.idx);
    try {
      await _player!.setUrl(audioUrl(reciter, a));
      _player!.play();
      final i = a.v; // header is item 0
      _items.scrollTo(index: i, duration: const Duration(milliseconds: 400), alignment: 0.2);
    } catch (e) {
      if (mounted) toast(context, 'Audio needs internet');
      setState(() => _playing = null);
    }
  }

  void _next() {
    if (_playing == null) return;
    final a = Quran.I.ayahs[_playing!];
    if (a.s == _surah && a.v < _ayahs.length) {
      _play(_ayahs[a.v]);
    } else {
      setState(() => _playing = null);
    }
  }

  void _stop() {
    _player?.stop();
    setState(() => _playing = null);
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final s = Quran.I.surahs[_surah - 1];
    final list = _ayahs;
    final q = QuranProgress.raw;
    final showEn = q['showEn'] != false, showUr = q['showUr'] != false;
    final arSize = (q['arSize'] as num?)?.toDouble() ?? 28;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${s.n}. ${s.name}'),
          Text('${s.tr} · ${s.count} ayahs', style: muted(context)),
        ]),
        actions: [
          IconButton(icon: const Icon(Icons.info_outline), onPressed: () => showSurahInfo(context, s)),
          IconButton(
            icon: Icon(_playing != null ? Icons.stop_circle_outlined : Icons.play_circle_outline),
            onPressed: () => _playing != null ? _stop() : _play(Quran.I.byKey(QuranProgress.last).s == _surah ? Quran.I.byKey(QuranProgress.last) : list.first),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'en') QuranProgress.set('showEn', !showEn);
              if (v == 'ur') QuranProgress.set('showUr', !showUr);
              if (v == '+') QuranProgress.set('arSize', (arSize + 2).clamp(18, 48));
              if (v == '-') QuranProgress.set('arSize', (arSize - 2).clamp(18, 48));
              if (v == 'all') {
                QuranProgress.markRead(list);
                toast(context, 'Marked ${s.name} as read');
              }
              setState(() {});
            },
            itemBuilder: (_) => [
              CheckedPopupMenuItem(value: 'en', checked: showEn, child: const Text('English translation')),
              CheckedPopupMenuItem(value: 'ur', checked: showUr, child: const Text('Urdu translation')),
              const PopupMenuItem(value: '+', child: Text('Larger Arabic')),
              const PopupMenuItem(value: '-', child: Text('Smaller Arabic')),
              const PopupMenuItem(value: 'all', child: Text('Mark whole surah read')),
            ],
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ScrollablePositionedList.builder(
            itemScrollController: _items,
            itemPositionsListener: _pos,
            initialScrollIndex: widget.surah == _surah ? (widget.startAyah > 1 ? widget.startAyah : 0) : 0,
            itemCount: list.length + 2,
            itemBuilder: (ctx, i) {
              if (i == 0) return _header(ctx, s);
              if (i == list.length + 1) return _footer(ctx, s);
              final a = list[i - 1];
              final playing = _playing == a.idx;
              final bm = QuranProgress.isBookmarked(a.key);
              final note = QuranProgress.note(a.key);
              final nb = notableByKey[a.key];
              final nc = nb?.category.color;
              return InkWell(
                onTap: () => _ayahActions(ctx, a),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: nb != null ? const EdgeInsets.symmetric(horizontal: 10, vertical: 3) : EdgeInsets.zero,
                  decoration: BoxDecoration(
                    color: playing
                        ? p.primary.withValues(alpha: 0.12)
                        : nc != null
                            ? nc.withValues(alpha: p.isLight ? 0.09 : 0.13)
                            : Colors.transparent,
                    borderRadius: BorderRadius.circular(nb != null ? 22 : 0),
                    border: nc != null ? Border.all(color: nc.withValues(alpha: 0.45), width: 1) : null,
                  ),
                  padding: EdgeInsets.fromLTRB(nb != null ? 14 : 16, 14, nb != null ? 14 : 16, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                            color: p.surfaceHi, borderRadius: BorderRadius.circular(12)),
                        child: Text(a.key, style: TextStyle(fontSize: 12, color: p.primary)),
                      ),
                      if (a.sajdah) ...[
                        const SizedBox(width: 6),
                        Text('۩ Sajdah', style: TextStyle(fontSize: 12, color: p.accent)),
                      ],
                      const Spacer(),
                      if (nb != null)
                        GestureDetector(
                          onTap: () => showNotable(ctx, nb),
                          child: Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(color: nc!.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(20)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(nb.category.icon, size: 15, color: nc),
                              const SizedBox(width: 4),
                              Text('Fact', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: nc)),
                            ]),
                          ),
                        ),
                      if (QuranProgress.isRead(a.idx)) Icon(Icons.done, size: 14, color: p.muted),
                      if (bm) Icon(Icons.bookmark, size: 16, color: p.accent),
                      if (note.isNotEmpty) Icon(Icons.sticky_note_2_outlined, size: 16, color: p.accent),
                    ]),
                    if (nb != null && nb.from == a.key) ...[
                      const SizedBox(height: 8),
                      Text(nb.title,
                          style: TextStyle(fontFamily: 'InterDisplay', fontSize: 16, fontWeight: FontWeight.w700, color: nc, letterSpacing: -0.3)),
                    ],
                    const SizedBox(height: 10),
                    Text(a.ar,
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(fontFamily: 'AmiriQuran', fontSize: arSize, height: 2.0, color: p.text)),
                    if (showUr && a.ur.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(a.ur,
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(fontFamily: 'NastaliqUrdu', fontSize: 17, height: 2.1, color: p.text.withValues(alpha: 0.85))),
                    ],
                    if (showEn && a.en.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(a.en, style: TextStyle(fontSize: 15, height: 1.5, color: p.muted)),
                    ],
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: p.accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                        child: Text(note, style: TextStyle(fontSize: 14, color: p.text)),
                      ),
                    ],
                  ]),
                ),
              );
            },
          ),
        ),
        if (_playing != null)
          Material(
            color: p.surface,
            child: ListTile(
              leading: Icon(Icons.graphic_eq, color: p.primary),
              title: Text('Playing ${Quran.I.ayahs[_playing!].key}'),
              subtitle: Text(reciters[(QuranProgress.raw['reciter'] as String?) ?? 'Alafasy_128kbps'] ?? '', style: muted(context)),
              trailing: IconButton(icon: const Icon(Icons.stop), onPressed: _stop),
            ),
          ),
      ]),
    );
  }

  Widget _header(BuildContext context, Surah s) {
    final p = Pal.of(context);
    return Column(children: [
      Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        padding: const EdgeInsets.symmetric(vertical: 18),
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(colors: [p.primary.withValues(alpha: 0.18), p.accent.withValues(alpha: 0.12)]),
        ),
        child: Column(children: [
          Text(s.ar, style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 34, color: p.primary)),
          Text('${s.name} · ${s.tr}', style: TextStyle(color: p.text)),
          Text('${s.place == 'makkah' ? 'Makki' : 'Madani'} · revelation order ${s.order}', style: muted(context)),
        ]),
      ),
      if (s.bism && s.n != 1 && s.n != 9)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text('بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
              textDirection: TextDirection.rtl,
              style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 26, color: p.text)),
        ),
    ]);
  }

  Widget _footer(BuildContext context, Surah s) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(children: [
        if (s.n > 1)
          Expanded(
            child: OutlinedButton(
              onPressed: () => setState(() {
                _surah = s.n - 1;
                _items.jumpTo(index: 0);
              }),
              child: Text('‹ ${Quran.I.surahs[s.n - 2].name}'),
            ),
          ),
        const SizedBox(width: 10),
        if (s.n < 114)
          Expanded(
            child: FilledButton(
              onPressed: () => setState(() {
                _surah = s.n + 1;
                _items.jumpTo(index: 0);
              }),
              child: Text('${Quran.I.surahs[s.n].name} ›'),
            ),
          ),
      ]),
    );
  }

  Future<void> _ayahActions(BuildContext context, Ayah a) async {
    HapticFeedback.selectionClick();
    await showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text('${Quran.I.surahs[a.s - 1].name} ${a.key}'), subtitle: Text('Juz ${a.juz} · Page ${a.page}', style: muted(ctx))),
          ListTile(
            leading: const Icon(Icons.play_arrow),
            title: const Text('Play from here'),
            onTap: () {
              Navigator.pop(ctx);
              _play(a);
            },
          ),
          ListTile(
            leading: Icon(QuranProgress.isBookmarked(a.key) ? Icons.bookmark_remove : Icons.bookmark_add_outlined),
            title: Text(QuranProgress.isBookmarked(a.key) ? 'Remove bookmark' : 'Bookmark'),
            onTap: () {
              QuranProgress.toggleBookmark(a.key);
              Navigator.pop(ctx);
              setState(() {});
            },
          ),
          ListTile(
            leading: const Icon(Icons.edit_note),
            title: Text(QuranProgress.note(a.key).isEmpty ? 'Add note' : 'Edit note'),
            onTap: () async {
              Navigator.pop(ctx);
              final c = TextEditingController(text: QuranProgress.note(a.key));
              final v = await showDialog<String>(
                context: context,
                builder: (d) => AlertDialog(
                  title: Text('Note on ${a.key}'),
                  content: TextField(controller: c, maxLines: 5, autofocus: true),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
                    FilledButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('Save')),
                  ],
                ),
              );
              if (v != null) {
                QuranProgress.setNote(a.key, v);
                setState(() {});
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('Tafsir'),
            onTap: () {
              Navigator.pop(ctx);
              showTafsir(context, a);
            },
          ),
          ListTile(
            leading: const Icon(Icons.done_all),
            title: const Text('Mark read up to here'),
            onTap: () {
              QuranProgress.markRead(_ayahs.where((x) => x.v <= a.v));
              QuranProgress.setLast(a, notify: true);
              Navigator.pop(ctx);
              setState(() {});
            },
          ),
          ListTile(
            leading: const Icon(Icons.copy),
            title: const Text('Copy'),
            onTap: () {
              Clipboard.setData(ClipboardData(text: '${a.ar}\n\n${a.en}\n${a.ur}\n(Quran ${a.key})'));
              Navigator.pop(ctx);
              toast(context, 'Copied');
            },
          ),
        ]),
      ),
    );
  }
}

// ===================================================================== tafsir + info
Future<void> showTafsir(BuildContext context, Ayah a) async {
  final installed = QuranDownloads.installed.entries.where((e) => (e.value as Map)['kind'] == 'tafsir').toList();
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (ctx, sc) => FutureBuilder<List<MapEntry<String, String>>>(
        future: () async {
          final out = <MapEntry<String, String>>[];
          for (final e in installed) {
            final t = await QuranDownloads.text(e.key, a.key);
            if (t != null) out.add(MapEntry((e.value as Map)['name'] as String, htmlToText(t)));
          }
          if (out.isEmpty) {
            // Ibn Kathir (English, abridged) online as a default
            final t = await QuranDownloads.onlineTafsir(169, a.key).catchError((_) => null);
            if (t != null) out.add(MapEntry('Ibn Kathir (online)', htmlToText(t)));
          }
          return out;
        }(),
        builder: (ctx, snap) {
          final list = snap.data;
          return ListView(controller: sc, padding: const EdgeInsets.fromLTRB(18, 0, 18, 30), children: [
            Text('Tafsir · ${a.key}', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (list == null) const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator())),
            if (list != null && list.isEmpty)
              Text('No tafsir available offline. Download one in Quran → settings, or connect to the internet.',
                  style: muted(ctx)),
            for (final t in list ?? <MapEntry<String, String>>[]) ...[
              Text(t.key, style: TextStyle(fontWeight: FontWeight.w600, color: Pal.of(ctx).primary)),
              const SizedBox(height: 6),
              SelectableText(t.value, style: const TextStyle(fontSize: 15, height: 1.55)),
              const SizedBox(height: 18),
            ],
          ]);
        },
      ),
    ),
  );
}

Future<void> showSurahInfo(BuildContext context, Surah s) async {
  final q = Quran.I;
  final ay = q.ofSurah(s.n);
  final juzs = ay.map((a) => a.juz).toSet().toList()..sort();
  final sajdahs = ay.where((a) => a.sajdah).map((a) => a.key).toList();
  final info = q.info['${s.n}'] as Map<String, dynamic>?;
  final facts = <String>[
    '${s.place == 'makkah' ? 'Revealed in Makkah' : 'Revealed in Madinah'}, number ${s.order} in order of revelation.',
    '${s.count} ayahs, ${juzs.length == 1 ? 'in juz ${juzs.first}' : 'across juz ${juzs.first}–${juzs.last}'}, pages ${ay.first.page}–${ay.last.page}.',
    if (sajdahs.isNotEmpty) 'Contains a verse of prostration (sajdah): ${sajdahs.join(', ')}.',
    if (_muqattaat.contains(s.n)) 'Opens with the disjointed letters (al-muqatta\'at), whose meaning is known only to Allah.',
    if (s.n == 9) 'The only surah that does not begin with Bismillah.',
    if (s.n == 27) 'Contains Bismillah twice: at the start and within ayah 30.',
    if (s.n == 18) 'Recommended to recite on Fridays.',
    if (s.n == 36) 'Often called the heart of the Quran.',
    if (s.n == 112) 'Described in hadith as equal to one third of the Quran.',
  ];
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (ctx, sc) {
        final p = Pal.of(ctx);
        return ListView(controller: sc, padding: const EdgeInsets.fromLTRB(18, 0, 18, 30), children: [
          Row(children: [
            Expanded(child: Text('${s.n}. ${s.name}', style: Theme.of(ctx).textTheme.titleLarge)),
            Text(s.ar, style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 28, color: p.primary)),
          ]),
          Text(s.tr, style: muted(ctx)),
          const SizedBox(height: 14),
          Text('DID YOU KNOW', style: TextStyle(fontSize: 11, letterSpacing: 1.2, color: p.muted)),
          for (final f in facts)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.auto_awesome, size: 16, color: p.accent),
                const SizedBox(width: 8),
                Expanded(child: Text(f, style: const TextStyle(fontSize: 14, height: 1.4))),
              ]),
            ),
          if (info != null) ...[
            const SizedBox(height: 18),
            Text('ABOUT THIS SURAH & CONTEXT OF REVELATION', style: TextStyle(fontSize: 11, letterSpacing: 1.2, color: p.muted)),
            const SizedBox(height: 6),
            if ((info['short'] as String).isNotEmpty)
              Text(info['short'] as String, style: TextStyle(fontSize: 15, height: 1.5, fontStyle: FontStyle.italic, color: p.text)),
            const SizedBox(height: 8),
            SelectableText(htmlToText(info['html'] as String), style: const TextStyle(fontSize: 14.5, height: 1.55)),
            if ((info['source'] as String).isNotEmpty) Text('Source: ${info['source']}', style: muted(ctx)),
          ],
        ]);
      },
    ),
  );
}

// ===================================================================== search
class _AyahSearch extends SearchDelegate<void> {
  @override
  String get searchFieldLabel => 'Search translation or 2:255';

  @override
  List<Widget>? buildActions(BuildContext context) => [IconButton(icon: const Icon(Icons.clear), onPressed: () => query = '')];

  @override
  Widget? buildLeading(BuildContext context) =>
      IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => close(context, null));

  @override
  Widget buildResults(BuildContext context) => _results(context);
  @override
  Widget buildSuggestions(BuildContext context) => _results(context);

  Widget _results(BuildContext context) {
    final q = query.trim().toLowerCase();
    if (q.length < 2) return const SizedBox();
    final ref = RegExp(r'^(\d{1,3})[:\s.](\d{1,3})$').firstMatch(q);
    final res = <Ayah>[];
    if (ref != null) {
      final s = int.parse(ref.group(1)!), v = int.parse(ref.group(2)!);
      if (s >= 1 && s <= 114 && v >= 1 && v <= Quran.I.surahs[s - 1].count) res.add(Quran.I.byKey('$s:$v'));
    } else {
      final sur = Quran.I.surahs.where((s) => s.name.toLowerCase().contains(q) || s.tr.toLowerCase().contains(q));
      for (final s in sur) {
        res.add(Quran.I.ayahs[s.first]);
      }
      for (final a in Quran.I.ayahs) {
        if (a.en.toLowerCase().contains(q) || a.ur.contains(query.trim())) res.add(a);
        if (res.length > 200) break;
      }
    }
    return ListView(children: [
      Padding(padding: const EdgeInsets.all(12), child: Text('${res.length}${res.length > 200 ? '+' : ''} results', style: muted(context))),
      for (final a in res)
        ListTile(
          title: Text('${Quran.I.surahs[a.s - 1].name} ${a.key}'),
          subtitle: Text(a.en, maxLines: 3, overflow: TextOverflow.ellipsis),
          onTap: () {
            close(context, null);
            openReader(context, a.s, ayah: a.v);
          },
        ),
    ]);
  }
}

// ===================================================================== settings / downloads
class QuranSettingsScreen extends StatefulWidget {
  const QuranSettingsScreen({super.key});
  @override
  State<QuranSettingsScreen> createState() => _QuranSettingsScreenState();
}

class _QuranSettingsScreenState extends State<QuranSettingsScreen> {
  String? _busy;
  double _prog = 0;

  Future<void> _download(String kind, Map<String, dynamic> r) async {
    setState(() {
      _busy = '${kind}_${r['id']}';
      _prog = 0;
    });
    try {
      await QuranDownloads.download(kind, r['id'] as int, '${r['name']}${r['author_name'] != null ? ' (${r['author_name']})' : ''}',
          (v) => setState(() => _prog = v));
      if (mounted) toast(context, 'Downloaded');
    } catch (e) {
      if (mounted) toast(context, 'Download failed: $e');
    }
    if (mounted) setState(() => _busy = null);
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranProgress.raw;
    final reciter = (q['reciter'] as String?) ?? 'Alafasy_128kbps';
    final pal = Pal.of(context);
    return Scaffold(
      body: LargeTitlePage(title: 'Quran settings', tabRoot: false, children: [
        if (_busy != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: LinearProgressIndicator(value: _prog)),
        GroupSection(
          header: 'Daily goal',
          footer: 'About ${(604 / (QuranProgress.goalPages == 0 ? 1 : QuranProgress.goalPages)).ceil()} days for a khatam.',
          children: [
            SettingsTile(
              icon: CupertinoIcons.flag_fill,
              color: const Color(0xFF34C759),
              title: '${QuranProgress.goalPages} pages a day',
              chevron: false,
              trailing: Stepper2(
                label: '',
                onMinus: () => setState(() => QuranProgress.set('goalPages', (QuranProgress.goalPages - 1).clamp(1, 40))),
                onPlus: () => setState(() => QuranProgress.set('goalPages', (QuranProgress.goalPages + 1).clamp(1, 40))),
              ),
            ),
            SettingsTile(
              icon: CupertinoIcons.alarm_fill,
              color: const Color(0xFFFF9500),
              title: 'Reminder',
              subtitle: 'Only if the goal is not done',
              value: (q['reminder'] as String?) ?? '21:00',
              onTap: () async {
                final p = ((q['reminder'] as String?) ?? '21:00').split(':');
                final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])));
                if (t != null) {
                  QuranProgress.set('reminder', '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                  setState(() {});
                }
              },
            ),
          ],
        ),
        GroupSection(header: 'Reciter', children: [
          for (final r in reciters.entries)
            SettingsTile(
              title: r.value,
              chevron: false,
              trailing: r.key == reciter ? Icon(CupertinoIcons.checkmark_alt, color: pal.primary) : null,
              onTap: () => setState(() => QuranProgress.set('reciter', r.key)),
            ),
        ]),
        GroupSection(
          header: 'Downloaded from quran.com',
          footer:
              'Built-in: Arabic (Uthmani), English (${Quran.I.loaded ? Quran.I.enName : ''}), Urdu (${Quran.I.loaded ? Quran.I.urName : ''}). Tafsir opens online until you download one.',
          children: [
            for (final e in QuranDownloads.installed.entries)
              SettingsTile(
                icon: (e.value as Map)['kind'] == 'tafsir' ? CupertinoIcons.book_fill : CupertinoIcons.globe,
                color: (e.value as Map)['kind'] == 'tafsir' ? const Color(0xFF5856D6) : const Color(0xFF007AFF),
                title: (e.value as Map)['name'] as String,
                chevron: false,
                trailing: IconButton(
                  icon: Icon(CupertinoIcons.trash, color: pal.bad, size: 20),
                  onPressed: () async {
                    await QuranDownloads.remove(e.key);
                    setState(() {});
                  },
                ),
              ),
            SettingsTile(
              icon: CupertinoIcons.arrow_down_circle_fill,
              color: const Color(0xFF30B0C7),
              title: 'Download a tafsir',
              subtitle: 'Ibn Kathir, Maarif ul Quran, Tafheem and more',
              onTap: _busy != null ? null : () => _pick('tafsir'),
            ),
            SettingsTile(
              icon: CupertinoIcons.globe,
              color: const Color(0xFF007AFF),
              title: 'Download a translation',
              onTap: _busy != null ? null : () => _pick('translation'),
            ),
          ],
        ),
      ]),
    );
  }

  Future<void> _pick(String kind) async {
    final res = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        builder: (ctx, sc) => FutureBuilder<List<Map<String, dynamic>>>(
          future: kind == 'tafsir' ? QuranDownloads.listTafsirs() : QuranDownloads.listTranslations(),
          builder: (ctx, snap) {
            if (snap.hasError) return Center(child: Text('Needs internet: ${snap.error}'));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final l = snap.data!;
            return ListView(controller: sc, children: [
              for (final r in l)
                ListTile(
                  title: Text('${r['name']}'),
                  subtitle: Text('${r['language_name'] ?? ''} · ${r['author_name'] ?? ''}', style: muted(ctx)),
                  onTap: () => Navigator.pop(ctx, r),
                ),
            ]);
          },
        ),
      ),
    );
    if (res != null) _download(kind, res);
  }
}

String quranSummaryLine(DateTime d) {
  final pg = QuranProgress.pagesOn(d), ay = QuranProgress.ayahsOn(d);
  return pg == 0 ? '' : 'Quran $pg pages ($ay ayahs)';
}

String fmtDate(DateTime d) => DateFormat('d MMM').format(d);


String fmtMins(int secs) {
  final m = (secs / 60).round();
  if (m < 60) return '${m}m';
  return '${m ~/ 60}h ${m % 60}m';
}

/// Fact sheet for an important ayah: what it is known for and when / why it was revealed.
Future<void> showNotable(BuildContext context, Notable n) {
  final p = Pal.of(context);
  final c = n.category.color;
  final q = Quran.I;
  final sname = q.loaded ? q.surahs[n.surah - 1].name : 'Surah ${n.surah}';
  Widget block(IconData icon, String title, String body) => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: p.surfaceHi, borderRadius: BorderRadius.circular(22)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 18, color: c),
            const SizedBox(width: 8),
            Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: p.text, fontSize: 15)),
          ]),
          const SizedBox(height: 8),
          Text(body, style: TextStyle(fontSize: 15, height: 1.5, color: p.text)),
        ]),
      );
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.62,
      maxChildSize: 0.92,
      builder: (ctx, sc) => ListView(controller: sc, padding: const EdgeInsets.only(bottom: 24), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: c.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(n.category.icon, size: 15, color: c),
                const SizedBox(width: 5),
                Text(n.category.name, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c)),
              ]),
            ),
            const Spacer(),
            Text('$sname · ${n.ref}', style: muted(ctx)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
          child: Text(n.title, style: Theme.of(ctx).textTheme.headlineSmall),
        ),
        if (q.loaded)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
            child: Text(q.byKey(n.from).ar,
                textAlign: TextAlign.right,
                textDirection: TextDirection.rtl,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 22, height: 2, color: p.text)),
          ),
        block(Icons.lightbulb_outline, 'Why it matters', n.fact),
        block(Icons.schedule, 'When and why it was revealed', n.revealed),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: FilledButton.icon(
            icon: const Icon(Icons.menu_book),
            label: const Text('Open in the Quran'),
            onPressed: () {
              Navigator.pop(ctx);
              openReader(context, n.surah, ayah: n.ayah);
            },
          ),
        ),
      ]),
    ),
  );
}
