import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../books_data.dart';
import 'dart:ui' as ui;
import '../adhkar.dart';
import '../notable_ayahs.dart';
import '../quran_data.dart';
import '../events_src.dart';
import '../hijri.dart';
import '../notify.dart';
import '../prayer.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'adhkar.dart';
import 'events.dart';
import 'ramadan.dart';
import 'quran.dart';
import 'salah.dart';
import 'settings.dart';

/// The prayer "window" we're in right now.
class PrayerWindow {
  final String? key; // fajr/dhuhr/asr/maghrib/isha, null between sunrise and dhuhr
  final String label;
  final DateTime start, end;
  final DateTime prayerDay; // which day's record this prayer belongs to
  PrayerWindow(this.key, this.label, this.start, this.end, this.prayerDay);
  double progress(DateTime now) =>
      (now.difference(start).inSeconds / math.max(1, end.difference(start).inSeconds)).clamp(0.0, 1.0);
}

PrayerWindow currentWindow(DateTime now) {
  final s = AppStore.I;
  final today = DateTime(now.year, now.month, now.day);
  final y = s.timesFor(today.subtract(const Duration(days: 1)));
  final t = s.timesFor(today);
  final n = s.timesFor(today.add(const Duration(days: 1)));
  if (now.isBefore(t['fajr'])) return PrayerWindow('isha', 'Isha', y['isha'], t['fajr'], today.subtract(const Duration(days: 1)));
  if (now.isBefore(t['sunrise'])) return PrayerWindow('fajr', 'Fajr', t['fajr'], t['sunrise'], today);
  if (now.isBefore(t['dhuhr'])) return PrayerWindow(null, 'Duha', t['sunrise'], t['dhuhr'], today);
  if (now.isBefore(t['asr'])) return PrayerWindow('dhuhr', prayerLabel('dhuhr', today), t['dhuhr'], t['asr'], today);
  if (now.isBefore(t['maghrib'])) return PrayerWindow('asr', 'Asr', t['asr'], t['maghrib'], today);
  if (now.isBefore(t['isha'])) return PrayerWindow('maghrib', 'Maghrib', t['maghrib'], t['isha'], today);
  return PrayerWindow('isha', 'Isha', t['isha'], n['fajr'], today);
}

/// Makruh (disliked) times for voluntary prayer, if we're in one now.
String? makruhNow(DateTime now) {
  final t = AppStore.I.timesFor(now);
  final sunset = t['maghrib'].subtract(const Duration(minutes: 1));
  if (now.isAfter(t['sunrise']) && now.isBefore(t['sunrise'].add(const Duration(minutes: 15)))) {
    return 'Sunrise: avoid voluntary prayer until ${DateFormat.jm().format(t['sunrise'].add(const Duration(minutes: 15)))}';
  }
  if (now.isAfter(t['dhuhr'].subtract(const Duration(minutes: 10))) && now.isBefore(t['dhuhr'])) {
    return 'Zawal: avoid voluntary prayer until ${DateFormat.jm().format(t['dhuhr'])}';
  }
  if (now.isAfter(sunset.subtract(const Duration(minutes: 15))) && now.isBefore(t['maghrib'])) {
    return 'Sun is setting: avoid voluntary prayer until Maghrib';
  }
  return null;
}

