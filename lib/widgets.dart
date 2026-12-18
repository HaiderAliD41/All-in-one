import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'notify.dart';
import 'parser.dart';
import 'prayer.dart';
import 'store.dart';
import 'theme.dart';

export 'theme.dart' show muted, Pal;


class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 14, 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontFamily: 'InterDisplay',
                      letterSpacing: -0.5,
                      fontSize: 22,
                      color: Pal.of(context).text,
                      fontWeight: FontWeight.w700))),
          if (trailing != null) trailing!,
        ]),
      );
}

void toast(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), duration: Duration(seconds: msg.length > 60 ? 6 : 2)));

String taskWhen(Map t, DateTime d) {
  final parts = <String>[];
  if (t['prayer'] != null) {
    final p = (t['prayer'] as String).split('_');
    final k = p[1] == 'zuhr' ? 'dhuhr' : p[1];
    parts.add('${p[0]} ${prayerNames[k] ?? p[1]}');
  } else if (t['time'] != null) {
    final x = (t['time'] as String).split(':');
    parts.add(DateFormat.jm().format(DateTime(2000, 1, 1, int.parse(x[0]), int.parse(x[1]))));
  }
  if (t['repeat'] != null) {
    final r = t['repeat'] as Map;
    if (r['kind'] == 'weekly' && r['days'] != null) {
      const n = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      parts.add((r['days'] as List).map((e) => n[(e as num).toInt()]).join(' '));
    } else {
      parts.add('${r['kind']}');
    }
  } else if (t['date'] != null) {
    final dt = parseDay(t['date']);
    final today = DateTime(d.year, d.month, d.day);
    if (dt.isBefore(today)) {
      parts.add('overdue · ${DateFormat('d MMM').format(dt)}');
    } else if (dayKey(dt) != dayKey(today)) {
      parts.add(DateFormat('EEE d MMM').format(dt));
    }
  }
  return parts.join(' · ');
}

class TaskTile extends StatelessWidget {
  final Map<String, dynamic> task;
  final DateTime day;
  const TaskTile({super.key, required this.task, required this.day});

  @override
  Widget build(BuildContext context) {
    final s = AppStore.I;
    final p = Pal.of(context);
    final done = s.isDoneOn(task, day);
    final sub = taskWhen(task, day);
    final overdue = sub.startsWith('overdue');
    return ListTile(
      dense: true,
      leading: Checkbox(
        value: done,
        shape: const CircleBorder(),
        side: BorderSide(color: p.muted.withValues(alpha: 0.6), width: 1.6),
        activeColor: p.good,
        onChanged: (_) => s.toggleTaskDone(task['id'] as String, day),
      ),
      title: Text(task['title'] as String,
          style: TextStyle(
              decoration: done ? TextDecoration.lineThrough : null, color: done ? p.muted : p.text, fontSize: 15)),
      subtitle: sub.isEmpty ? null : Text(sub, style: TextStyle(color: overdue ? p.warn : p.muted, fontSize: 12)),
      trailing: task['repeat'] != null ? Icon(Icons.repeat, size: 16, color: p.muted) : null,
      onTap: () => showTaskEditor(context, task: task),
    );
  }
}

