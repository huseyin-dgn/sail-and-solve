// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'components.dart';
import 'harbor_stage.dart';
import 'premium_ui.dart';

/// A dedicated scene for account forms and voyage pages. The foreground is
/// always live Flutter content; illustrations contain no controls or text.
class VoyagePage extends StatelessWidget {
  const VoyagePage({
    required this.child,
    this.background = 'assets/art/voyage_full_scene.webp',
    this.heroSpace = 0,
    this.logoHeight = 74,
    super.key,
  });

  final Widget child;
  final String background;

  /// Optional space to let the illustration breathe above a live form.
  final double heroSpace;
  final double logoHeight;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF073653),
    body: LayoutBuilder(
      builder: (context, viewport) => Center(
        child: SizedBox(
          key: const ValueKey('harbor-page-stage'),
          width: harborStageWidth(viewport),
          height: viewport.maxHeight,
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: Color(0xFF0094BD)),
                ExcludeSemantics(
                  child: Image.asset(
                    background,
                    key: const ValueKey('voyage-full-background'),
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
                SafeArea(
                  child: LayoutBuilder(
                    builder: (context, bounds) => ListView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.only(top: 8, bottom: 24),
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            children: [
                              const AppBackButton(),
                              Expanded(
                                child: HarborPageLogo(height: logoHeight),
                              ),
                              const SizedBox(width: 48),
                            ],
                          ),
                        ),
                        if (heroSpace > 0)
                          SizedBox(
                            height: (bounds.maxWidth / 393 * heroSpace)
                                .clamp(0.0, bounds.maxHeight * .15)
                                .toDouble(),
                          ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            bounds.maxWidth < 360 ? 12 : 18,
                            10,
                            bounds.maxWidth < 360 ? 12 : 18,
                            0,
                          ),
                          child: child,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class VoyageTitle extends StatelessWidget {
  const VoyageTitle(this.title, {required this.subtitle, super.key});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 28,
          fontWeight: FontWeight.w900,
          shadows: [
            Shadow(
              color: Color(0xAA064567),
              offset: Offset(0, 2),
              blurRadius: 4,
            ),
          ],
        ),
      ),
      const SizedBox(height: 6),
      Text(
        subtitle,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          shadows: [
            Shadow(
              color: Color(0xAA064567),
              offset: Offset(0, 1),
              blurRadius: 4,
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
    ],
  );
}

/// Raised cream panel with a maritime emblem instead of a plain website card.
class VoyagePanel extends StatelessWidget {
  const VoyagePanel({
    required this.child,
    this.emblem,
    this.padding = 18,
    super.key,
  });
  final Widget child;
  final IconData? emblem;
  final double padding;

  @override
  Widget build(BuildContext context) => PremiumTheme.active(context)
      ? PremiumPanel(padding: padding, emblem: emblem, child: child)
      : Stack(
          alignment: Alignment.topCenter,
          children: [
            Padding(
              padding: EdgeInsets.only(top: emblem == null ? 0 : 30),
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(
                  padding,
                  padding + (emblem == null ? 0 : 23),
                  padding,
                  padding,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.paper, AppColors.cream],
                  ),
                  borderRadius: BorderRadius.circular(27),
                  border: Border.all(
                    color: const Color(0xFFFFD675),
                    width: 2.5,
                  ),
                  boxShadow: const [
                    BoxShadow(color: Color(0xFFC29342), offset: Offset(0, 4)),
                    BoxShadow(
                      color: Color(0x66073456),
                      offset: Offset(0, 8),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Material(type: MaterialType.transparency, child: child),
              ),
            ),
            if (emblem != null)
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF127CC5), Color(0xFF073653)],
                  ),
                  border: Border.all(color: AppColors.sun, width: 3),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x66073456),
                      offset: Offset(0, 4),
                      blurRadius: 5,
                    ),
                  ],
                ),
                child: Icon(emblem, color: AppColors.paper, size: 28),
              ),
          ],
        );
}

/// Compact maritime section heading; text remains localized and scalable.
class VoyageSectionTitle extends StatelessWidget {
  const VoyageSectionTitle(this.title, {required this.icon, super.key});
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) => PremiumTheme.active(context)
      ? Row(
          children: [
            Icon(icon, color: PremiumPalette.gold, size: 21),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: PremiumPalette.gold,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        )
      : Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF148ECB), Color(0xFF075893)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFF80DEF4)),
            boxShadow: const [
              BoxShadow(color: Color(0x33073456), offset: Offset(0, 3)),
            ],
          ),
          child: Row(
            children: [
              Icon(icon, color: AppColors.paper, size: 21),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        );
}
