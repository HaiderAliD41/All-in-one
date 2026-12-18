import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../prayer.dart';
import '../store.dart';
import '../ui.dart';
import '../widgets.dart';
import 'salah.dart' show statusColor;

/// Per-prayer numbers over a period.
class PrayerStat {
  int slots = 0; // prayers whose time has passed in the period
  int prayed = 0, qaza = 0, missed = 0, unmarked = 0;
  int jamaat = 0;
  int early = 0; // prayed within 30 min of adhan
  final delays = <int>[]; // minutes after adhan
  int sunnahDone = 0, sunnahPossible = 0;
  double pct(int n, int of) => of == 0 ? 0 : n / of;
  double get onTime => pct(prayed, slots);
  int? get avgDelay => delays.isEmpty ? null : (delays.reduce((a, b) => a + b) / delays.length).round();
  int? get medianDelay {
    if (delays.isEmpty) return null;
    final l = [...delays]..sort();
    return l[l.length ~/ 2];
  }
}

Map<String, PrayerStat> computeStats(int days) {
  final s = AppStore.I;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final out = {for (final k in prayerKeys) k: PrayerStat()};
  for (var i = 0; i < days; i++) {
    final d = today.subtract(Duration(days: i));
    final times = s.timesFor(d);
    for (final k in prayerKeys) {
      final adhan = times[k] as DateTime;
      if (adhan.isAfter(now)) continue;
      final st = out[k]!;
      st.slots++;
      final r = s.peek(d, k);
      switch (r['s']) {
        case 'prayed':
          st.prayed++;
          if (r['j'] == true) st.jamaat++;
          final t = r['t'] as String?;
          if (t != null) {
            final hm = t.split(':');
            var at = DateTime(d.year, d.month, d.day, int.parse(hm[0]), int.parse(hm[1]));
            if (at.isBefore(adhan.subtract(const Duration(hours: 2)))) at = at.add(const Duration(days: 1)); // Isha after midnight
            final m = at.difference(adhan).inMinutes;
            if (m >= -15 && m < 12 * 60) {
              st.delays.add(math.max(0, m));
              if (m <= 30) st.early++;
            }
          }
        case 'qaza':
          st.qaza++;
        case 'missed':
          st.missed++;
        default:
          st.unmarked++;
      }
      // sunnah muakkadah + witr
      for (final x in extrasFor(k, d)) {
        if (x.kind == 'muakkadah' || x.kind == 'wajib') {
          st.sunnahPossible++;
          if (s.extraDone(d, k, x.id)) st.sunnahDone++;
        }
      }
    }
  }
  return out;
}

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});
  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  int _days = 30;

  String _fmtMin(int? m) {
    if (m == null) return '–';
    if (m < 60) return '$m min';
    return '${m ~/ 60}h ${m % 60}m';
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final stats = computeStats(_days);
    final all = PrayerStat();
    for (final st in stats.values) {
      all.slots += st.slots;
      all.prayed += st.prayed;
      all.qaza += st.qaza;
      all.missed += st.missed;
      all.unmarked += st.unmarked;
      all.jamaat += st.jamaat;
      all.early += st.early;
      all.delays.addAll(st.delays);
      all.sunnahDone += st.sunnahDone;
      all.sunnahPossible += st.sunnahPossible;
    }
    final ranked = prayerKeys.where((k) => stats[k]!.slots > 0).toList()
      ..sort((a, b) => stats[b]!.onTime.compareTo(stats[a]!.onTime));
    final withDelay = prayerKeys.where((k) => stats[k]!.avgDelay != null).toList()
      ..sort((a, b) => stats[b]!.avgDelay!.compareTo(stats[a]!.avgDelay!));

    return Scaffold(
      body: LargeTitlePage(title: 'Insights', tabRoot: false, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<int>(
              groupValue: _days,
              backgroundColor: p.surfaceHi,
              thumbColor: p.isLight ? Colors.white : p.faint,
              children: {
                for (final d in const [7, 30, 90])
                  d: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Text('$d days', style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                  ),
              },
              onValueChanged: (v) => setState(() => _days = v ?? 30),
            ),
          ),
        ),
        // ---- headline numbers ----
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            _big(context, '${(all.onTime * 100).round()}%', 'prayed on time', p.good),
            _big(context, _fmtMin(all.avgDelay), 'avg after adhan', p.primary),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            _big(context, '${(all.pct(all.early, all.prayed) * 100).round()}%', 'within 30 min', const Color(0xFF5AC8FA)),
            _big(context, '${(all.pct(all.jamaat, all.prayed) * 100).round()}%', 'with jamaat', p.accent),
            _big(context, '${(all.pct(all.sunnahDone, all.sunnahPossible) * 100).round()}%', 'sunnah & witr', const Color(0xFFAF52DE)),
          ]),
        ),
        // ---- takeaways ----
        if (ranked.length >= 2)
          GroupSection(header: 'Takeaways', children: [
            SettingsTile(
              icon: CupertinoIcons.star_fill,
              color: const Color(0xFF34C759),
              title: 'Strongest: ${prayerNames[ranked.first]}',
              subtitle: '${(stats[ranked.first]!.onTime * 100).round()}% on time',
              chevron: false,
            ),
            SettingsTile(
              icon: CupertinoIcons.exclamationmark_triangle_fill,
              color: const Color(0xFFFF9500),
              title: 'Needs work: ${prayerNames[ranked.last]}',
              subtitle: '${(stats[ranked.last]!.onTime * 100).round()}% on time · '
                  '${stats[ranked.last]!.missed} missed · ${stats[ranked.last]!.qaza} qaza',
              chevron: false,
            ),
            if (withDelay.isNotEmpty)
              SettingsTile(
                icon: CupertinoIcons.timer,
                color: const Color(0xFF5856D6),
                title: 'Most delayed: ${prayerNames[withDelay.first]}',
                subtitle: 'Usually ${_fmtMin(stats[withDelay.first]!.medianDelay)} after adhan',
                chevron: false,
              ),
            if (all.unmarked > 0)
              SettingsTile(
                icon: CupertinoIcons.question_circle_fill,
                color: const Color(0xFF8E8E93),
                title: '${all.unmarked} prayers not marked',
                subtitle: 'Mark them in Salah so the numbers are accurate',
                chevron: false,
              ),
          ]),
        // ---- per prayer ----
        const SectionTitle('By prayer'),
        for (final k in prayerKeys) _prayerRow(context, k, stats[k]!),
        // ---- grid ----
        SectionTitle('Last ${math.min(_days, 30)} days'),
        _grid(context, math.min(_days, 30)),
      ]),
    );
  }

  Widget _big(BuildContext c, String v, String l, Color col) {
    final p = Pal.of(c);
    return Expanded(
      child: Card(
        margin: const EdgeInsets.all(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(children: [
            Text(v, style: TextStyle(fontFamily: 'InterDisplay', fontSize: 26, fontWeight: FontWeight.w700, color: col, letterSpacing: -0.6)),
            const SizedBox(height: 2),
            Text(l, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: p.muted)),
          ]),
        ),
      ),
    );
  }

  Widget _prayerRow(BuildContext context, String k, PrayerStat st) {
    final p = Pal.of(context);
    Widget seg(int n, Color c) => n == 0 ? const SizedBox.shrink() : Expanded(flex: n, child: Container(height: 10, color: c));
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(prayerNames[k]!, style: TextStyle(fontFamily: 'InterDisplay', fontSize: 17, fontWeight: FontWeight.w700, color: p.text)),
            const Spacer(),
            Text('${(st.onTime * 100).round()}%',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: st.onTime >= 0.8 ? p.good : st.onTime >= 0.5 ? p.warn : p.bad)),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: st.slots == 0
                ? Container(height: 10, color: p.faint)
                : Row(children: [
                    seg(st.prayed, p.good),
                    seg(st.qaza, p.warn),
                    seg(st.missed, p.bad),
                    seg(st.unmarked, p.faint),
                  ]),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 14, runSpacing: 4, children: [
            Text('avg ${_fmtMin(st.avgDelay)} after adhan', style: muted(context)),
            Text('jamaat ${(st.pct(st.jamaat, st.prayed) * 100).round()}%', style: muted(context)),
            if (st.sunnahPossible > 0) Text('sunnah ${(st.pct(st.sunnahDone, st.sunnahPossible) * 100).round()}%', style: muted(context)),
            if (st.missed + st.qaza > 0) Text('${st.missed} missed · ${st.qaza} qaza', style: muted(context)),
          ]),
        ]),
      ),
    );
  }

  Widget _grid(BuildContext context, int days) {
    final p = Pal.of(context);
    final s = AppStore.I;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          for (final k in prayerKeys)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                SizedBox(width: 58, child: Text(prayerNames[k]!, style: TextStyle(fontSize: 11.5, color: p.muted))),
                for (var i = days - 1; i >= 0; i--)
                  Expanded(
                    child: Builder(builder: (_) {
                      final d = today.subtract(Duration(days: i));
                      final future = (s.timesFor(d)[k] as DateTime).isAfter(now);
                      final st = s.peek(d, k)['s'] as String?;
                      return Container(
                        height: 14,
                        margin: const EdgeInsets.all(1),
                        decoration: BoxDecoration(
                          color: future ? Colors.transparent : (st == null ? p.faint : statusColor(context, st)),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      );
                    }),
                  ),
              ]),
            ),
          const SizedBox(height: 6),
          Row(children: [
            const SizedBox(width: 58),
            Text(DateFormat('d MMM').format(today.subtract(Duration(days: days - 1))), style: muted(context).copyWith(fontSize: 11)),
            const Spacer(),
            Text('today', style: muted(context).copyWith(fontSize: 11)),
          ]),
        ]),
      ),
    );
  }
}
