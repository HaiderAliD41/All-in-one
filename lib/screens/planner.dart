import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:local_auth/local_auth.dart';

import '../main.dart' show journalLock;
import '../books_data.dart';
import '../quran_data.dart';
import '../store.dart';
import '../widgets.dart';
import 'journal_export.dart';

class PlannerScreen extends StatelessWidget {
  const PlannerScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 70,
          title: Text('Planner', style: Theme.of(context).textTheme.displaySmall),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(52),
            child: Container(
              height: 40,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: Pal.of(context).surfaceHi, borderRadius: BorderRadius.circular(13)),
              child: TabBar(
                dividerHeight: 0,
                indicatorSize: TabBarIndicatorSize.tab,
                splashFactory: NoSplash.splashFactory,
                overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                indicator: BoxDecoration(
                  color: Pal.of(context).isLight ? Colors.white : Pal.of(context).faint,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 6, offset: const Offset(0, 2))],
                ),
                labelColor: Pal.of(context).text,
                unselectedLabelColor: Pal.of(context).muted,
                labelStyle: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 14),
                tabs: const [Tab(text: 'Tasks'), Tab(text: 'Journal')],
              ),
            ),
          ),
        ),
        body: const TabBarView(children: [TasksView(), JournalGate()]),
      ),
    );
  }
}

// ------------------------------------------------------------------ tasks
class TasksView extends StatelessWidget {
  const TasksView({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppStore.I,
      builder: (context, _) {
        final s = AppStore.I;
        final now = DateTime.now();
        final today = s.tasksForDay(now);
        final todayIds = today.map((t) => t['id']).toSet();
        final upcoming = <MapEntry<DateTime, Map<String, dynamic>>>[];
        for (var i = 1; i <= 7; i++) {
          final d = DateTime(now.year, now.month, now.day).add(Duration(days: i));
          for (final t in s.tasks) {
            if (t['repeat'] == null && AppStore.occursOn(t, d) && t['done'] != true) upcoming.add(MapEntry(d, t));
          }
        }
        final later = s.tasks
            .where((t) =>
                t['repeat'] == null &&
                t['done'] != true &&
                t['date'] != null &&
                parseDay(t['date']).isAfter(now.add(const Duration(days: 7))))
            .toList()
          ..sort((a, b) => (a['date'] as String).compareTo(b['date'] as String));
        final habits = s.tasks.where((t) => t['repeat'] != null).toList();
        final done = s.tasks
            .where((t) => t['repeat'] == null && t['done'] == true && !todayIds.contains(t['id']))
            .toList()
          ..sort((a, b) => ((b['doneAt'] as String?) ?? '').compareTo((a['doneAt'] as String?) ?? ''));

        return ListView(padding: EdgeInsets.only(bottom: 80 + MediaQuery.of(context).padding.bottom), children: [
          const SizedBox(height: 8),
          const QuickAdd(),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text('Tip: one task per line, or separate with ";". Try "gym every mon wed fri 6pm".', style: muted(context)),
          ),
          SectionTitle('Today · ${DateFormat('EEE d MMM').format(now)}',
              trailing: IconButton(icon: const Icon(Icons.add), onPressed: () => showTaskEditor(context))),
          if (today.isEmpty)
            Padding(padding: EdgeInsets.fromLTRB(20, 4, 20, 8), child: Text('All clear.', style: muted(context)))
          else
            Card(clipBehavior: Clip.antiAlias, child: Column(children: [for (final t in today) SwipeTask(task: t, day: now)])),
          if (upcoming.isNotEmpty) ...[
            const SectionTitle('Next 7 days'),
            Card(
                child: Column(children: [
              for (final e in upcoming) TaskTile(task: e.value, day: e.key),
            ])),
          ],
          if (later.isNotEmpty) ...[
            const SectionTitle('Later'),
            Card(child: Column(children: [for (final t in later) TaskTile(task: t, day: parseDay(t['date']))])),
          ],
          if (habits.isNotEmpty) ...[
            const SectionTitle('Repeating & habits'),
            Card(
                child: Column(children: [
              for (final t in habits)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.repeat, size: 20),
                  title: Text(t['title'] as String),
                  subtitle: Text('${taskWhen(t, now)} · done ${_last7(s, t)}/7 days', style: muted(context)),
                  onTap: () => showTaskEditor(context, task: t),
                ),
            ])),
          ],
          if (done.isNotEmpty) ...[
            const SectionTitle('Done'),
            Card(child: Column(children: [for (final t in done.take(15)) TaskTile(task: t, day: now)])),
          ],
        ]);
      },
    );
  }

  int _last7(AppStore s, Map t) {
    var n = 0;
    for (var i = 0; i < 7; i++) {
      final d = DateTime.now().subtract(Duration(days: i));
      if (s.isDoneOn(t, d)) n++;
    }
    return n;
  }
}

