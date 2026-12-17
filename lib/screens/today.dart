import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../content.dart';
import '../events_src.dart';
import '../hijri.dart';
import '../prayer.dart';
import '../store.dart';
import '../widgets.dart';
import 'events.dart';
import 'salah.dart';
import 'settings.dart';

class TodayScreen extends StatefulWidget {
  final void Function(int) onOpenTab;
  const TodayScreen({super.key, required this.onOpenTab});
  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  Timer? _tick;
  Future<List<Upcoming>>? _events;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _events = upcomingEvents();
    AppStore.I.addListener(_onStore);
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tick?.cancel();
    AppStore.I.removeListener(_onStore);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStore.I;
    final now = DateTime.now();
    final h = toHijri(now, offset: (s.settings['hijriOffset'] as num).toInt());
    final next = s.nextPrayer();
    final left = next.value.difference(now);
    final rem = reminderFor(now);
    final tasks = s.tasksForDay(now);
    final times = s.timesFor(now);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(DateFormat('EEEE, d MMMM').format(now), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          Text(h.label, style: muted),
        ]),
        actions: [
          IconButton(
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()))),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => _events = upcomingEvents());
          await _events;
        },
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          // ---- next prayer ----
          Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => widget.onOpenTab(2),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text('Next: ${prayerNames[next.key]}', style: const TextStyle(fontSize: 16, color: Colors.white70)),
                    const Spacer(),
                    Text(DateFormat.jm().format(next.value), style: const TextStyle(fontSize: 16, color: Colors.white70)),
                  ]),
                  const SizedBox(height: 6),
                  Text(_fmt(left),
                      style: TextStyle(
                          fontSize: 40, fontWeight: FontWeight.w300, color: Theme.of(context).colorScheme.primary,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                  const SizedBox(height: 12),
                  _PrayerStrip(day: now, times: times),
                ]),
              ),
            ),
          ),
          // ---- daily reminder ----
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(rem.isAyah ? 'AYAH OF THE DAY' : 'HADITH OF THE DAY',
                    style: const TextStyle(fontSize: 11, letterSpacing: 1.2, color: Colors.white54)),
                const SizedBox(height: 8),
                Text('"${rem.text}"', style: const TextStyle(fontSize: 16, height: 1.45)),
                const SizedBox(height: 8),
                Text(rem.ref, style: muted),
              ]),
            ),
          ),
          // ---- tasks ----
          SectionTitle("Today's tasks",
              trailing: TextButton(onPressed: () => widget.onOpenTab(4), child: const Text('All'))),
          const QuickAdd(),
          if (tasks.isEmpty)
            const Padding(padding: EdgeInsets.fromLTRB(20, 4, 20, 4), child: Text('Nothing for today.', style: muted))
          else
            Card(child: Column(children: [for (final t in tasks.take(8)) TaskTile(task: t, day: now)])),
          // ---- stage placeholders ----
          Card(
            child: Row(children: [
              Expanded(
                child: ListTile(
                  leading: const Icon(Icons.auto_stories_outlined),
                  title: const Text('Quran goal'),
                  subtitle: const Text('Stage 3', style: muted),
                  onTap: () => widget.onOpenTab(3),
                ),
              ),
              Expanded(
                child: ListTile(
                  leading: const Icon(Icons.menu_book_outlined),
                  title: const Text('Current book'),
                  subtitle: const Text('Stage 2', style: muted),
                  onTap: () => widget.onOpenTab(1),
                ),
              ),
            ]),
          ),
          // ---- upcoming events ----
          SectionTitle('Upcoming',
              trailing: TextButton(
                  onPressed: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => const EventsScreen()));
                    setState(() => _events = upcomingEvents());
                  },
                  child: const Text('Manage'))),
          FutureBuilder<List<Upcoming>>(
            future: _events,
            builder: (ctx, snap) {
              final list = snap.data ?? [];
              if (list.isEmpty) {
                return const Padding(
                    padding: EdgeInsets.fromLTRB(20, 4, 20, 4), child: Text('Nothing in the next 30 days.', style: muted));
              }
              return Card(
                child: Column(children: [
                  for (final e in list.take(10))
                    ListTile(
                      dense: true,
                      leading: Icon(
                          e.source == 'islamic'
                              ? Icons.nightlight_outlined
                              : e.source == 'phone'
                                  ? Icons.calendar_month_outlined
                                  : Icons.cake_outlined,
                          size: 20),
                      title: Text(e.title),
                      trailing: Text(_rel(e.date), style: muted),
                    ),
                ]),
              );
            },
          ),
        ]),
      ),
    );
  }

  String _fmt(Duration d) {
    if (d.isNegative) d = Duration.zero;
    final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _rel(DateTime d) {
    final today = DateTime.now();
    final diff = DateTime(d.year, d.month, d.day).difference(DateTime(today.year, today.month, today.day)).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff < 7) return DateFormat('EEEE').format(d);
    return DateFormat('d MMM').format(d);
  }
}

class _PrayerStrip extends StatelessWidget {
  final DateTime day;
  final DayTimes times;
  const _PrayerStrip({required this.day, required this.times});

  @override
  Widget build(BuildContext context) {
    final s = AppStore.I;
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      for (final k in prayerKeys)
        Builder(builder: (ctx) {
          final st = s.peek(day, k)['s'] as String?;
          final c = statusColor(st);
          return InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              if (st == null) {
                s.setPrayerStatus(day, k, 'prayed');
                toast(ctx, '${prayerNames[k]} marked prayed at ${hhmm(DateTime.now())}');
              } else {
                showPrayerSheet(ctx, day, k);
              }
            },
            onLongPress: () => showPrayerSheet(ctx, day, k),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Column(children: [
                Icon(st == null ? Icons.radio_button_unchecked : statusIcon(st), color: c, size: 26),
                const SizedBox(height: 4),
                Text(prayerNames[k]!, style: const TextStyle(fontSize: 12)),
                Text(hhmm(times[k]), style: const TextStyle(fontSize: 11, color: Colors.white38)),
              ]),
            ),
          );
        }),
    ]);
  }
}
