import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../hijri.dart';
import '../location.dart';
import '../notify.dart';
import '../prayer.dart';
import '../store.dart';
import '../widgets.dart';

Color statusColor(BuildContext c, String? s) {
  final p = Pal.of(c);
  return switch (s) {
    'prayed' => p.good,
    'qaza' => p.warn,
    'missed' => p.bad,
    _ => p.muted.withValues(alpha: 0.6),
  };
}

IconData statusIcon(String? s) => switch (s) {
      'prayed' => Icons.check_circle,
      'qaza' => Icons.history,
      'missed' => Icons.cancel,
      _ => Icons.radio_button_unchecked,
    };

Future<void> showPrayerSheet(BuildContext context, DateTime day, String k) async {
  await showModalBottomSheet(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: AppStore.I,
      builder: (ctx, _) {
        final s = AppStore.I;
        final r = s.peek(day, k);
        final st = r['s'] as String?;
        return Padding(
          padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${prayerNames[k]} · ${DateFormat('EEE d MMM').format(day)}', style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              emptySelectionAllowed: true,
              segments: const [
                ButtonSegment(value: 'prayed', label: Text('Prayed'), icon: Icon(Icons.check)),
                ButtonSegment(value: 'missed', label: Text('Missed'), icon: Icon(Icons.close)),
                ButtonSegment(value: 'qaza', label: Text('Qaza done'), icon: Icon(Icons.history)),
              ],
              selected: st == null ? <String>{} : {st},
              onSelectionChanged: (v) => s.setPrayerStatus(day, k, v.isEmpty ? null : v.first),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (st == 'prayed')
                ActionChip(
                  avatar: const Icon(Icons.schedule, size: 18),
                  label: Text('Prayed at ${r['t'] ?? '--:--'}'),
                  onPressed: () async {
                    final p = ((r['t'] as String?) ?? hhmm(DateTime.now())).split(':');
                    final tm = await showTimePicker(
                        context: ctx, initialTime: TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])));
                    if (tm != null) {
                      s.setPrayerTime(day, k,
                          '${tm.hour.toString().padLeft(2, '0')}:${tm.minute.toString().padLeft(2, '0')}');
                    }
                  },
                ),
              FilterChip(label: const Text('Jamaat'), selected: r['j'] == true, onSelected: (_) => s.togglePrayerFlag(day, k, 'j')),
              FilterChip(label: const Text('Sunnah'), selected: r['sun'] == true, onSelected: (_) => s.togglePrayerFlag(day, k, 'sun')),
            ]),
            const SizedBox(height: 8),
            Text('Missed prayers add to your qaza count. When you make one up, switch it to "Qaza done".', style: muted(context)),
          ]),
        );
      },
    ),
  );
}

class SalahScreen extends StatefulWidget {
  const SalahScreen({super.key});
  @override
  State<SalahScreen> createState() => _SalahScreenState();
}

