import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../events_src.dart';
import '../notify.dart';
import '../store.dart';
import '../ui.dart';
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
          floatingActionButton: FloatingActionButton.extended(
            icon: const Icon(CupertinoIcons.add),
            label: const Text('Add'),
            onPressed: () => _add(context),
          ),
          body: LargeTitlePage(title: 'Events', tabRoot: false, children: [
            GroupSection(footer: 'Reads events from your phone and Google Calendar.', children: [
              SwitchTile(
                icon: CupertinoIcons.calendar,
                color: const Color(0xFFFF3B30),
                title: 'Phone calendar',
                value: s.settings['phoneCalendar'] == true,
                onChanged: (v) async {
                  if (v && !await ensureCalendarPermission()) {
                    if (context.mounted) toast(context, 'Calendar permission not given');
                    return;
                  }
                  s.setSetting('phoneCalendar', v);
                },
              ),
            ]),
            GroupSection(
              header: 'My events',
              footer: list.isEmpty ? 'Add birthdays, anniversaries and other dates. Yearly ones repeat automatically.' : null,
              children: [
                for (final e in list)
                  SettingsTile(
                    icon: e['yearly'] == true ? CupertinoIcons.gift_fill : CupertinoIcons.calendar_today,
                    color: e['yearly'] == true ? const Color(0xFFFF2D55) : const Color(0xFF5856D6),
                    title: e['title'] as String,
                    subtitle: _sub(e, now),
                    chevron: false,
                    trailing: IconButton(
                      icon: Icon(CupertinoIcons.trash, size: 20, color: Pal.of(context).bad),
                      onPressed: () {
                        s.deleteEvent(e['id'] as String);
                        Notify.rescheduleAll();
                      },
                    ),
                  ),
                if (list.isEmpty)
                  SettingsTile(
                    icon: CupertinoIcons.add,
                    color: const Color(0xFF34C759),
                    title: 'Add your first event',
                    onTap: () => _add(context),
                  ),
              ],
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
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(22, 4, 22, MediaQuery.of(ctx).viewInsets.bottom + 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('New event', style: Theme.of(ctx).textTheme.titleLarge),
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
            Text('Remind me', style: muted(context)),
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