class TodayScreen extends StatefulWidget {
  final void Function(int) onOpenTab;
  const TodayScreen({super.key, required this.onOpenTab});
  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  Timer? _tick;
  Future<List<Upcoming>>? _events;
  final _page = PageController(viewportFraction: 0.92);

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _events = upcomingEvents(days: 60);
    AppStore.I.addListener(_onStore);
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tick?.cancel();
    _page.dispose();
    AppStore.I.removeListener(_onStore);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final s = AppStore.I;
    final now = DateTime.now();
    final win = currentWindow(now);
    final next = s.nextPrayer();
    final makruh = makruhNow(now);
    final tasks = s.tasksForDay(now);
    final tasksDone = tasks.where((t) => s.isDoneOn(t, now)).length;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => _events = upcomingEvents(days: 60));
          await _events;
        },
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: _SkyHeader(
              now: now,
              onSettings: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
              onTap: () => showDayDetails(context, now),
            ),
          ),
          SliverList(
            delegate: SliverChildListDelegate([
              // ---------------- prayer hero ----------------
              const RamadanTodayCard(),
              _PrayerHero(win: win, next: next, now: now, onOpenSalah: () => widget.onOpenTab(2)),
              if (makruh != null)
                Card(
                  color: p.warn.withValues(alpha: 0.15),
                  child: ListTile(
                    leading: Icon(Icons.wb_twilight, color: p.warn),
                    title: Text(makruh, style: TextStyle(color: p.text, fontSize: 14)),
                  ),
                ),
              // ---------------- stats ----------------
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
                child: Row(children: [
                  _StatTile(
                    label: 'Salah today',
                    value: '${s.prayedCount(now)}/5',
                    progress: s.prayedCount(now) / 5,
                    icon: Icons.mosque_outlined,
                    onTap: () => widget.onOpenTab(2),
                  ),
                  _StatTile(
                    label: 'Tasks',
                    value: '$tasksDone/${tasks.length}',
                    progress: tasks.isEmpty ? 0 : tasksDone / tasks.length,
                    icon: Icons.check_circle_outline,
                    onTap: () => widget.onOpenTab(4),
                  ),
                  _StatTile(
                    label: 'Streak',
                    value: '${s.salahStreak()}d',
                    icon: Icons.local_fire_department_outlined,
                    color: p.accent,
                    onTap: () => widget.onOpenTab(2),
                  ),
                  _StatTile(
                    label: 'Qaza',
                    value: '${s.qazaOutstanding}',
                    icon: Icons.history,
                    color: s.qazaOutstanding > 0 ? p.warn : p.good,
                    onTap: () => widget.onOpenTab(2),
                  ),
                ]),
              ),
              // ---------------- countdowns ----------------
              FutureBuilder<List<Upcoming>>(
                future: _events,
                builder: (ctx, snap) => _Countdowns(now: now, events: snap.data ?? const []),
              ),
              // ---------------- ayah of the day (swipe for earlier days) ----------------
              SizedBox(
                height: 330,
                child: FutureBuilder(
                  future: Quran.I.load(),
                  builder: (ctx, _) => PageView.builder(
                    controller: _page,
                    reverse: true,
                    itemBuilder: (ctx, i) => _DailyAyahCard(day: now.subtract(Duration(days: i)), first: i == 0),
                  ),
                ),
              ),
              // ---------------- tasks ----------------
              SectionTitle("Today's tasks",
                  trailing: TextButton(onPressed: () => widget.onOpenTab(4), child: const Text('All tasks'))),
              if (tasks.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: tasksDone / tasks.length,
                      minHeight: 6,
                      backgroundColor: p.faint,
                      color: p.primary,
                    ),
                  ),
                ),
              const QuickAdd(),
              if (tasks.isEmpty)
                Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 4), child: Text('Nothing for today. Add something above.', style: muted(context)))
              else
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(children: [for (final t in tasks.take(10)) SwipeTask(task: t, day: now)]),
                ),
              if (tasks.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
                  child: Text('Swipe right to complete · left to delete', style: muted(context).copyWith(fontSize: 11)),
                ),
              // ---------------- quran + book ----------------
              Row(children: [
                Expanded(child: _QuranMini(onTap: () => widget.onOpenTab(3))),
                Expanded(child: _BookMini(onTap: () => widget.onOpenTab(1))),
              ]),
              const _AdhkarRow(),
              // ---------------- upcoming ----------------
              SectionTitle('Upcoming',
                  trailing: TextButton(
                      onPressed: () async {
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => const EventsScreen()));
                        setState(() => _events = upcomingEvents(days: 60));
                      },
                      child: const Text('Manage'))),
              FutureBuilder<List<Upcoming>>(
                future: _events,
                builder: (ctx, snap) {
                  final list = (snap.data ?? []).where((e) => e.date.difference(now).inDays <= 30).toList();
                  if (list.isEmpty) {
                    return Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                        child: Text('Nothing in the next 30 days.', style: muted(ctx)));
                  }
                  return Card(
                    child: Column(children: [
                      for (final e in list.take(10))
                        ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: _srcColor(p, e.source).withValues(alpha: 0.18),
                            child: Icon(_srcIcon(e.source), size: 16, color: _srcColor(p, e.source)),
                          ),
                          title: Text(e.title),
                          trailing: Text(relDay(e.date), style: muted(ctx)),
                        ),
                    ]),
                  );
                },
              ),
              SizedBox(height: 28 + MediaQuery.of(context).padding.bottom),
            ]),
          ),
        ]),
      ),
    );
  }

  IconData _srcIcon(String s) =>
      s == 'islamic' ? Icons.nightlight_outlined : s == 'phone' ? Icons.calendar_month_outlined : Icons.cake_outlined;
  Color _srcColor(Pal p, String s) => s == 'islamic' ? p.primary : s == 'phone' ? p.accent : p.bad;
}

