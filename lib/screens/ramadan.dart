import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../notify.dart';
import '../quran_data.dart';
import '../ramadan.dart';
import '../store.dart';
import '../ui.dart';
import '../widgets.dart';

String _dur(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

Color fastColor(Pal p, String? v) => switch (v) {
      'f' => p.good,
      'm' => p.bad,
      'e' => p.warn,
      _ => p.faint,
    };

String fastLabel(String? v) => switch (v) { 'f' => 'Fasted', 'm' => 'Missed', 'e' => 'Excused', _ => 'Not marked' };

/// Sehri / iftar card for the Today screen. Shows during Ramadan, and a slim
/// countdown card in the 60 days before it.
class RamadanTodayCard extends StatefulWidget {
  const RamadanTodayCard({super.key});
  @override
  State<RamadanTodayCard> createState() => _RamadanTodayCardState();
}

class _RamadanTodayCardState extends State<RamadanTodayCard> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final now = DateTime.now();
    final info = Ramadan.info(now);
    void open() => Navigator.push(context, MaterialPageRoute(builder: (_) => const RamadanScreen()));
    if (!info.active) {
      final n = info.daysUntil(now);
      if (n > 60 || n < 0) return const SizedBox.shrink();
      return Card(
        child: InkWell(
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              const IconBadge(CupertinoIcons.moon_stars_fill, Color(0xFF8E6BE8), size: 40),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Ramadan in $n days', style: Theme.of(context).textTheme.titleMedium),
                  Text('Expected ${DateFormat('EEE d MMM').format(info.start)} · plan your khatam', style: muted(context)),
                ]),
              ),
              Icon(CupertinoIcons.chevron_forward, size: 17, color: p.muted),
            ]),
          ),
        ),
      );
    }
    final s = AppStore.I;
    final t = s.timesFor(now);
    final tomorrow = s.timesFor(now.add(const Duration(days: 1)));
    final DateTime target;
    final String label;
    if (now.isBefore(t['fajr'])) {
      target = t['fajr'];
      label = 'Sehri ends in';
    } else if (now.isBefore(t['maghrib'])) {
      target = t['maghrib'];
      label = 'Iftar in';
    } else {
      target = tomorrow['fajr'];
      label = 'Sehri ends in';
    }
    final fast = Ramadan.fast(now);
    const eve = [Color(0xFF2E1A5E), Color(0xFF8A3F8F), Color(0xFFFF9466)];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      child: GestureDetector(
        onTap: open,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: eve),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(CupertinoIcons.moon_stars_fill, color: Colors.white, size: 18),
              const SizedBox(width: 6),
              Text('RAMADAN · DAY ${info.day}${Ramadan.preview && !Ramadan.isRamadanDay(now) ? ' (preview)' : ''}',
                  style: const TextStyle(color: Colors.white70, fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text('${info.daysLeft} days left', style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ]),
            const SizedBox(height: 10),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 14)),
            Text(_dur(target.difference(now)),
                style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'InterDisplay',
                    fontSize: 40,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1,
                    fontFeatures: [ui.FontFeature.tabularFigures()])),
            const SizedBox(height: 6),
            Row(children: [
              _pill('Sehri ends', DateFormat.jm().format(now.isAfter(t['maghrib']) ? tomorrow['fajr'] : t['fajr'])),
              const SizedBox(width: 8),
              _pill('Iftar', DateFormat.jm().format(t['maghrib'])),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              for (final v in const ['f', 'm', 'e'])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Ramadan.setFast(now, fast == v ? null : v);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: fast == v ? Colors.white : Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(v == 'f' ? 'Fasting' : v == 'm' ? 'Not fasting' : 'Excused',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: fast == v ? const Color(0xFF2E1A5E) : Colors.white)),
                    ),
                  ),
                ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  Ramadan.setTaraweeh(now, Ramadan.taraweeh(now) > 0 ? 0 : 20);
                },
                child: Row(children: [
                  Icon(Ramadan.taraweeh(now) > 0 ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
                      color: Colors.white, size: 20),
                  const SizedBox(width: 4),
                  const Text('Taraweeh', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                ]),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _pill(String a, String b) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)),
        child: Text('$a  $b', style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w500)),
      );
}

