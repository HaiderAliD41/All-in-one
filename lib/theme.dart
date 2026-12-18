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
    bg: Color(0xFFF2F2F7),
    surface: Color(0xFFFFFFFF),
    surfaceHi: Color(0xFFEFEFF4),
    primary: Color(0xFF0A8C6C),
    accent: Color(0xFFD99A00),
    text: Color(0xFF1D1D1F),
    muted: Color(0xFF86868B),
    faint: Color(0xFFE1E1E6),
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
    bg: Color(0xFF000000),
    surface: Color(0xFF1C1C1E),
    surfaceHi: Color(0xFF2C2C2E),
    primary: Color(0xFF4FD1A5),
    accent: Color(0xFF8DB3FF),
    text: Color(0xFFE7EBF0),
    muted: Color(0xFF8792A2),
    faint: Color(0xFF38383A),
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
    surfaceContainerHigh: p.surfaceHi,
    surfaceContainer: p.surface,
    surfaceContainerLow: p.surface,
    outlineVariant: p.faint,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.bg,
    fontFamily: 'Inter',
    splashFactory: NoSplash.splashFactory,
    highlightColor: p.text.withValues(alpha: 0.05),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
  );
  // Apple-style type scale: tight tracking on big text, Inter Display for titles.
  TextStyle d(TextStyle? s, double size, FontWeight w, double ls) =>
      (s ?? const TextStyle()).copyWith(fontFamily: 'InterDisplay', fontSize: size, fontWeight: w, letterSpacing: ls, height: 1.12);
  final t = base.textTheme;
  final text = t
      .copyWith(
        displayLarge: d(t.displayLarge, 52, FontWeight.w700, -1.6),
        displayMedium: d(t.displayMedium, 42, FontWeight.w700, -1.2),
        displaySmall: d(t.displaySmall, 34, FontWeight.w700, -0.9),
        headlineLarge: d(t.headlineLarge, 32, FontWeight.w700, -0.8),
        headlineMedium: d(t.headlineMedium, 28, FontWeight.w700, -0.6),
        headlineSmall: d(t.headlineSmall, 24, FontWeight.w600, -0.5),
        titleLarge: d(t.titleLarge, 21, FontWeight.w600, -0.4),
        titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.25, fontSize: 16.5),
        titleSmall: t.titleSmall?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.15),
        bodyLarge: t.bodyLarge?.copyWith(letterSpacing: -0.25, fontSize: 16.5, height: 1.4),
        bodyMedium: t.bodyMedium?.copyWith(letterSpacing: -0.15, fontSize: 15, height: 1.38),
        bodySmall: t.bodySmall?.copyWith(letterSpacing: -0.05),
        labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.15, fontSize: 15),
      )
      .apply(bodyColor: p.text, displayColor: p.text);
  final pill = RoundedRectangleBorder(borderRadius: BorderRadius.circular(18));
  return base.copyWith(
    extensions: [p],
    textTheme: text,
    cardTheme: CardTheme(
      color: p.surface,
      elevation: 0,
      shadowColor: Colors.transparent,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: p.isLight ? BorderSide(color: Colors.black.withValues(alpha: 0.035)) : BorderSide(color: Colors.white.withValues(alpha: 0.05)),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.bg,
      foregroundColor: p.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'InterDisplay', fontSize: 21, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: p.text),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      indicatorColor: p.primary.withValues(alpha: 0.18),
      height: 66,
      labelTextStyle: WidgetStatePropertyAll(TextStyle(fontSize: 12, color: p.muted)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(34))),
      showDragHandle: true,
      dragHandleColor: p.muted.withValues(alpha: 0.4),
      dragHandleSize: const Size(38, 5),
      clipBehavior: Clip.antiAlias,
    ),
    dialogTheme: DialogTheme(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      titleTextStyle: TextStyle(fontFamily: 'InterDisplay', fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: p.text),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 8,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: p.muted,
      textColor: p.text,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      titleTextStyle: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w500, letterSpacing: -0.2, color: p.text),
    ),
    dividerTheme: DividerThemeData(color: p.faint, space: 1, thickness: 0.6),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surfaceHi,
      hintStyle: TextStyle(color: p.muted),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: p.primary, width: 1.4)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: pill,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
        textStyle: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 15.5, letterSpacing: -0.2),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(shape: pill, elevation: 0)),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: pill, side: BorderSide(color: p.faint), padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: pill, textStyle: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, letterSpacing: -0.2)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: BorderSide(color: p.faint),
        selectedBackgroundColor: p.primary.withValues(alpha: 0.18),
        selectedForegroundColor: p.text,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.primary,
      foregroundColor: p.isLight ? Colors.white : p.bg,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.good : p.faint),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primary, linearTrackColor: p.faint),
    sliderTheme: SliderThemeData(activeTrackColor: p.primary, inactiveTrackColor: p.faint, thumbColor: Colors.white, trackHeight: 5),
    chipTheme: ChipThemeData(
      backgroundColor: p.surfaceHi,
      side: BorderSide.none,
      labelStyle: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w500, color: p.text, letterSpacing: -0.1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.text,
      contentTextStyle: TextStyle(fontFamily: 'Inter', color: p.bg, fontWeight: FontWeight.w500),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
    ),
  );
}

TextStyle muted(BuildContext c) => TextStyle(color: Pal.of(c).muted, fontSize: 13.5, letterSpacing: -0.1);