/// Text box that turns messy text into tasks, with a confirm step.
class QuickAdd extends StatefulWidget {
  const QuickAdd({super.key});
  @override
  State<QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends State<QuickAdd> {
  final _c = TextEditingController();

  Future<void> _submit() async {
    final text = _c.text.trim();
    if (text.isEmpty) return;
    final parsed = parseQuickAdd(text);
    if (parsed.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(parsed.length == 1 ? 'Add this task?' : 'Add ${parsed.length} tasks?'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(shrinkWrap: true, children: [
            for (final p in parsed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.check_circle_outline),
                title: Text(p.title),
                subtitle: Text(p.describe(), style: muted(context)),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
        ],
      ),
    );
    if (ok == true) {
      for (final p in parsed) {
        AppStore.I.addTask(p.toTask());
      }
      _c.clear();
      Notify.rescheduleAll();
      if (mounted) toast(context, parsed.length == 1 ? 'Task added' : '${parsed.length} tasks added');
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        child: TextField(
          controller: _c,
          minLines: 1,
          maxLines: 5,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            hintText: 'Type anything… "call Ali tomorrow after asr"',
            prefixIcon: const Icon(Icons.bolt, size: 20),
            suffixIcon: IconButton(icon: const Icon(Icons.send), onPressed: _submit),
          ),
        ),
      );
}

const _prayerLinks = [
  null, 'before_fajr', 'after_fajr', 'before_dhuhr', 'after_dhuhr', 'before_asr', 'after_asr',
  'before_maghrib', 'after_maghrib', 'before_isha', 'after_isha'
];

Future<void> showTaskEditor(BuildContext context, {Map<String, dynamic>? task}) async {
  final isNew = task == null;
  final t = Map<String, dynamic>.from(task ?? {'title': ''});
  final title = TextEditingController(text: t['title'] as String? ?? '');
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
      final rep = t['repeat'] as Map?;
      String repKind = rep == null ? 'none' : rep['kind'] as String;
      final days = rep?['days'] != null ? List<int>.from((rep!['days'] as List).map((e) => (e as num).toInt())) : <int>[];
      return Padding(
        padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(ctx).viewInsets.bottom + 18),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(isNew ? 'New task' : 'Edit task', style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 12),
            TextField(controller: title, decoration: const InputDecoration(hintText: 'Task')),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              ActionChip(
                avatar: const Icon(Icons.event, size: 18),
                label: Text(t['date'] != null ? DateFormat('EEE d MMM').format(parseDay(t['date'])) : 'No date'),
                onPressed: () async {
                  final d = await showDatePicker(
                      context: ctx,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                      initialDate: t['date'] != null ? parseDay(t['date']) : DateTime.now());
                  setS(() => t['date'] = d != null ? dayKey(d) : null);
                },
              ),
              ActionChip(
                avatar: const Icon(Icons.schedule, size: 18),
                label: Text(t['time'] as String? ?? 'No time'),
                onPressed: () async {
                  final tm = await showTimePicker(context: ctx, initialTime: TimeOfDay.now());
                  setS(() {
                    t['time'] = tm != null
                        ? '${tm.hour.toString().padLeft(2, '0')}:${tm.minute.toString().padLeft(2, '0')}'
                        : null;
                    if (tm != null) t['prayer'] = null;
                  });
                },
              ),
              if (t['date'] != null || t['time'] != null)
                ActionChip(
                    label: const Text('Clear date/time'),
                    onPressed: () => setS(() {
                          t['date'] = null;
                          t['time'] = null;
                        })),
            ]),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              value: t['prayer'] as String?,
              decoration: const InputDecoration(labelText: 'Link to prayer'),
              items: [
                for (final p in _prayerLinks)
                  DropdownMenuItem(
                      value: p,
                      child: Text(p == null
                          ? 'None'
                          : '${p.split('_')[0]} ${prayerNames[p.split('_')[1]]}')),
              ],
              onChanged: (v) => setS(() {
                t['prayer'] = v;
                if (v != null) t['time'] = null;
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: repKind,
              decoration: const InputDecoration(labelText: 'Repeat'),
              items: const [
                DropdownMenuItem(value: 'none', child: Text('Does not repeat')),
                DropdownMenuItem(value: 'daily', child: Text('Every day')),
                DropdownMenuItem(value: 'weekdays', child: Text('Weekdays (Mon–Fri)')),
                DropdownMenuItem(value: 'weekly', child: Text('Weekly on…')),
                DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
                DropdownMenuItem(value: 'yearly', child: Text('Yearly')),
              ],
              onChanged: (v) => setS(() {
                if (v == 'none') {
                  t['repeat'] = null;
                } else if (v == 'weekly') {
                  t['repeat'] = {'kind': 'weekly', 'days': days.isEmpty ? [DateTime.now().weekday] : days};
                } else {
                  t['repeat'] = {'kind': v};
                }
              }),
            ),
            if (repKind == 'weekly') ...[
              const SizedBox(height: 8),
              Wrap(spacing: 6, children: [
                for (var i = 1; i <= 7; i++)
                  FilterChip(
                    label: Text(['', 'M', 'T', 'W', 'T', 'F', 'S', 'S'][i]),
                    selected: days.contains(i),
                    onSelected: (on) => setS(() {
                      on ? days.add(i) : days.remove(i);
                      days.sort();
                      t['repeat'] = {'kind': 'weekly', 'days': days};
                    }),
                  ),
              ]),
            ],
            const SizedBox(height: 18),
            Row(children: [
              if (!isNew)
                TextButton.icon(
                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                  label: const Text('Delete', style: TextStyle(color: Colors.redAccent)),
                  onPressed: () {
                    AppStore.I.deleteTask(t['id'] as String);
                    Notify.rescheduleAll();
                    Navigator.pop(ctx);
                  },
                ),
              const Spacer(),
              FilledButton(
                onPressed: () {
                  if (title.text.trim().isEmpty) return;
                  t['title'] = title.text.trim();
                  if (isNew) {
                    AppStore.I.addTask(t);
                  } else {
                    AppStore.I.updateTask(t['id'] as String, t);
                  }
                  Notify.rescheduleAll();
                  Navigator.pop(ctx);
                },
                child: const Text('Save'),
              ),
            ]),
          ]),
        ),
      );
    }),
  );
}

/// Task row with swipe right = done, swipe left = delete (with undo).
class SwipeTask extends StatelessWidget {
  final Map<String, dynamic> task;
  final DateTime day;
  const SwipeTask({super.key, required this.task, required this.day});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final s = AppStore.I;
    final id = task['id'] as String;
    return Dismissible(
      key: ValueKey('$id-${dayKey(day)}-${s.isDoneOn(task, day)}'),
      background: Container(
        color: p.good.withValues(alpha: 0.85),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 20),
        child: const Icon(Icons.check, color: Colors.white),
      ),
      secondaryBackground: Container(
        color: p.bad.withValues(alpha: 0.85),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      confirmDismiss: (dir) async {
        if (dir == DismissDirection.startToEnd) {
          s.toggleTaskDone(id, day);
          return false; // stays in the list, shown as done
        }
        return true;
      },
      onDismissed: (_) {
        final copy = Map<String, dynamic>.from(task);
        s.deleteTask(id);
        Notify.rescheduleAll();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Deleted "${copy['title']}"'),
          action: SnackBarAction(label: 'Undo', onPressed: () {
            s.addTask(copy);
            Notify.rescheduleAll();
          }),
        ));
      },
      child: TaskTile(task: task, day: day),
    );
  }
}
