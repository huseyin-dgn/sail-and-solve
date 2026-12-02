// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Decorative voyage illustration; these ports are not levels or unlocks.
/// Real chapter metadata and navigation remain in the owning screen.
class JourneyRouteArt extends StatelessWidget {
  const JourneyRouteArt({super.key});

  static const _ports = [
    Alignment(-.85, .86),
    Alignment(.85, .30),
    Alignment(-.85, -.28),
    Alignment(.85, -.84),
  ];

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AspectRatio(
      aspectRatio: .95,
      child: LayoutBuilder(builder: (context, bounds) => Stack(
        fit: StackFit.expand,
        children: [
          const CustomPaint(painter: _RouteLine()),
          for (var i = 0; i < _ports.length; i++)
            Align(
              alignment: _ports[i],
              child: Image.asset('assets/art/v6_port_${i + 1}.webp',
                width: bounds.maxWidth * .47,
                height: bounds.maxHeight * .31,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
            ),
        ],
      )),
    ),
  );
}

class _RouteLine extends CustomPainter {
  const _RouteLine();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()..moveTo(w * .25, h * .82)
      ..cubicTo(w * .98, h * .77, w * .91, h * .67, w * .76, h * .60)
      ..cubicTo(w * .14, h * .55, w * .04, h * .48, w * .24, h * .39)
      ..cubicTo(w * .90, h * .31, w * .94, h * .23, w * .76, h * .18);
    final stroke = Paint()
      ..color = const Color(0xFFFDF7E7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final metric in path.computeMetrics()) {
      for (double offset = 0; offset < metric.length; offset += 13) {
        canvas.drawPath(metric.extractPath(offset,
          (offset + 7).clamp(0.0, metric.length).toDouble()), stroke);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RouteLine oldDelegate) => false;
}
