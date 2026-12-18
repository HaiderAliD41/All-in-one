import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../adhkar.dart';
import '../quran_data.dart';
import '../store.dart';
import '../widget_sync.dart';
import '../widgets.dart';

/// Morning / Evening adhkar and a tasbih counter. [initial]: 0 morning, 1 evening, 2 tasbih.
class AdhkarScreen extends StatefulWidget {
  final int? initial;
  const AdhkarScreen({super.key, this.initial});
  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

/// Morning until Asr, evening after.
int defaultAdhkarTab() {
  final now = DateTime.now();
  return now.isBefore(AppStore.I.timesFor(now)['asr']) ? 0 : 1;
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  late int _tab = widget.initial ?? defaultAdhkarTab();

  @override
  void initState() {
    super.initState();
    Quran.I.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Text('Adhkar', style: Theme.of(context).textTheme.headlineMedium),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(50),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: CupertinoSlidingSegmentedControl<int>(
                groupValue: _tab,
                backgroundColor: p.surfaceHi,
                thumbColor: p.isLight ? Colors.white : p.faint,
                children: {
                  for (final e in const {0: 'Morning', 1: 'Evening', 2: 'Tasbih'}.entries)
                    e.key: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(e.value, style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 14)),
                    ),
                },
                onValueChanged: (v) => setState(() => _tab = v ?? 0),
              ),
            ),
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: AppStore.I,
        builder: (context, _) => _tab == 2 ? const _Tasbih() : _AdhkarList(set: _tab == 0 ? 'm' : 'e'),
      ),
    );
  }
}

class _AdhkarList extends StatelessWidget {
  final String set;
  const _AdhkarList({required this.set});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final now = DateTime.now();
    final list = set == 'm' ? morningAdhkar : eveningAdhkar;
    var doneItems = 0;
    for (var i = 0; i < list.length; i++) {
      if (Adhkar.progress(now, set, i) >= list[i].count) doneItems++;
    }
    final allDone = Adhkar.done(now, set);
    return ListView(padding: const EdgeInsets.only(bottom: 40), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
        child: Row(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: doneItems / list.length, minHeight: 8, color: p.good, backgroundColor: p.faint),
            ),
          ),
          const SizedBox(width: 12),
          Text(allDone ? 'Done ✓' : '$doneItems/${list.length}',
              style: TextStyle(fontWeight: FontWeight.w700, color: allDone ? p.good : p.text)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
        child: Text('Tap a card to count. Long-press to complete it. Streak: ${Adhkar.streak()} days of both.',
            style: muted(context)),
      ),
      for (var i = 0; i < list.length; i++) _DhikrCard(set: set, i: i, d: list[i], total: list.length),
      Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Expanded(
            child: OutlinedButton(onPressed: () => Adhkar.reset(now, set), child: const Text('Start again')),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: allDone ? null : () => Adhkar.setDone(now, set, true),
              child: Text(allDone ? 'Completed' : 'Mark all done'),
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _DhikrCard extends StatelessWidget {
  final String set;
  final int i, total;
  final Dhikr d;
  const _DhikrCard({required this.set, required this.i, required this.d, required this.total});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final now = DateTime.now();
    final c = Adhkar.progress(now, set, i);
    final complete = c >= d.count;
    final q = Quran.I;
    final ar = d.keys.isNotEmpty
        ? (q.loaded ? d.keys.map((k) => q.byKey(k).ar).join(' ۝ ') : 'Loading…')
        : d.ar;
    return Card(
      color: complete ? p.good.withValues(alpha: p.isLight ? 0.10 : 0.16) : null,
      child: InkWell(
        onTap: complete
            ? null
            : () {
                HapticFeedback.lightImpact();
                Adhkar.tap(now, set, i, d.count, total);
                if (c + 1 >= d.count) HapticFeedback.mediumImpact();
              },
        onLongPress: () {
          HapticFeedback.heavyImpact();
          Adhkar.complete(now, set, i, d.count);
        },
        child: AnimatedSize(
          duration: const Duration(milliseconds: 250),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Text(d.title,
                      style: TextStyle(fontFamily: 'InterDisplay', fontWeight: FontWeight.w700, fontSize: 16, color: p.text)),
                ),
                if (complete) Icon(CupertinoIcons.checkmark_circle_fill, color: p.good, size: 22),
              ]),
              if (!complete) ...[
                const SizedBox(height: 10),
                Text(ar,
                    textAlign: TextAlign.right,
                    textDirection: ui.TextDirection.rtl,
                    style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 22, height: 2.0, color: p.text)),
                const SizedBox(height: 6),
                Text(d.en, style: TextStyle(fontSize: 14, height: 1.4, color: p.muted)),
              ],
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: Text(d.ref, style: muted(context).copyWith(fontSize: 12))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: complete ? p.good.withValues(alpha: 0.2) : p.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text('${c > d.count ? d.count : c} / ${d.count}',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: complete ? p.good : p.primary,
                          fontFeatures: const [ui.FontFeature.tabularFigures()])),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- tasbih
