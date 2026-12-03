// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Approved route artwork. Optional labels/access callbacks bind actual catalog
/// ports; the default remains a decorative preview without progression.
class JourneyRouteArt extends StatelessWidget {
  const JourneyRouteArt({
    this.portLabels,
    this.unlocked,
    this.onPort,
    super.key,
  });
  final List<String>? portLabels;
  final List<bool>? unlocked;
  final ValueChanged<int>? onPort;

  static const _ports = [
    Alignment(-.85, .86),
    Alignment(.85, .30),
    Alignment(-.85, -.28),
    Alignment(.85, -.84),
  ];

  @override
  Widget build(BuildContext context) => Semantics(
    excludeSemantics: portLabels == null,
    child: AspectRatio(
      aspectRatio: .95,
      child: LayoutBuilder(
        builder: (context, bounds) => Stack(
          fit: StackFit.expand,
          children: [
            const CustomPaint(painter: _RouteLine()),
            for (var i = 0; i < (portLabels?.length ?? _ports.length); i++)
              Align(
                alignment: _ports[i % _ports.length],
                child: Semantics(
                  label: portLabels?[i],
                  button: portLabels != null,
                  enabled: unlocked?[i] ?? false,
                  child: GestureDetector(
                    onTap: (unlocked?[i] ?? false)
                        ? () => onPort?.call(i)
                        : null,
                    child: Opacity(
                      opacity: unlocked == null || unlocked![i] ? 1 : .45,
                      child: Image.asset(
                        'assets/art/v6_port_${i % 4 + 1}.webp',
                        width: bounds.maxWidth * .47,
                        height: bounds.maxHeight * .31,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _RouteLine extends CustomPainter {
  const _RouteLine();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * .25, h * .82)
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
        canvas.drawPath(
          metric.extractPath(
            offset,
            (offset + 7).clamp(0.0, metric.length).toDouble(),
          ),
          stroke,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RouteLine oldDelegate) => false;
}
