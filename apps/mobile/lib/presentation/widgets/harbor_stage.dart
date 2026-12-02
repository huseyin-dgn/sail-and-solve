// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'dart:math' as math;

// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// A shared, bounded portrait canvas. Wide and landscape viewports never
/// stretch the game artwork edge to edge across a desktop monitor.
double harborStageWidth(BoxConstraints viewport) {
  if (viewport.maxWidth <= 600) {
    return viewport.maxWidth;
  }
  final preferred = viewport.maxHeight < 500
      ? 520.0
      : math.max(360.0, viewport.maxHeight * 9 / 16);
  return math.min(viewport.maxWidth, math.min(560.0, preferred));
}

class HarborStage extends StatelessWidget {
  const HarborStage({required this.child, this.calm = false, super.key});

  final Widget child;
  final bool calm;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFF073653),
    child: LayoutBuilder(
      builder: (context, viewport) => Center(
        child: SizedBox(
          key: const ValueKey('harbor-page-stage'),
          width: harborStageWidth(viewport),
          height: viewport.maxHeight,
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: Color(0xFF0099C7)),
                ExcludeSemantics(
                  child: Image.asset(
                    'assets/art/page_harbor.webp',
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
                // A translucent sea wash keeps live labels readable while
                // preserving the approved harbor art behind the controls.
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        const Color(0xFF007EA9).withValues(alpha: .06),
                        const Color(0xFFA8E7F0).withValues(alpha: calm ? .38 : .26),
                        const Color(0xFF79D6E6).withValues(alpha: calm ? .30 : .18),
                      ],
                      stops: const [0, .42, 1],
                    ),
                  ),
                ),
                child,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Decorative logo in page headers; actual page titles remain localized text.
class HarborPageLogo extends StatelessWidget {
  const HarborPageLogo({this.height = 74, super.key});
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Sail & Solve',
    image: true,
    child: ExcludeSemantics(
      child: Image.asset(
        'assets/art/brand.png',
        height: height,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      ),
    ),
  );
}