String relDay(DateTime d) {
  final today = DateTime.now();
  final diff = DateTime(d.year, d.month, d.day).difference(DateTime(today.year, today.month, today.day)).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  if (diff < 7) return DateFormat('EEEE').format(d);
  return 'in $diff days · ${DateFormat('d MMM').format(d)}';
}

String fmtDur(Duration d, {bool secs = true}) {
  if (d.isNegative) d = Duration.zero;
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  if (!secs) return h > 0 ? '${h}h ${m}m' : '${m}m';
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

// =====================================================================
// Sky header with the sun / moon moving along an arc
// =====================================================================
class _SkyHeader extends StatelessWidget {
  final DateTime now;
  final VoidCallback onSettings, onTap;
  const _SkyHeader({required this.now, required this.onSettings, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final s = AppStore.I;
    final t = s.timesFor(now);
    final h = toHijri(now, offset: (s.settings['hijriOffset'] as num).toInt());
    final name = (s.settings['name'] as String?)?.trim() ?? '';
    final greet = switch (p.phase) {
      Phase.day => now.hour < 12 ? 'Good morning' : 'Good afternoon',
      Phase.evening => 'Good evening',
      Phase.night => now.hour < 5 ? 'Peaceful night' : 'Good night',
    };
    final onSky = p.isLight ? const Color(0xFF12324A) : Colors.white;
    double frac;
    bool sun;
    if (now.isAfter(t['sunrise']) && now.isBefore(t['maghrib'])) {
      sun = true;
      frac = now.difference(t['sunrise']).inSeconds / t['maghrib'].difference(t['sunrise']).inSeconds;
    } else {
      sun = false;
      final start = now.isBefore(t['sunrise']) ? s.timesFor(now.subtract(const Duration(days: 1)))['maghrib'] : t['maghrib'];
      final end = now.isBefore(t['sunrise']) ? t['sunrise'] : s.timesFor(now.add(const Duration(days: 1)))['sunrise'];
      frac = now.difference(start).inSeconds / end.difference(start).inSeconds;
    }
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: p.sky),
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(40)),
        ),
        padding: EdgeInsets.fromLTRB(22, MediaQuery.of(context).padding.top + 10, 14, 18),
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _ArcPainter(frac.clamp(0.0, 1.0), sun, onSky, p.phase))),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(name.isEmpty ? greet : '$greet, $name',
                    style: TextStyle(color: onSky.withValues(alpha: 0.85), fontSize: 15, fontWeight: FontWeight.w500)),
              ),
              GestureDetector(
                onTap: onSettings,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: onSky.withValues(alpha: 0.14)),
                  child: Icon(CupertinoIcons.gear_alt_fill, color: onSky, size: 21),
                ),
              ),
            ]),
            Text(DateFormat('EEEE, d MMMM').format(now),
                style: TextStyle(
                    color: onSky, fontFamily: 'InterDisplay', fontSize: 33, fontWeight: FontWeight.w700, letterSpacing: -1.1, height: 1.1)),
            const SizedBox(height: 2),
            Text(h.label, style: TextStyle(color: onSky.withValues(alpha: 0.8), fontSize: 14)),
            const SizedBox(height: 46),
            Row(children: [
              Icon(Icons.wb_sunny_outlined, size: 15, color: onSky.withValues(alpha: 0.75)),
              Text('  ${DateFormat.jm().format(t['sunrise'])}', style: TextStyle(color: onSky.withValues(alpha: 0.75), fontSize: 12)),
              const Spacer(),
              Text('Tap for Ishraq, Zawal, Tahajjud', style: TextStyle(color: onSky.withValues(alpha: 0.6), fontSize: 11)),
              const Spacer(),
              Text('${DateFormat.jm().format(t['maghrib'])}  ', style: TextStyle(color: onSky.withValues(alpha: 0.75), fontSize: 12)),
              Icon(Icons.nights_stay_outlined, size: 15, color: onSky.withValues(alpha: 0.75)),
              const SizedBox(width: 12),
            ]),
          ]),
        ]),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  final double frac;
  final bool sun;
  final Color c;
  final Phase phase;
  _ArcPainter(this.frac, this.sun, this.c, this.phase);

  @override
  void paint(Canvas canvas, Size size) {
    if (phase != Phase.day) {
      final rnd = math.Random(7);
      final sp = Paint()..color = Colors.white.withValues(alpha: phase == Phase.night ? 0.55 : 0.3);
      for (var i = 0; i < 40; i++) {
        canvas.drawCircle(Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height * 0.7),
            rnd.nextDouble() * 1.3 + 0.3, sp);
      }
    }
    const left = 18.0;
    final right = size.width - 26.0, base = size.height - 30;
    final top = size.height * 0.48;
    final path = Path()..moveTo(left, base);
    path.quadraticBezierTo((left + right) / 2, top - (base - top), right, base);
    final dash = Paint()
      ..color = c.withValues(alpha: 0.35)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 6), dash);
        d += 11;
      }
      final pos = m.getTangentForOffset(m.length * frac)!.position;
      final glow = Paint()
        ..color = (sun ? const Color(0xFFFFD36B) : Colors.white).withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
      canvas.drawCircle(pos, 16, glow);
      if (sun) {
        canvas.drawCircle(pos, 10, Paint()..color = const Color(0xFFFFC83D));
      } else {
        canvas.drawCircle(pos, 9, Paint()..color = const Color(0xFFF1F0E8));
        canvas.drawCircle(pos + const Offset(4, -3), 8, Paint()..color = Pal.forPhase(phase).sky[1]);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ArcPainter oldDelegate) =>
      oldDelegate.frac != frac || oldDelegate.sun != sun || oldDelegate.c != c;
}

