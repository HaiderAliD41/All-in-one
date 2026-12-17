import 'package:flutter/material.dart';

import 'backup.dart';
import 'location.dart';
import 'notify.dart';
import 'quran_data.dart';
import 'screens/books.dart';
import 'screens/quran.dart';
import 'screens/planner.dart';
import 'screens/salah.dart';
import 'screens/today.dart';
import 'store.dart';
import 'theme.dart';
import 'widget_sync.dart';
import 'package:home_widget/home_widget.dart';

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
    Quran.I.load();
    AppStore.I.addListener(scheduleWidgetSync);
    await syncWidgets();
    final first = tabForWidgetUri(await HomeWidget.initiallyLaunchedFromHomeWidget());
    if (first != null) go(first);
    HomeWidget.widgetClicked.listen((uri) {
      final t = tabForWidgetUri(uri);
      if (t != null && mounted) go(t);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      journalLock.value = true;
      AppStore.I.saveNow();
      syncWidgets();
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
      const BooksScreen(),
      const SalahScreen(),
      const QuranScreen(),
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
