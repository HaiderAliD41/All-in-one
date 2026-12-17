import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../events_src.dart';
import '../notify.dart';
import '../store.dart';
import '../widgets.dart';

class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppStore.I,
      builder: (context, _) {
        final s = AppStore.I;
        final now = DateTime.now();
        final list = s.events..sort((a, b) {
            final x = AppStore.nextOccurrence(a, now) ?? DateTime(9999);
            final y = AppStore.nextOccurrence(b, now) ?? DateTime(9999);
            return x.compareTo(y);
          });
        return Scaffold(
          appBar: AppBar(title: const Text('Events & birthdays')),
          floatingActionButton: FloatingActionButton.extended(
            icon: const Icon(Icons.add),
            label: const Text('Add'),
            onPressed: () => _add(context),
          ),
          body: ListView(padding: const EdgeInsets.only(bottom: 90), children: [
            SwitchListTile(
              title: const Text('Show phone calendar events'),
              subtitle: const Text('Reads events from your phone / Google Calendar', style: muted),
              value: s.settings['phoneCalendar'] == true,
              onChanged: (v) async {
                if (v && !await ensureCalendarPermission()) {
                  if (context.mounted) toast(context, 'Calendar permission not given');
                  return;
                }
                s.setSetting('phoneCalendar', v);
              },
            ),
            const SectionTitle('My events'),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 4),
                child: Text('Add birthdays, anniversaries and other dates. Yearly ones repeat automatically.', style: muted),
              ),
            for (final e in list)
              Card(
                child: ListTile(
                  leading: Icon(e['yearly'] == true ? Icons.cake_outlined : Icons.event_outlined),
                  title: Text(e['title'] as String),
                  subtitle: Text(_sub(e, now), style: muted),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () {
                      s.deleteEvent(e['id'] as String);
                      Notify.rescheduleAll();
                    },
                  ),
                ),
              ),
          ]),
        );
      },
    );
  }

  String _sub(Map e, DateTime now) {
    final n = AppStore.nextOccurrence(e, now);
    final d = DateTime(2000, (e['month'] as num).toInt(), (e['day'] as num).toInt());
    final base = e['yearly'] == true ? 'Every ${DateFormat('d MMMM').format(d)}' : DateFormat('d MMM yyyy').format(n ?? d);
    final rem = ((e['remind'] as List?) ?? []).map((x) => x == 0 ? 'same day' : x == 1 ? '1 day before' : '$x days before');
    return '$base${rem.isEmpty ? '' : ' · remind ${rem.join(', ')}'}';
  }

  Future<void> _add(BuildContext context) async {
    final title = TextEditingController();
    DateTime date = DateTime.now();
    bool yearly = true;
    final remind = <int>{1};
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF16181B),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(ctx).viewInsets.bottom + 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('New event', style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 12),
            TextField(controller: title, decoration: const InputDecoration(hintText: "e.g. Ammi's birthday")),
            const SizedBox(height: 12),
            ActionChip(
              avatar: const Icon(Icons.event, size: 18),
              label: Text(DateFormat('d MMMM yyyy').format(date)),
              onPressed: () async {
                final d = await showDatePicker(
                    context: ctx, firstDate: DateTime(1900), lastDate: DateTime(2100), initialDate: date);
                if (d != null) setS(() => date = d);
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Repeats every year'),
              value: yearly,
              onChanged: (v) => setS(() => yearly = v),
            ),
            const Text('Remind me', style: muted),
            Wrap(spacing: 8, children: [
              for (final d in [0, 1, 3, 7])
                FilterChip(
                  label: Text(d == 0 ? 'Same day' : '$d day${d > 1 ? 's' : ''} before'),
                  selected: remind.contains(d),
                  onSelected: (on) => setS(() => on ? remind.add(d) : remind.remove(d)),
                ),
            ]),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () {
                  if (title.text.trim().isEmpty) return;
                  AppStore.I.addEvent({
                    'title': title.text.trim(),
                    'month': date.month,
                    'day': date.day,
                    'year': date.year,
                    'yearly': yearly,
                    'remind': remind.toList()..sort(),
                  });
                  Notify.rescheduleAll();
                  Navigator.pop(ctx);
                },
                child: const Text('Save'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