// =====================================================================
// Prayer hero: countdown ring + current window + quick mark
// =====================================================================
class _PrayerHero extends StatelessWidget {
  final PrayerWindow win;
  final MapEntry<String, DateTime> next;
  final DateTime now;
  final VoidCallback onOpenSalah;
  const _PrayerHero({required this.win, required this.next, required this.now, required this.onOpenSalah});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final s = AppStore.I;
    final rec = win.key == null ? const {} : s.peek(win.prayerDay, win.key!);
    final st = rec['s'] as String?;
    final left = next.value.difference(now);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onOpenSalah,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(children: [
            Row(children: [
              SizedBox(
                width: 118,
                height: 118,
                child: CustomPaint(
                  painter: _RingPainter(win.progress(now), p.primary, p.faint),
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(fmtDur(left),
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: p.text,
                              fontFeatures: const [FontFeature.tabularFigures()])),
                      Text('to ${prayerLabel(next.key, next.value)}', style: muted(context).copyWith(fontSize: 12)),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(win.key == null ? 'DUHA TIME' : 'NOW', style: TextStyle(fontSize: 11, letterSpacing: 1.3, color: p.muted)),
                  Text(win.key == null ? 'No fard prayer' : win.label,
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: p.text)),
                  Text(
                      win.key == null
                          ? '${prayerLabel('dhuhr', now)} at ${DateFormat.jm().format(win.end)}'
                          : 'until ${DateFormat.jm().format(win.end)} · ${fmtDur(win.end.difference(now), secs: false)} left',
                      style: muted(context)),
                  const SizedBox(height: 10),
                  if (win.key != null && st == null)
                    FilledButton.icon(
                      icon: const Icon(Icons.check, size: 18),
                      label: Text('Mark ${win.label} prayed'),
                      onPressed: () => markPrayed(context, win.prayerDay, win.key!),
                    )
                  else if (win.key != null)
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      Chip(
                        avatar: Icon(statusIcon(st), size: 16, color: statusColor(context, st)),
                        label: Text(st == 'prayed' ? 'Prayed ${rec['t'] ?? ''}' : '$st'),
                      ),
                      FilterChip(
                        label: const Text('Jamaat'),
                        selected: rec['j'] == true,
                        onSelected: (_) => s.togglePrayerFlag(win.prayerDay, win.key!, 'j'),
                      ),
                    ]),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            _PrayerStrip(day: now, current: win.prayerDay.day == now.day ? win.key : null),
          ]),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double v;
  final Color fg, bg;
  _RingPainter(this.v, this.fg, this.bg);
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(6, 6, size.width - 12, size.height - 12);
    final base = Paint()
      ..color = bg
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, math.pi * 2, false, base);
    final fgP = Paint()
      ..color = fg
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, fgP);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.v != v || oldDelegate.fg != fg || oldDelegate.bg != bg;
}

