// Premium, iOS-inspired building blocks used across the app.
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

/// Page with an iOS-style large title that collapses as you scroll.
class LargeTitlePage extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final List<Widget> children;
  final bool tabRoot; // leaves room for the floating tab bar
  const LargeTitlePage({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    required this.children,
    this.tabRoot = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return CustomScrollView(slivers: [
      SliverAppBar.large(
        title: Text(title),
        actions: [...?actions, const SizedBox(width: 6)],
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      if (subtitle != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(subtitle!, style: TextStyle(color: p.muted, fontSize: 15)),
          ),
        ),
      SliverPadding(
        padding: EdgeInsets.only(bottom: tabRoot ? 120 : 40),
        sliver: SliverList(delegate: SliverChildListDelegate(children)),
      ),
    ]);
  }
}

/// Inset grouped section (like iOS Settings).
class GroupSection extends StatelessWidget {
  final String? header;
  final String? footer;
  final List<Widget> children;
  const GroupSection({super.key, this.header, this.footer, required this.children});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      rows.add(children[i]);
      if (i < children.length - 1) {
        rows.add(Padding(
          padding: const EdgeInsets.only(left: 58),
          child: Divider(height: 0.5, thickness: 0.5, color: p.faint),
        ));
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (header != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(header!.toUpperCase(),
                style: TextStyle(fontSize: 12.5, letterSpacing: 0.6, color: p.muted, fontWeight: FontWeight.w500)),
          ),
        Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(22),
            boxShadow: p.isLight
                ? [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 18, offset: const Offset(0, 6))]
                : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: rows),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(footer!, style: TextStyle(fontSize: 13, color: p.muted, height: 1.35)),
          ),
      ]),
    );
  }
}

/// Coloured rounded-square icon, as in iOS Settings.
class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconBadge(this.icon, this.color, {super.key, this.size = 30});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.28),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(color, Colors.white, 0.15)!, color],
          ),
        ),
        child: Icon(icon, size: size * 0.6, color: Colors.white),
      );
}

/// Row inside a GroupSection.
class SettingsTile extends StatelessWidget {
  final IconData? icon;
  final Color? color;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final String? value;
  final VoidCallback? onTap;
  final bool chevron;
  final bool destructive;
  const SettingsTile({
    super.key,
    this.icon,
    this.color,
    required this.title,
    this.subtitle,
    this.trailing,
    this.value,
    this.onTap,
    this.chevron = true,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return InkWell(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
          child: Row(children: [
            if (icon != null) ...[IconBadge(icon!, color ?? p.primary), const SizedBox(width: 14)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 16, letterSpacing: -0.2, color: destructive ? p.bad : p.text, fontWeight: FontWeight.w500)),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!, style: TextStyle(fontSize: 13, color: p.muted, height: 1.3)),
                  ),
              ]),
            ),
            if (value != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(value!, style: TextStyle(fontSize: 15, color: p.muted)),
              ),
            if (trailing != null) Padding(padding: const EdgeInsets.only(left: 8), child: trailing!),
            if (trailing == null && chevron && onTap != null)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(CupertinoIcons.chevron_forward, size: 17, color: p.muted.withValues(alpha: 0.7)),
              ),
          ]),
        ),
      ),
    );
  }
}

/// iOS-style switch row.
class SwitchTile extends StatelessWidget {
  final IconData? icon;
  final Color? color;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const SwitchTile(
      {super.key, this.icon, this.color, required this.title, this.subtitle, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return SettingsTile(
      icon: icon,
      color: color,
      title: title,
      subtitle: subtitle,
      chevron: false,
      onTap: () => onChanged(!value),
      trailing: CupertinoSwitch(value: value, activeColor: p.good, onChanged: (v) {
        HapticFeedback.lightImpact();
        onChanged(v);
      }),
    );
  }
}

/// Small +/- stepper with a value in the middle.
class Stepper2 extends StatelessWidget {
  final String label;
  final VoidCallback onMinus, onPlus;
  const Stepper2({super.key, required this.label, required this.onMinus, required this.onPlus});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    Widget b(IconData i, VoidCallback f) => InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            HapticFeedback.selectionClick();
            f();
          },
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), child: Icon(i, size: 18, color: p.text)),
        );
    return Container(
      decoration: BoxDecoration(color: p.surfaceHi, borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        b(CupertinoIcons.minus, onMinus),
        Container(width: 0.5, height: 20, color: p.faint),
        if (label.isNotEmpty)
          Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text(label, style: TextStyle(fontSize: 14, color: p.text))),
        if (label.isNotEmpty) Container(width: 0.5, height: 20, color: p.faint),
        b(CupertinoIcons.plus, onPlus),
      ]),
    );
  }
}

/// Floating frosted-glass tab bar.
class FrostedTabBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  final List<(IconData, IconData, String)> items;
  const FrostedTabBar({super.key, required this.index, required this.onTap, required this.items});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
            child: Container(
              height: 70,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: p.surface.withValues(alpha: p.isLight ? 0.74 : 0.62),
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: (p.isLight ? Colors.black : Colors.white).withValues(alpha: 0.07), width: 0.8),
              ),
              child: Row(children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onTap(i);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                        decoration: BoxDecoration(
                          color: i == index ? p.primary.withValues(alpha: 0.16) : Colors.transparent,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(i == index ? items[i].$2 : items[i].$1, size: 23, color: i == index ? p.primary : p.muted),
                          const SizedBox(height: 3),
                          Text(items[i].$3,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: i == index ? FontWeight.w600 : FontWeight.w500,
                                  color: i == index ? p.primary : p.muted)),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bounce scrolling everywhere, no Android glow.
class AppleScroll extends MaterialScrollBehavior {
  const AppleScroll();
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;
}
