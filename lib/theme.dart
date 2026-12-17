// Time-of-day theming: bright by day, purple in the evening, dark at night.
// Phases follow the user's prayer times.
import 'dart:async';

import 'package:flutter/material.dart';

import 'store.dart';

enum Phase { day, evening, night }

class Pal extends ThemeExtension<Pal> {
  final Phase phase;
  final Color bg, surface, surfaceHi, primary, accent, text, muted, faint, good, warn, bad;
  final List<Color> sky; // header gradient, top -> bottom
  const Pal({
    required this.phase,
    required this.bg,
    required this.surface,
    required this.surfaceHi,
    required this.primary,
    required this.accent,
    required this.text,
    required this.muted,
    required this.faint,
    required this.good,
    required this.warn,
    required this.bad,
    required this.sky,
  });

  bool get isLight => phase == Phase.day;

  static Pal of(BuildContext c) => Theme.of(c).extension<Pal>() ?? night;

  @override
  Pal copyWith() => this;

  @override
  Pal lerp(ThemeExtension<Pal>? other, double t) {
    if (other is! Pal) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return Pal(
      phase: t < 0.5 ? phase : other.phase,
      bg: l(bg, other.bg),
      surface: l(surface, other.surface),
      surfaceHi: l(surfaceHi, other.surfaceHi),
      primary: l(primary, other.primary),
      accent: l(accent, other.accent),
      text: l(text, other.text),
      muted: l(muted, other.muted),
      faint: l(faint, other.faint),
      good: l(good, other.good),
      warn: l(warn, other.warn),
      bad: l(bad, other.bad),
      sky: [for (var i = 0; i < 3; i++) l(sky[i], other.sky[i])],
    );
  }

  static const day = Pal(
    phase: Phase.day,
    bg: Color(0xFFF5F2EA),
    surface: Color(0xFFFFFFFF),
    surfaceHi: Color(0xFFEDF3EE),
    primary: Color(0xFF0A8C6C),
    accent: Color(0xFFD99A00),
    text: Color(0xFF1B1F1C),
    muted: Color(0xFF6A716C),
    faint: Color(0xFFD9DDD8),
    good: Color(0xFF0FA37A),
    warn: Color(0xFFD08A00),
    bad: Color(0xFFD9534F),
    sky: [Color(0xFF8FD3F4), Color(0xFFCDEBF7), Color(0xFFFFF1CC)],
  );

  static const evening = Pal(
    phase: Phase.evening,
    bg: Color(0xFF1C1233),
    surface: Color(0xFF2A1C48),
    surfaceHi: Color(0xFF392862),
    primary: Color(0xFFD7B4FF),
    accent: Color(0xFFFFB570),
    text: Color(0xFFF4EEFF),
    muted: Color(0xFFB7A6D8),
    faint: Color(0xFF4A3874),
    good: Color(0xFF7FE3C0),
    warn: Color(0xFFFFC46B),
    bad: Color(0xFFFF8A9A),
    sky: [Color(0xFF2E1A5E), Color(0xFF8A3F8F), Color(0xFFFF9466)],
  );

  static const night = Pal(
    phase: Phase.night,
    bg: Color(0xFF07090D),
    surface: Color(0xFF11151C),
    surfaceHi: Color(0xFF1A212B),
    primary: Color(0xFF4FD1A5),
    accent: Color(0xFF8DB3FF),
    text: Color(0xFFE7EBF0),
    muted: Color(0xFF8792A2),
    faint: Color(0xFF232B36),
    good: Color(0xFF4FD1A5),
    warn: Color(0xFFE6B450),
    bad: Color(0xFFEF6B6B),
    sky: [Color(0xFF05070F), Color(0xFF0C1330), Color(0xFF1B2A55)],
  );

  static Pal forPhase(Phase p) => switch (p) {
        Phase.day => day,
        Phase.evening => evening,
        Phase.night => night,
      };
}

/// Works out the current phase from today's prayer times.
Phase autoPhase([DateTime? at]) {
  final now = at ?? DateTime.now();
  final t = AppStore.I.timesFor(now);
  final dayStart = t['sunrise'];
  final eveStart = t['maghrib'].subtract(const Duration(minutes: 75));
  final nightStart = t['isha'].add(const Duration(minutes: 60));
  if (now.isBefore(dayStart)) return Phase.night;
  if (now.isBefore(eveStart)) return Phase.day;
  if (now.isBefore(nightStart)) return Phase.evening;
  return Phase.night;
}

class PhaseController extends ValueNotifier<Phase> {
  PhaseController() : super(Phase.night) {
    refresh();
    _t = Timer.periodic(const Duration(minutes: 1), (_) => refresh());
    AppStore.I.addListener(refresh);
  }
  Timer? _t;

  void refresh() {
    final mode = AppStore.I.settings['themeMode'] as String? ?? 'auto';
    value = switch (mode) {
      'day' => Phase.day,
      'evening' => Phase.evening,
      'night' => Phase.night,
      _ => autoPhase(),
    };
  }

  @override
  void dispose() {
    _t?.cancel();
    AppStore.I.removeListener(refresh);
    super.dispose();
  }
}

final phaseController = PhaseController();

ThemeData buildTheme(Pal p) {
  final b = p.isLight ? Brightness.light : Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: p.primary, brightness: b).copyWith(
    primary: p.primary,
    secondary: p.accent,
    surface: p.surface,
    onSurface: p.text,
    surfaceContainerHighest: p.surfaceHi,
    outlineVariant: p.faint,
  );
  final base = ThemeData(useMaterial3: true, brightness: b, colorScheme: scheme, scaffoldBackgroundColor: p.bg);
  return base.copyWith(
    extensions: [p],
    textTheme: base.textTheme.apply(bodyColor: p.text, displayColor: p.text),
    cardTheme: CardTheme(
      color: p.surface,
      elevation: p.isLight ? 0.5 : 0,
      shadowColor: Colors.black26,
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    appBarTheme: AppBarTheme(
        backgroundColor: p.bg, foregroundColor: p.text, elevation: 0, scrolledUnderElevation: 0, centerTitle: false),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      indicatorColor: p.primary.withValues(alpha: 0.18),
      height: 66,
      labelTextStyle: WidgetStatePropertyAll(TextStyle(fontSize: 12, color: p.muted)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      showDragHandle: true,
    ),
    dialogTheme: DialogTheme(backgroundColor: p.surface),
    listTileTheme: ListTileThemeData(iconColor: p.muted, textColor: p.text),
    dividerTheme: DividerThemeData(color: p.faint, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surfaceHi,
      hintStyle: TextStyle(color: p.muted),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.surfaceHi,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: p.text, contentTextStyle: TextStyle(color: p.bg)),
  );
}

TextStyle muted(BuildContext c) => TextStyle(color: Pal.of(c).muted, fontSize: 13);