class _PrayerStrip extends StatelessWidget {
  final DateTime day;
  final String? current;
  const _PrayerStrip({required this.day, required this.current});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final s = AppStore.I;
    final times = s.timesFor(day);
    return Row(children: [
      for (final k in prayerKeys)
        Expanded(
          child: Builder(builder: (ctx) {
            final st = s.peek(day, k)['s'] as String?;
            final isCur = k == current;
            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                if (st == null && !times[k].isAfter(DateTime.now())) {
                  markPrayed(ctx, day, k);
                } else {
                  showPrayerSheet(ctx, day, k);
                }
              },
              onLongPress: () => showPrayerSheet(ctx, day, k),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isCur ? p.primary.withValues(alpha: 0.16) : p.surfaceHi,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: isCur ? p.primary : Colors.transparent, width: 1.2),
                ),
                child: Column(children: [
                  Icon(statusIcon(st), color: statusColor(ctx, st), size: 22),
                  const SizedBox(height: 3),
                  Text(prayerLabel(k, day),
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: TextStyle(fontSize: 12, color: p.text, fontWeight: isCur ? FontWeight.w600 : null)),
                  Text(DateFormat('h:mm').format(times[k]), style: TextStyle(fontSize: 11, color: p.muted)),
                ]),
              ),
            );
          }),
        ),
    ]);
  }
}