class RamadanScreen extends StatelessWidget {
  const RamadanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppStore.I,
      builder: (context, _) {
        final p = Pal.of(context);
        final s = AppStore.I;
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final info = Ramadan.info(now);
        final t = s.timesFor(info.active ? now : info.start);
        final fasted = Ramadan.countFasts(info, 'f');
        // Khatam plan: pages left from where you are, spread over the days left.
        final lastPage = Quran.I.loaded ? Quran.I.byKey(QuranProgress.last).page : 1;
        final daysForPlan = info.active ? info.daysLeft : info.length;
        final pagesLeft = info.active ? (604 - lastPage + 1) : 604;
        final perDay = (pagesLeft / daysForPlan).ceil();
        return Scaffold(
          body: LargeTitlePage(
            title: 'Ramadan',
            tabRoot: false,
            subtitle: info.active
                ? 'Day ${info.day} of ${info.length} · $fasted fasts kept'
                : 'Expected ${DateFormat('EEEE d MMMM').format(info.start)} · in ${info.daysUntil(now)} days',
            children: [
              GroupSection(
                header: info.active ? 'Today' : 'First day',
                footer: 'Sehri ends at Fajr. Dates follow your Hijri adjustment in Settings.',
                children: [
                  SettingsTile(
                      icon: CupertinoIcons.moon_fill,
                      color: const Color(0xFF5856D6),
                      title: 'Sehri ends',
                      value: DateFormat.jm().format(t['fajr']),
                      chevron: false),
                  SettingsTile(
                      icon: CupertinoIcons.sunset_fill,
                      color: const Color(0xFFFF9500),
                      title: 'Iftar',
                      value: DateFormat.jm().format(t['maghrib']),
                      chevron: false),
                ],
              ),
              const SectionTitle('Fasts'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(22)),
                  child: Column(children: [
                    GridView.count(
                      crossAxisCount: 6,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      children: [
                        for (var k = 0; k < info.length; k++)
                          Builder(builder: (ctx) {
                            final d = info.start.add(Duration(days: k));
                            final v = Ramadan.fast(d);
                            final can = !d.isAfter(today);
                            final isToday = d == today;
                            return GestureDetector(
                              onTap: can
                                  ? () {
                                      HapticFeedback.selectionClick();
                                      Ramadan.setFast(d, Ramadan.cycle(v));
                                    }
                                  : null,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: v == null ? p.surfaceHi : fastColor(p, v).withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: isToday ? p.primary : Colors.transparent, width: 1.6),
                                ),
                                alignment: Alignment.center,
                                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  Text('${k + 1}',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: can ? (v == null ? p.text : fastColor(p, v)) : p.muted.withValues(alpha: 0.6))),
                                  Text(DateFormat('d/M').format(d), style: TextStyle(fontSize: 9, color: p.muted)),
                                ]),
                              ),
                            );
                          }),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (final v in const ['f', 'm', 'e']) ...[
                        Container(width: 10, height: 10, decoration: BoxDecoration(color: fastColor(p, v), shape: BoxShape.circle)),
                        const SizedBox(width: 4),
                        Text('${fastLabel(v)} ${Ramadan.countFasts(info, v)}', style: muted(context)),
                        const SizedBox(width: 12),
                      ],
                    ]),
                    const SizedBox(height: 4),
                    Text('Tap a day to cycle fasted → missed → excused', style: muted(context).copyWith(fontSize: 11.5)),
                  ]),
                ),
              ),
              GroupSection(header: 'Taraweeh', footer: '${Ramadan.taraweehNights(info)} nights prayed this Ramadan.', children: [
                SettingsTile(
                  icon: CupertinoIcons.person_3_fill,
                  color: const Color(0xFF34C759),
                  title: 'Tonight',
                  chevron: false,
                  trailing: CupertinoSlidingSegmentedControl<int>(
                    groupValue: Ramadan.taraweeh(now),
                    backgroundColor: p.surfaceHi,
                    thumbColor: p.isLight ? Colors.white : p.faint,
                    children: {
                      for (final r in const [0, 8, 20])
                        r: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          child: Text(r == 0 ? 'None' : '$r', style: TextStyle(color: p.text, fontSize: 13, fontWeight: FontWeight.w600)),
                        ),
                    },
                    onValueChanged: (v) => Ramadan.setTaraweeh(now, v ?? 0),
                  ),
                ),
              ]),
              GroupSection(
                header: 'Khatam plan',
                footer: info.active
                    ? 'From page $lastPage, $pagesLeft pages over the ${info.daysLeft} days left.'
                    : 'All 604 pages over ${info.length} days.',
                children: [
                  SettingsTile(
                    icon: CupertinoIcons.book_fill,
                    color: const Color(0xFF0A8C6C),
                    title: '$perDay pages a day',
                    subtitle: 'Your goal now: ${QuranProgress.goalPages} pages',
                    chevron: false,
                    trailing: QuranProgress.goalPages == perDay
                        ? Icon(CupertinoIcons.checkmark_alt, color: p.good)
                        : TextButton(
                            onPressed: () {
                              QuranProgress.set('goalPages', perDay);
                              Notify.rescheduleAll();
                              toast(context, 'Daily Quran goal set to $perDay pages');
                            },
                            child: const Text('Use this')),
                  ),
                ],
              ),
              GroupSection(header: 'Qaza fasts', footer: 'Missed and excused fasts are added automatically.', children: [
                SettingsTile(
                  icon: CupertinoIcons.clock_fill,
                  color: const Color(0xFFFF9500),
                  title: '${Ramadan.qazaOutstanding()} to make up',
                  chevron: false,
                ),
                SettingsTile(
                  title: 'From earlier years',
                  chevron: false,
                  trailing: Stepper2(
                    label: '${Ramadan.qaza['initial']}',
                    onMinus: () => Ramadan.adjQaza('initial', -1),
                    onPlus: () => Ramadan.adjQaza('initial', 1),
                  ),
                ),
                SettingsTile(
                  title: 'Made up',
                  chevron: false,
                  trailing: Stepper2(
                    label: '${Ramadan.qaza['madeUp']}',
                    onMinus: () => Ramadan.adjQaza('madeUp', -1),
                    onPlus: () => Ramadan.adjQaza('madeUp', 1),
                  ),
                ),
              ]),
              const SectionTitle('Dua at iftar'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(22)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('ذَهَبَ الظَّمَأُ وَابْتَلَّتِ الْعُرُوقُ وَثَبَتَ الْأَجْرُ إِنْ شَاءَ اللَّهُ',
                        textAlign: TextAlign.right,
                        textDirection: ui.TextDirection.rtl,
                        style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 22, height: 2, color: p.text)),
                    const SizedBox(height: 6),
                    Text('"The thirst is gone, the veins are moistened, and the reward is certain, if Allah wills."',
                        style: TextStyle(fontSize: 14.5, height: 1.4, color: p.text)),
                    const SizedBox(height: 4),
                    Text('Abu Dawud 2357', style: muted(context)),
                  ]),
                ),
              ),
              GroupSection(children: [
                SwitchTile(
                  icon: CupertinoIcons.bell_fill,
                  color: const Color(0xFFFF3B30),
                  title: 'Sehri & iftar reminders',
                  subtitle: '45 min before sehri ends, and at iftar',
                  value: s.settings['ramadanNotif'] != false,
                  onChanged: (v) {
                    s.setSetting('ramadanNotif', v);
                    Notify.rescheduleAll();
                  },
                ),
                SwitchTile(
                  icon: CupertinoIcons.eye_fill,
                  color: const Color(0xFF8E8E93),
                  title: 'Preview Ramadan mode',
                  subtitle: 'Try the Ramadan screens before it starts',
                  value: Ramadan.preview,
                  onChanged: (v) => s.setSetting('ramadanPreview', v),
                ),
              ]),
            ],
          ),
        );
      },
    );
  }
}
