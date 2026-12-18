import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'backup.dart';
import 'location.dart';
import 'notify.dart';
import 'quran_data.dart';
import 'screens/adhkar.dart';
import 'screens/books.dart';
import 'screens/quran.dart';
import 'screens/planner.dart';
import 'screens/salah.dart';
import 'screens/today.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';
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
        title: 'Sukoon',
        debugShowCheckedModeBanner: false,
        scrollBehavior: const AppleScroll(),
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
    await applyWidgetActions();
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
      applyWidgetActions().then((_) => syncWidgets());
      phaseController.refresh();
      Backup.autoIfDue();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void go(int i) {
    if (i == 5) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdhkarScreen(initial: 2)));
      return;
    }
    setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      TodayScreen(onOpenTab: go),
      const BooksScreen(),
      const SalahScreen(),
      const QuranScreen(),
      const PlannerScreen(),
    ];
    final p = Pal.of(context);
    final mq = MediaQuery.of(context);
    // Pages draw under the floating frosted tab bar; their safe area grows so FABs and lists clear it.
    final inner = mq.copyWith(
      padding: mq.padding.copyWith(bottom: mq.padding.bottom + 84),
      viewPadding: mq.viewPadding.copyWith(bottom: mq.viewPadding.bottom + 84),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (p.isLight ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Scaffold(
        body: Stack(children: [
          MediaQuery(data: inner, child: IndexedStack(index: _tab, children: pages)),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FrostedTabBar(
              index: _tab,
              onTap: go,
              items: const [
                (CupertinoIcons.sun_max, CupertinoIcons.sun_max_fill, 'Today'),
                (CupertinoIcons.book, CupertinoIcons.book_fill, 'Books'),
                (Icons.mosque_outlined, Icons.mosque, 'Salah'),
                (CupertinoIcons.moon_stars, CupertinoIcons.moon_stars_fill, 'Quran'),
                (CupertinoIcons.checkmark_circle, CupertinoIcons.checkmark_circle_fill, 'Tasks'),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