// =====================================================================
// Stats + countdowns
// =====================================================================
class _StatTile extends StatelessWidget {
  final String label, value;
  final double? progress;
  final IconData icon;
  final Color? color;
  final VoidCallback onTap;
  const _StatTile(
      {required this.label, required this.value, this.progress, required this.icon, this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final c = color ?? p.primary;
    return Expanded(
      child: Card(
        margin: const EdgeInsets.all(4),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(children: [
              SizedBox(
                width: 40,
                height: 40,
                child: Stack(alignment: Alignment.center, children: [
                  if (progress != null)
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(
                          value: progress, strokeWidth: 4, color: c, backgroundColor: p.faint, strokeCap: StrokeCap.round),
                    ),
                  Icon(icon, size: 18, color: c),
                ]),
              ),
              const SizedBox(height: 6),
              Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: p.text)),
              Text(label, style: TextStyle(fontSize: 11, color: p.muted)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Countdowns extends StatelessWidget {
  final DateTime now;
  final List<Upcoming> events;
  const _Countdowns({required this.now, required this.events});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final off = (AppStore.I.settings['hijriOffset'] as num).toInt();
    final chips = <Widget>[];
    final toFri = (DateTime.friday - now.weekday) % 7;
    if (toFri == 0) {
      chips.add(_chip(context, Icons.mosque, "Jumu'ah today · read Al-Kahf", p.primary));
    } else {
      chips.add(_chip(context, Icons.mosque_outlined, "Jumu'ah ${toFri == 1 ? 'tomorrow' : 'in $toFri days'}", p.primary));
    }
    final h = toHijri(now, offset: off);
    final ramStart = fromHijri(h.m > 9 ? h.y + 1 : h.y, 9, 1, offset: off);
    if (h.m == 9) {
      chips.add(_chip(context, Icons.nightlight_round, 'Ramadan day ${h.d}', p.accent));
    } else {
      chips.add(_chip(context, Icons.nightlight_round,
          'Ramadan in ${DateTime(ramStart.year, ramStart.month, ramStart.day).difference(DateTime(now.year, now.month, now.day)).inDays} days', p.accent));
    }
    final isl = events.where((e) => e.source == 'islamic' && !e.title.startsWith('Ramadan begins')).toList();
    if (isl.isNotEmpty) {
      chips.add(_chip(context, Icons.star_border, '${isl.first.title} · ${relDay(isl.first.date)}', p.primary));
    }
    final mine = events.where((e) => e.source != 'islamic').toList();
    if (mine.isNotEmpty) {
      chips.add(_chip(context, Icons.cake_outlined, '${mine.first.title} · ${relDay(mine.first.date)}', p.bad));
    }
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        children: chips,
      ),
    );
  }

  Widget _chip(BuildContext c, IconData i, String t, Color col) => Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: col.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(28)),
        child: Row(children: [
          Icon(i, size: 16, color: col),
          const SizedBox(width: 6),
          Text(t, style: TextStyle(fontSize: 13, color: Pal.of(c).text)),
        ]),
      );
}

// =====================================================================
// Day details sheet: Ishraq, Zawal, midnight, last third
// =====================================================================
Future<void> showDayDetails(BuildContext context, DateTime now) async {
  final s = AppStore.I;
  final t = s.timesFor(now);
  final nf = s.timesFor(now.add(const Duration(days: 1)))['fajr'];
  final night = nf.difference(t['maghrib']);
  final midnight = t['maghrib'].add(night ~/ 2);
  final lastThird = t['maghrib'].add(night * 2 ~/ 3);
  final dayLen = t['maghrib'].difference(t['sunrise']);
  final rows = <(String, DateTime, IconData)>[
    ('Fajr', t['fajr'], Icons.dark_mode_outlined),
    ('Sunrise', t['sunrise'], Icons.wb_twilight),
    ('Ishraq / Duha begins', t['sunrise'].add(const Duration(minutes: 15)), Icons.wb_sunny_outlined),
    ('Zawal (avoid nafl)', t['dhuhr'].subtract(const Duration(minutes: 10)), Icons.do_not_disturb_on_outlined),
    ('Zuhr', t['dhuhr'], Icons.light_mode_outlined),
    ('Asr', t['asr'], Icons.wb_cloudy_outlined),
    ('Maghrib', t['maghrib'], Icons.nights_stay_outlined),
    ('Isha', t['isha'], Icons.bedtime_outlined),
    ('Islamic midnight', midnight, Icons.brightness_3_outlined),
    ('Last third (Tahajjud)', lastThird, Icons.star_outline),
  ];
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final p = Pal.of(ctx);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text("Today's times", style: Theme.of(ctx).textTheme.titleLarge),
          Text('Day length ${fmtDur(dayLen, secs: false)} · ${AppStore.I.settings['locName']}', style: muted(ctx)),
          const SizedBox(height: 8),
          for (final r in rows)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(r.$3, color: r.$2.isBefore(DateTime.now()) ? p.muted : p.primary),
              title: Text(r.$1),
              trailing: Text(DateFormat.jm().format(r.$2), style: TextStyle(fontSize: 15, color: p.text)),
            ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            icon: const Icon(Icons.notifications_active_outlined),
            label: const Text('Remind me for Tahajjud tonight'),
            onPressed: () async {
              await Notify.scheduleOne(lastThird, 'Tahajjud', 'The last third of the night has begun.');
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) toast(context, 'Reminder set for ${DateFormat.jm().format(lastThird)}');
            },
          ),
        ]),
      );
    },
  );
}

