// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../localization.dart';
import 'harbor_stage.dart';

/// Presentation-only palette. Do not change the legacy gameplay palette.
abstract final class PremiumPalette {
  static const background = Color(0xFF0B1C2B);
  static const panel = Color(0xFF142C3E);
  static const raised = Color(0xFF203C50);
  static const gold = Color(0xFFD5B780);
  static const line = Color(0xFF6D6453);
  static const text = Color(0xFFF1E8D8);
  static const muted = Color(0xFFB4C5CE);
}

abstract final class PremiumTheme {
  static bool active(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static ThemeData get data => ThemeData(
    useMaterial3: true,
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: PremiumPalette.gold,
          brightness: Brightness.dark,
        ).copyWith(
          primary: PremiumPalette.gold,
          onPrimary: PremiumPalette.background,
          secondary: PremiumPalette.gold,
          onSecondary: PremiumPalette.background,
          surface: PremiumPalette.panel,
          onSurface: PremiumPalette.text,
          onSurfaceVariant: PremiumPalette.muted,
          outline: PremiumPalette.line,
        ),
    scaffoldBackgroundColor: PremiumPalette.background,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: PremiumPalette.gold,
        foregroundColor: PremiumPalette.background,
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: PremiumPalette.text,
        backgroundColor: PremiumPalette.panel,
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        side: const BorderSide(color: PremiumPalette.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: PremiumPalette.gold,
        backgroundColor: PremiumPalette.panel,
        minimumSize: const Size(48, 48),
      ),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: PremiumPalette.gold,
      thumbColor: PremiumPalette.gold,
      inactiveTrackColor: PremiumPalette.raised,
      trackHeight: 4,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: PremiumPalette.background,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: PremiumPalette.line),
      ),
    ),
  );
}

class PremiumBrand extends StatelessWidget {
  const PremiumBrand({this.compact = false, super.key});
  final bool compact;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        Icons.anchor_rounded,
        color: PremiumPalette.gold,
        size: compact ? 22 : 42,
      ),
      const SizedBox(height: 6),
      Text(
        'Sail & Solve',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: PremiumPalette.text,
          fontSize: compact ? 19 : 36,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
    ],
  );
}

class PremiumPanel extends StatelessWidget {
  const PremiumPanel({
    required this.child,
    this.padding = 16,
    this.emblem,
    super.key,
  });
  final Widget child;
  final double padding;
  final IconData? emblem;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(padding),
    decoration: BoxDecoration(
      color: PremiumPalette.panel,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: PremiumPalette.line),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: emblem == null
          ? child
          : Column(
              children: [
                Icon(emblem, color: PremiumPalette.gold),
                const SizedBox(height: 12),
                child,
              ],
            ),
    ),
  );
}

/// Minimal settings and profile canvas; no artwork behind form fields.
class PremiumPage extends StatelessWidget {
  const PremiumPage({required this.child, this.back = true, super.key});
  final Widget child;
  final bool back;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PremiumPalette.background,
    body: LayoutBuilder(
      builder: (context, viewport) => Center(
        child: SizedBox(
          key: const ValueKey('harbor-page-stage'),
          width: harborStageWidth(viewport),
          height: viewport.maxHeight,
          child: SafeArea(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                if (back) ...[
                  Row(
                    children: [
                      IconButton(
                        tooltip: context.l10n.back,
                        onPressed: () => Navigator.maybePop(context),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      const Expanded(child: PremiumBrand(compact: true)),
                      const SizedBox(width: 48),
                    ],
                  ),
                  const SizedBox(height: 18),
                ],
                child,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Cinematic layout using the existing harbor illustration until final art is
/// available. All controls are live, scrollable widgets, not baked into art.
class PremiumLanding extends StatelessWidget {
  const PremiumLanding({
    required this.header,
    required this.controls,
    this.welcome = false,
    super.key,
  });
  final Widget header;
  final List<Widget> controls;
  final bool welcome;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PremiumPalette.background,
    body: LayoutBuilder(
      builder: (context, viewport) {
        final width = harborStageWidth(viewport);
        return Center(
          child: SizedBox(
            key: const ValueKey('harbor-portrait-stage'),
            width: width,
            height: viewport.maxHeight,
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: PremiumPalette.background),
                  Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: width,
                      height: width * 1.1,
                      child: const Image(
                        key: ValueKey('full-bleed-harbor-art'),
                        image: AssetImage('assets/art/landing_menu_hero.webp'),
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xAB0B1C2B),
                          Color(0x660B1C2B),
                          PremiumPalette.background,
                        ],
                        stops: [0, .30, .67],
                      ),
                    ),
                  ),
                  SafeArea(
                    child: SingleChildScrollView(
                      key: const ValueKey('harbor-landing-scroll'),
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (welcome)
                            Align(
                              alignment: Alignment.centerRight,
                              child: header,
                            )
                          else
                            header,
                          SizedBox(height: width * .09),
                          const PremiumBrand(),
                          SizedBox(height: width * .30),
                          ...controls,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class PremiumModeCard extends StatelessWidget {
  const PremiumModeCard({
    required this.title,
    required this.subtitle,
    required this.artwork,
    required this.onPressed,
    super.key,
  });
  final String title, subtitle, artwork;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.all(10),
      backgroundColor: PremiumPalette.panel.withValues(alpha: .94),
      side: const BorderSide(color: PremiumPalette.gold),
    ),
    onPressed: onPressed,
    child: LayoutBuilder(
      builder: (context, bounds) {
        final wide =
            bounds.maxWidth >= 255 &&
            MediaQuery.textScalerOf(context).scale(16) <= 20;
        final art = ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.asset(
            artwork,
            width: wide ? 92 : double.infinity,
            height: wide ? 90 : 104,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        );
        final copy = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: PremiumPalette.gold,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              subtitle,
              style: const TextStyle(
                color: PremiumPalette.muted,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        );
        return wide
            ? Row(
                children: [
                  art,
                  const SizedBox(width: 12),
                  Expanded(child: copy),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: PremiumPalette.gold,
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [art, const SizedBox(height: 10), copy],
              );
      },
    ),
  );
}