class _SalahScreenState extends State<SalahScreen> {
  DateTime _day = DateTime.now();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppStore.I,
      builder: (context, _) {
        final s = AppStore.I;
        final times = s.timesFor(_day);
        final h = toHijri(_day, offset: (s.settings['hijriOffset'] as num).toInt());
        final isToday = dayKey(_day) == dayKey(DateTime.now());
        final day = s.peekDay(_day);
        return Scaffold(
          appBar: AppBar(title: const Text('Salah')),
          body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            // date switcher
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(children: [
                IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => setState(() => _day = _day.subtract(const Duration(days: 1)))),
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final d = await showDatePicker(
                          context: context, firstDate: DateTime(2020), lastDate: DateTime.now(), initialDate: _day);
                      if (d != null) setState(() => _day = d);
                    },
                    child: Column(children: [
                      Text(isToday ? 'Today' : DateFormat('EEE d MMM yyyy').format(_day),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      Text(h.label, style: muted(context)),
                    ]),
                  ),
                ),
                IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: isToday ? null : () => setState(() => _day = _day.add(const Duration(days: 1)))),
              ]),
            ),
            Card(
              child: Column(children: [
                for (final k in ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'])
                  if (k == 'sunrise')
                    ListTile(
                      dense: true,
                      leading: Icon(Icons.wb_twilight, color: Pal.of(context).muted),
                      title: Text('Sunrise', style: TextStyle(color: Pal.of(context).muted)),
                      trailing: Text(DateFormat.jm().format(times[k]), style: muted(context)),
                    )
                  else
                    _PrayerRow(day: _day, k: k, time: times[k]),
              ]),
            ),
            const SectionTitle('Extra prayers'),
            Card(
              child: Column(children: [
                CheckboxListTile(
                    title: const Text('Witr'),
                    value: day['witr'] == true,
                    onChanged: (_) => s.toggleExtra(_day, 'witr')),
                CheckboxListTile(
                    title: const Text('Tahajjud'),
                    value: day['tahajjud'] == true,
                    onChanged: (_) => s.toggleExtra(_day, 'tahajjud')),
              ]),
            ),
            const SectionTitle('Progress'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Row(children: [
                    _Stat('${s.salahStreak()}', 'day streak\n(all 5 prayed)'),
                    _Stat('${s.qazaOutstanding}', 'qaza\noutstanding'),
                    _Stat('${_weekPct(s)}%', 'prayed\nlast 7 days'),
                  ]),
                  const SizedBox(height: 14),
                  _WeekGrid(),
                ]),
              ),
            ),
            Card(
              child: Column(children: [
                ListTile(
                  title: const Text('Old qaza (before using the app)'),
                  subtitle: Text('${(s.data['qaza'] as Map)['initial']} prayers', style: muted(context)),
                  trailing: _PlusMinus(onMinus: () => s.adjustQaza('initial', -1), onPlus: () => s.adjustQaza('initial', 1)),
                ),
                ListTile(
                  title: const Text('Made up (old qaza)'),
                  subtitle: Text('${(s.data['qaza'] as Map)['madeUpOld']} prayers', style: muted(context)),
                  trailing: _PlusMinus(onMinus: () => s.adjustQaza('madeUpOld', -1), onPlus: () => s.adjustQaza('madeUpOld', 1)),
                ),
              ]),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.my_location),
                title: Text(s.settings['locName'] as String),
                subtitle: Text('${methodById(s.settings['method'] as String).name} · ${s.settings['hanafi'] == true ? 'Hanafi' : 'Shafi'} Asr',
                    style: muted(context)),
                trailing: TextButton(
                  child: const Text('Update'),
                  onPressed: () async {
                    final msg = await updateLocation(ask: true);
                    await Notify.rescheduleAll();
                    if (context.mounted) toast(context, msg);
                  },
                ),
              ),
            ),
          ]),
        );
      },
    );
  }

  int _weekPct(AppStore s) {
    var n = 0;
    for (var i = 0; i < 7; i++) {
      n += s.prayedCount(DateTime.now().subtract(Duration(days: i)));
    }
    return (n * 100 / 35).round();
  }
}

class _PrayerRow extends StatelessWidget {
  final DateTime day;
  final String k;
  final DateTime time;
  const _PrayerRow({required this.day, required this.k, required this.time});

  @override
  Widget build(BuildContext context) {
    final s = AppStore.I;
    final r = s.peek(day, k);
    final st = r['s'] as String?;
    final extras = <String>[
      if (st == 'prayed' && r['t'] != null) 'at ${r['t']}',
      if (r['j'] == true) 'jamaat',
      if (r['sun'] == true) 'sunnah',
    ];
    return ListTile(
      leading: IconButton(
        icon: Icon(statusIcon(st), color: statusColor(context, st), size: 28),
        onPressed: () => st == null ? s.setPrayerStatus(day, k, 'prayed') : showPrayerSheet(context, day, k),
      ),
      title: Text(prayerNames[k]!, style: const TextStyle(fontSize: 16)),
      subtitle: extras.isEmpty ? null : Text(extras.join(' · '), style: muted(context)),
      trailing: Text(DateFormat.jm().format(time), style: const TextStyle(fontSize: 15)),
      onTap: () => showPrayerSheet(context, day, k),
    );
  }
}

class _Stat extends StatelessWidget {
  final String v, label;
  const _Stat(this.v, this.label);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(v, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.primary)),
          Text(label, textAlign: TextAlign.center, style: muted(context)),
        ]),
      );
}

class _PlusMinus extends StatelessWidget {
  final VoidCallback onMinus, onPlus;
  const _PlusMinus({required this.onMinus, required this.onPlus});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: onMinus),
        IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: onPlus),
      ]);
}

class _WeekGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = AppStore.I;
    final days = [for (var i = 6; i >= 0; i--) DateTime.now().subtract(Duration(days: i))];
    return Column(children: [
      for (final k in prayerKeys)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            SizedBox(width: 64, child: Text(prayerNames[k]!, style: TextStyle(fontSize: 12, color: Pal.of(context).muted))),
            for (final d in days)
              Expanded(
                child: Container(
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: statusColor(context, s.peek(d, k)['s'] as String?).withValues(
                        alpha: s.peek(d, k)['s'] == null ? 0.25 : 0.9),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
          ]),
        ),
      Row(children: [
        const SizedBox(width: 64),
        for (final d in days)
          Expanded(child: Center(child: Text(DateFormat('E').format(d).substring(0, 1), style: muted(context)))),
      ]),
    ]);
  }
}