class _QuranMini extends StatelessWidget {
  final VoidCallback onTap;
  const _QuranMini({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final today = QuranProgress.pagesOn(DateTime.now());
    final goal = QuranProgress.goalPages;
    String sub = 'Continue ${QuranProgress.last}';
    if (Quran.I.loaded) {
      final a = Quran.I.byKey(QuranProgress.last);
      sub = '${Quran.I.surahs[a.s - 1].name} ${a.key}';
    }
    return Card(
      margin: const EdgeInsets.fromLTRB(14, 6, 5, 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.auto_stories, size: 18, color: p.primary),
              const SizedBox(width: 6),
              Text('Quran', style: TextStyle(fontWeight: FontWeight.w600, color: p.text)),
              const Spacer(),
              Text('$today/$goal pg', style: TextStyle(fontSize: 12, color: today >= goal ? p.good : p.muted)),
            ]),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                  value: goal == 0 ? 0 : (today / goal).clamp(0, 1).toDouble(), minHeight: 5, color: p.primary, backgroundColor: p.faint),
            ),
            const SizedBox(height: 8),
            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted(context)),
            Text('${fmtMins(QuranProgress.secondsOn(DateTime.now()))} today',
                style: TextStyle(fontSize: 12, color: p.muted, fontWeight: FontWeight.w500)),
          ]),
        ),
      ),
    );
  }
}

class _BookMini extends StatelessWidget {
  final VoidCallback onTap;
  const _BookMini({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final today = Books.minutesOn(DateTime.now()).round();
    final goal = Books.goalMin();
    final reading = Books.all.where((b) => b['shelf'] == 'reading').toList()
      ..sort((a, b) => ((b['lastOpened'] as String?) ?? '').compareTo((a['lastOpened'] as String?) ?? ''));
    return Card(
      margin: const EdgeInsets.fromLTRB(5, 6, 14, 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.menu_book, size: 18, color: p.accent),
              const SizedBox(width: 6),
              Text('Reading', style: TextStyle(fontWeight: FontWeight.w600, color: p.text)),
              const Spacer(),
              Text('$today/$goal min', style: TextStyle(fontSize: 12, color: today >= goal ? p.good : p.muted)),
            ]),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: (today / goal).clamp(0, 1).toDouble(), minHeight: 5, color: p.accent, backgroundColor: p.faint),
            ),
            const SizedBox(height: 8),
            Text(reading.isEmpty ? 'Add a book' : '${reading.first['title']} · ${(Books.progress(reading.first) * 100).round()}%',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: muted(context)),
          ]),
        ),
      ),
    );
  }
}


