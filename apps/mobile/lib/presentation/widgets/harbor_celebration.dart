import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'harbor_approved_art.dart';
import 'harbor_final_art.dart';

/// One finite entrance; motion preferences also suppress the decorative burst.
class HarborCelebration extends StatelessWidget {
  const HarborCelebration({
    required this.child,
    this.emphasis = false,
    super.key,
  });
  final Widget child;
  final bool emphasis;
  @override
  Widget build(BuildContext context) {
    final reduced =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduced ? 1 : 0, end: 1),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 620),
      curve: Curves.easeOutCubic,
      child: RepaintBoundary(child: child),
      builder: (context, value, child) => Stack(
        alignment: Alignment.center,
        children: [
          if (emphasis && !reduced)
            Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: _Burst(value))),
            ),
          Opacity(
            opacity: value,
            child: Transform.scale(scale: .84 + .16 * value, child: child),
          ),
        ],
      ),
    );
  }
}

class HarborCompletionEmblem extends StatelessWidget {
  const HarborCompletionEmblem({this.voyage = false, super.key});
  final bool voyage;
  @override
  Widget build(BuildContext context) => HarborCelebration(
    emphasis: true,
    child: FinalArtEmblem(
      kind: voyage ? FinalEmblemKind.anchor : FinalEmblemKind.trophy,
    ),
  );
}

class _Burst extends CustomPainter {
  const _Burst(this.progress);
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    if (progress >= 1) return;
    final paint = Paint()
      ..color = HarborFinalPalette.gold.withValues(alpha: (1 - progress) * .8);
    for (var i = 0; i < 16; i++) {
      final angle = i * math.pi / 8;
      final radius = (24 + 80 * progress);
      final point =
          size.center(Offset.zero) +
          Offset(math.cos(angle), math.sin(angle)) * radius;
      canvas.drawCircle(point, 2 + i % 3, paint);
    }
  }

  @override
  bool shouldRepaint(_Burst oldDelegate) => oldDelegate.progress != progress;
}
