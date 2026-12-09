import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Static harbor dressing is isolated from cargo repaint and hit testing.
/// Nothing here represents cargo, a blocker, capacity or a destination.
class QuaysideEnvironment extends StatelessWidget {
  const QuaysideEnvironment({this.sideDocks = false, super.key});
  final bool sideDocks;
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, b) {
          final wide = b.maxWidth >= 900 && b.maxWidth > b.maxHeight * 1.15;
          if (sideDocks) {
            return const SizedBox.expand(
              child: CustomPaint(painter: _SideHarborDressing()),
            );
          }
          final edge = wide
              ? 240.0
              : b.maxHeight < 600
              ? 165.0
              : 205.0;
          return Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: edge,
                bottom: wide ? 0 : null,
                height: wide ? null : 20,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xFFAE9D85),
                    image: DecorationImage(
                      image: AssetImage('assets/art/quayside_hd_stone.webp'),
                      repeat: ImageRepeat.repeat,
                      fit: BoxFit.none,
                      scale: 1.2,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(painter: _HarborDressing(edge, wide)),
              ),
              if (wide) ...[
                Positioned(
                  left: 8,
                  top: edge - 150,
                  width: 142,
                  height: 158,
                  child: const Image(
                    image: AssetImage('assets/art/quayside_hd_crane.webp'),
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
                const Positioned(
                  right: 12,
                  bottom: 12,
                  width: 150,
                  height: 112,
                  child: Image(
                    image: AssetImage('assets/art/quayside_hd_props.webp'),
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
                const Positioned(
                  left: 12,
                  bottom: 12,
                  width: 108,
                  height: 82,
                  child: Image(
                    image: AssetImage('assets/art/quayside_hd_props.webp'),
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}

class _SideHarborDressing extends CustomPainter {
  const _SideHarborDressing();
  @override
  void paint(Canvas c, Size s) {
    // Decorative shore only. The active arena and berth hit areas stay in Flutter.
    final x = s.width - (s.width > 900 ? 324 : 150);
    final strip = Rect.fromLTWH(x, 0, 8, s.height);
    c.drawRect(
      strip,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFDECFB4), Color(0xFF79898A)],
        ).createShader(strip),
    );
    for (double y = 20; y < s.height; y += 45) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 4, y, 12, 6),
          const Radius.circular(3),
        ),
        Paint()..color = const Color(0xFFD5B780),
      );
    }
  }

  @override
  bool shouldRepaint(_SideHarborDressing oldDelegate) => false;
}

class _HarborDressing extends CustomPainter {
  const _HarborDressing(this.edge, this.wide);
  final double edge;
  final bool wide;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..isAntiAlias = true;
    c.drawRect(
      Rect.fromLTWH(0, edge, s.width, 10),
      p
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEEE0BF), Color(0xFF928574)],
        ).createShader(Rect.fromLTWH(0, edge, s.width, 10)),
    );
    p.shader = null;
    for (double x = 0; x < s.width; x += 32) {
      c.drawLine(
        Offset(x, edge + 1),
        Offset(x, edge + 9),
        p
          ..color = const Color(0xFF897D69)
          ..strokeWidth = 1,
      );
      if ((x / 32).round().isEven) {
        c.drawPath(
          Path()..addPolygon([
            Offset(x, edge),
            Offset(x + 12, edge),
            Offset(x + 6, edge + 7),
            Offset(x - 6, edge + 7),
          ], true),
          p..color = const Color(0xFFEAC057),
        );
      }
    }
    void bollard(double x, double y, double scale) {
      c.save();
      c.translate(x, y);
      c.scale(scale);
      c.drawOval(
        const Rect.fromLTWH(-10, 5, 29, 9),
        p..color = const Color(0x4439281C),
      );
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-9, 0, 22, 10),
          const Radius.circular(3),
        ),
        p..color = const Color(0xFFBEB29A),
      );
      c.drawRect(
        const Rect.fromLTWH(-4, -12, 12, 17),
        p..color = const Color(0xFF685F51),
      );
      c.drawOval(
        const Rect.fromLTWH(-7, -15, 18, 7),
        p..color = const Color(0xFFEEC460),
      );
      c.drawOval(
        const Rect.fromLTWH(-6, -15, 15, 3),
        p..color = const Color(0xFFFFDF87),
      );
      c.drawArc(
        const Rect.fromLTWH(-9, -5, 23, 12),
        0,
        math.pi * 1.8,
        false,
        p
          ..style = PaintingStyle.stroke
          ..color = const Color(0xFFC69453)
          ..strokeWidth = 2,
      );
      p.style = PaintingStyle.fill;
      c.restore();
    }

    for (final t in [.03, .35, .66, .97])
      bollard(s.width * t, edge + 3, wide ? 1.3 : .7);
    if (wide) {
      // Rails connect the yard to the harbor, without dividing the cargo field.
      for (final y in [s.height - 37, s.height - 22]) {
        c.drawLine(
          Offset(0, y + 2),
          Offset(s.width, y + 2),
          p
            ..color = const Color(0xFF746857)
            ..strokeWidth = 4,
        );
        c.drawLine(
          Offset(0, y),
          Offset(s.width, y),
          p
            ..color = const Color(0xFFCAC3AD)
            ..strokeWidth = 2,
        );
      }
      bollard(45, s.height - 62, 1.8);
      bollard(s.width - 50, s.height - 62, 1.8);
    }
  }

  @override
  bool shouldRepaint(_HarborDressing old) =>
      edge != old.edge || wide != old.wide;
}