// =====================================================================
// Ayah of the day: Arabic + translation, with its fact
// =====================================================================
class _DailyAyahCard extends StatelessWidget {
  final DateTime day;
  final bool first;
  const _DailyAyahCard({required this.day, required this.first});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final n = dailyNotable(day);
    final c = n.category.color;
    final q = Quran.I;
    final ayahs = q.loaded ? [for (var i = 0; i < n.count && i < 3; i++) q.byKey('${n.surah}:${n.ayah + i}')] : <Ayah>[];
    final ar = ayahs.map((a) => a.ar).join(' ۝ ');
    final en = ayahs.map((a) => a.en).join(' ');
    final sname = q.loaded ? q.surahs[n.surah - 1].name : 'Surah ${n.surah}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: GestureDetector(
        onTap: () => openReader(context, n.surah, ayah: n.ayah),
        onLongPress: () {
          Clipboard.setData(ClipboardData(text: '$ar\n\n"$en" (Quran ${n.ref})'));
          toast(context, 'Copied');
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [c.withValues(alpha: p.isLight ? 0.20 : 0.26), p.primary.withValues(alpha: 0.10)],
            ),
            border: Border.all(color: c.withValues(alpha: 0.35)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.auto_stories, size: 16, color: c),
              const SizedBox(width: 6),
              Text(first ? 'AYAH OF THE DAY' : DateFormat('EEE d MMM').format(day).toUpperCase(),
                  style: TextStyle(fontSize: 11, letterSpacing: 1.2, color: p.muted, fontWeight: FontWeight.w600)),
              const Spacer(),
              GestureDetector(
                onTap: () => showNotable(context, n),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: c.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(20)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(n.category.icon, size: 14, color: c),
                    const SizedBox(width: 4),
                    Text('Fact', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c)),
                  ]),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Text(n.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'InterDisplay', fontSize: 17, fontWeight: FontWeight.w700, color: p.text, letterSpacing: -0.3)),
            const SizedBox(height: 6),
            if (ar.isNotEmpty)
              Text(ar,
                  textAlign: TextAlign.right,
                  textDirection: ui.TextDirection.rtl,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 21, height: 1.9, color: p.text)),
            const SizedBox(height: 4),
            Expanded(
              child: Text(en.isEmpty ? n.fact : '"$en"',
                  overflow: TextOverflow.fade, style: TextStyle(fontSize: 14.5, height: 1.4, color: p.text.withValues(alpha: 0.85))),
            ),
            const SizedBox(height: 4),
            Row(children: [
              Text('$sname · ${n.ref}', style: muted(context)),
              const Spacer(),
              if (first) Text('swipe ›', style: TextStyle(fontSize: 11, color: p.muted)),
            ]),
          ]),
        ),
      ),
    );
  }
}


// =====================================================================
// Adhkar (morning / evening) + tasbih quick cards
// =====================================================================
class _AdhkarRow extends StatelessWidget {
  const _AdhkarRow();

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final now = DateTime.now();
    final m = Adhkar.done(now, 'm'), e = Adhkar.done(now, 'e');
    void open(int tab) => Navigator.push(context, MaterialPageRoute(builder: (_) => AdhkarScreen(initial: tab)));
    Widget dot(String l, bool done) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(done ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle, size: 16, color: done ? p.good : p.muted),
          const SizedBox(width: 4),
          Text(l, style: TextStyle(fontSize: 12.5, color: p.text)),
        ]);
    return Row(children: [
      Expanded(
        child: Card(
          margin: const EdgeInsets.fromLTRB(16, 6, 5, 6),
          child: InkWell(
            onTap: () => open(defaultAdhkarTab()),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(CupertinoIcons.sparkles, size: 18, color: Color(0xFFE0A526)),
                  const SizedBox(width: 6),
                  Text('Adhkar', style: TextStyle(fontWeight: FontWeight.w600, color: p.text)),
                ]),
                const SizedBox(height: 10),
                dot('Morning', m),
                const SizedBox(height: 4),
                dot('Evening', e),
              ]),
            ),
          ),
        ),
      ),
      Expanded(
        child: Card(
          margin: const EdgeInsets.fromLTRB(5, 6, 16, 6),
          child: InkWell(
            onTap: () => open(2),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(CupertinoIcons.circle_grid_hex_fill, size: 18, color: p.primary),
                  const SizedBox(width: 6),
                  Text('Tasbih', style: TextStyle(fontWeight: FontWeight.w600, color: p.text)),
                ]),
                const SizedBox(height: 6),
                Text('${Adhkar.todayCount()}',
                    style: TextStyle(fontFamily: 'InterDisplay', fontSize: 26, fontWeight: FontWeight.w700, color: p.text)),
                Text('today · ${Adhkar.streak()}d adhkar streak', style: TextStyle(fontSize: 12, color: p.muted)),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}