// ------------------------------------------------------------------ journal
class JournalGate extends StatelessWidget {
  const JournalGate({super.key});

  Future<void> _unlock(BuildContext context) async {
    final auth = LocalAuthentication();
    try {
      final supported = await auth.isDeviceSupported();
      if (!supported) {
        journalLock.value = false; // phone has no screen lock set
        return;
      }
      final ok = await auth.authenticate(
        localizedReason: 'Unlock your journal',
        options: const AuthenticationOptions(biometricOnly: false, stickyAuth: true),
      );
      if (ok) journalLock.value = false;
    } catch (e) {
      if (context.mounted) toast(context, 'Could not unlock: set a screen lock on your phone first');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: journalLock,
      builder: (context, locked, _) {
        if (!locked) return const JournalView();
        return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.lock_outline, size: 48, color: Pal.of(context).muted),
            const SizedBox(height: 12),
            const Text('Journal is locked'),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.fingerprint),
              label: const Text('Unlock'),
              onPressed: () => _unlock(context),
            ),
          ]),
        );
      },
    );
  }
}

class JournalView extends StatefulWidget {
  const JournalView({super.key});
  @override
  State<JournalView> createState() => _JournalViewState();
}

class _JournalViewState extends State<JournalView> {
  DateTime _day = DateTime.now();
  final _c = TextEditingController();

  @override
  void initState() {
    super.initState();
    _c.text = AppStore.I.journalText(_day);
  }

  void _go(DateTime d) {
    AppStore.I.setJournal(_day, _c.text);
    setState(() {
      _day = d;
      _c.text = AppStore.I.journalText(d);
    });
  }

  @override
  void dispose() {
    AppStore.I.setJournal(_day, _c.text, notify: false);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStore.I;
    final isToday = dayKey(_day) == dayKey(DateTime.now());
    final entries = s.journal.keys.toList()..sort((a, b) => b.compareTo(a));
    return ListView(padding: EdgeInsets.only(bottom: 80 + MediaQuery.of(context).padding.bottom), children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(children: [
          IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => _go(_day.subtract(const Duration(days: 1)))),
          Expanded(
            child: InkWell(
              onTap: () async {
                final d = await showDatePicker(
                    context: context, firstDate: DateTime(2020), lastDate: DateTime.now(), initialDate: _day);
                if (d != null) _go(d);
              },
              child: Text(isToday ? 'Today' : DateFormat('EEE d MMM yyyy').format(_day),
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ),
          IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: isToday ? null : () => _go(_day.add(const Duration(days: 1)))),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: 'Export to PDF',
            onPressed: () {
              s.setJournal(_day, _c.text);
              exportJournalDialog(context);
            },
          ),
        ]),
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Text(daySummary(s, _day), style: muted(context)),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: TextField(
          controller: _c,
          minLines: 10,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          decoration: const InputDecoration(hintText: 'Write about your day…'),
          onChanged: (v) => s.setJournal(_day, v, notify: false),
        ),
      ),
      if (entries.isNotEmpty) ...[
        const SectionTitle('Past entries'),
        Card(
          child: Column(children: [
            for (final k in entries.take(30))
              ListTile(
                dense: true,
                title: Text(DateFormat('EEE d MMM yyyy').format(parseDay(k))),
                subtitle: Text((s.journal[k]['text'] as String).replaceAll('\n', ' '),
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: muted(context)),
                onTap: () => _go(parseDay(k)),
              ),
          ]),
        ),
      ],
    ]);
  }
}

/// One-line automatic summary for a day (prayers, tasks; Quran/books added in later stages).
String daySummary(AppStore s, DateTime d) {
  final prayed = s.prayedCount(d);
  final day = s.peekDay(d);
  final extras = [if (day['witr'] == true) 'Witr', if (day['tahajjud'] == true) 'Tahajjud'];
  final tasksDone = s.doneCountOn(d);
  final q = QuranProgress.pagesOn(d);
  final m = Books.minutesOn(d).round();
  return [
    'Salah $prayed/5${extras.isNotEmpty ? ' + ${extras.join(', ')}' : ''}',
    'Tasks done $tasksDone',
    if (q > 0) 'Quran $q pages',
    if (m > 0) 'Read $m min',
  ].join(' · ');
}
