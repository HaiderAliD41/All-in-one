import 'package:flutter/material.dart';

import 'backup.dart';
import 'location.dart';
import 'notify.dart';
import 'screens/placeholder.dart';
import 'screens/planner.dart';
import 'screens/salah.dart';
import 'screens/today.dart';
import 'store.dart';
import 'theme.dart';

final journalLock = ValueNotifier<bool>(true); // true = locked

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppStore.I.load();
  await Notify.init();
  runApp(const AllInOneApp());
}

class AllInOneApp extends StatelessWidget {
  const AllInOneApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Phase>(
      valueListenable: phaseController,
      builder: (context, phase, _) => MaterialApp(
        title: 'All-in-One',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Pal.forPhase(phase)),
        themeAnimationDuration: const Duration(milliseconds: 900),
        home: const Shell(),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _startup());
  }

  Future<void> _startup() async {
    if (AppStore.I.settings['firstRunDone'] != true) {
      await Notify.requestPermissions();
      await updateLocation(ask: true);
      AppStore.I.setSetting('firstRunDone', true);
    } else {
      await updateLocation(ask: false);
    }
    await Notify.rescheduleAll();
    await Backup.autoIfDue();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      journalLock.value = true;
      AppStore.I.saveNow();
      Notify.rescheduleAll();
      Backup.autoIfDue();
    } else if (state == AppLifecycleState.resumed) {
      phaseController.refresh();
      Backup.autoIfDue();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void go(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      TodayScreen(onOpenTab: go),
      const PlaceholderScreen(title: 'Books', stage: 'Stage 2',
          detail: 'EPUB reader, physical books, shelves, highlights, notes, bookmarks, dictionary, offline book search, reading goal and weekly summary.'),
      const SalahScreen(),
      const PlaceholderScreen(title: 'Quran', stage: 'Stage 3',
          detail: 'Full Arabic text, Urdu and English translations, downloadable tafsir from quran.com, recitation, juz/surah map, bookmarks, daily goal.'),
      const PlannerScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: go,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.wb_sunny_outlined), selectedIcon: Icon(Icons.wb_sunny), label: 'Today'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'Books'),
          NavigationDestination(icon: Icon(Icons.mosque_outlined), selectedIcon: Icon(Icons.mosque), label: 'Salah'),
          NavigationDestination(icon: Icon(Icons.auto_stories_outlined), selectedIcon: Icon(Icons.auto_stories), label: 'Quran'),
          NavigationDestination(icon: Icon(Icons.checklist_outlined), selectedIcon: Icon(Icons.checklist), label: 'Tasks'),
        ],
      ),
    );
  }
}