class _Tasbih extends StatefulWidget {
  const _Tasbih();
  @override
  State<_Tasbih> createState() => _TasbihState();
}

class _TasbihState extends State<_Tasbih> {
  int _count = 0;
  bool _sequence = false; // after-prayer: 33 SubhanAllah, 33 Alhamdulillah, 34 Allahu Akbar
  int _seqStep = 0;

  static const _seqTargets = [33, 33, 34];

  int get _target => _sequence ? _seqTargets[_seqStep] : Adhkar.target;
  int get _phrase => _sequence ? _seqStep : Adhkar.phrase;

  void _tap() {
    HapticFeedback.lightImpact();
    Adhkar.addTasbih(1, notify: false);
    setState(() => _count++);
    if (_target > 0 && _count % _target == 0) {
      HapticFeedback.heavyImpact();
      if (_sequence) {
        if (_seqStep < 2) {
          setState(() {
            _seqStep++;
            _count = 0;
          });
        } else {
          toast(context, 'After-prayer tasbih complete');
          setState(() {
            _seqStep = 0;
            _count = 0;
            _sequence = false;
          });
        }
      }
    }
  }

  @override
  void dispose() {
    AppStore.I.changed();
    scheduleWidgetSync();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final ph = tasbihPhrases[_phrase];
    final tgt = _target;
    final prog = tgt == 0 ? 0.0 : (_count % tgt) / tgt;
    final rounds = tgt == 0 ? 0 : _count ~/ tgt;
    return ListView(padding: const EdgeInsets.only(bottom: 40), children: [
      SizedBox(
        height: 46,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          children: [
            for (var i = 0; i < tasbihPhrases.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(tasbihPhrases[i].$1),
                  selected: !_sequence && Adhkar.phrase == i,
                  onSelected: (_) {
                    Adhkar.setTasbih('phrase', i);
                    scheduleWidgetSync();
                    setState(() {
                      _sequence = false;
                      _count = 0;
                    });
                  },
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Center(
        child: GestureDetector(
          onTap: _tap,
          child: SizedBox(
            width: 270,
            height: 270,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox(
                width: 270,
                height: 270,
                child: CircularProgressIndicator(
                    value: prog, strokeWidth: 10, strokeCap: StrokeCap.round, color: p.primary, backgroundColor: p.faint),
              ),
              Container(
                width: 230,
                height: 230,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [p.primary.withValues(alpha: 0.22), p.primary.withValues(alpha: 0.06)]),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(ph.$2,
                      textDirection: ui.TextDirection.rtl,
                      style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 24, color: p.text)),
                  Text('$_count',
                      style: TextStyle(
                          fontFamily: 'InterDisplay',
                          fontSize: 64,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -2,
                          color: p.text,
                          fontFeatures: const [ui.FontFeature.tabularFigures()])),
                  Text(tgt == 0 ? 'tap to count' : 'of $tgt${rounds > 0 ? ' · round ${rounds + 1}' : ''}', style: muted(context)),
                ]),
              ),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          Expanded(
            child: CupertinoSlidingSegmentedControl<int>(
              groupValue: _sequence ? -1 : Adhkar.target,
              backgroundColor: p.surfaceHi,
              thumbColor: p.isLight ? Colors.white : p.faint,
              children: {
                for (final t in const [33, 99, 100, 0])
                  t: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(t == 0 ? '∞' : '$t', style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                  ),
              },
              onValueChanged: (v) {
                if (v == null || v < 0) return;
                Adhkar.setTasbih('target', v);
                setState(() {
                  _sequence = false;
                  _count = 0;
                });
              },
            ),
          ),
          const SizedBox(width: 10),
          IconButton.filledTonal(
            icon: const Icon(CupertinoIcons.arrow_counterclockwise),
            onPressed: () => setState(() {
              _count = 0;
              _seqStep = 0;
            }),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: OutlinedButton.icon(
          icon: Icon(_sequence ? CupertinoIcons.checkmark_alt : CupertinoIcons.sparkles),
          label: Text(_sequence ? 'After-prayer tasbih: step ${_seqStep + 1} of 3' : 'After-prayer tasbih (33 · 33 · 34)'),
          onPressed: () => setState(() {
            _sequence = !_sequence;
            _seqStep = 0;
            _count = 0;
          }),
        ),
      ),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(children: [
          _stat(context, '${Adhkar.todayCount()}', 'today'),
          _stat(context, '${Adhkar.total}', 'all time'),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: Text('Add the Tasbih widget to your home screen to count without opening the app.', style: muted(context)),
      ),
    ]);
  }

  Widget _stat(BuildContext c, String v, String l) {
    final p = Pal.of(c);
    return Expanded(
      child: Card(
        margin: const EdgeInsets.all(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(children: [
            Text(v, style: TextStyle(fontFamily: 'InterDisplay', fontSize: 22, fontWeight: FontWeight.w700, color: p.text)),
            Text(l, style: muted(c)),
          ]),
        ),
      ),
    );
  }
}
