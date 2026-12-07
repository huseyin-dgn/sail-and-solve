import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

/// Shared opaque envelope: painting, focus outline and pointer clipping agree.
/// Local coordinates stay inside the authored physical placement rectangle.
Path quaysideCargoHull(Size s, {required bool vertical, bool long = true}) {
  // The transparent sprite roof narrows towards the back. Keep the painted
  // surface, focus outline and pointer clip in the same physical rectangle.
  final taper = vertical ? (long ? .22 : .075) : (long ? .065 : .105);
  final roof = vertical ? (long ? .40 : .29) : .30;
  final w = s.width;
  final h = s.height;
  return Path()..addPolygon([
    Offset(w * taper, 0),
    Offset(w * (1 - taper), 0),
    Offset(w, h * roof),
    Offset(w, h),
    Offset(0, h),
    Offset(0, h * roof),
  ], true);
}

/// Original independent raster sprites. Only known project color IDs map to
/// colored art; unknown or absent color remains neutral (no invented match).
String quaysideAssetColor(EntityId? id) => switch (id?.value) {
  'red' || 'physical-advanced-v1/red' => 'coral',
  'blue' || 'physical-advanced-v1/blue' => 'blue',
  'yellow' || 'gold' || 'physical-advanced-v1/gold' => 'gold',
  'green' => 'green',
  'teal' => 'teal',
  'white' || 'cream' => 'cream',
  _ => 'neutral',
};

String quaysideCargoAsset(CargoContainer cargo, {required bool vertical}) =>
    'assets/art/quayside_hd_cargo_${quaysideAssetColor(cargo.properties.colorId)}_'
    '${cargo.capacityUnits > 1 ? 'long' : 'small'}_${vertical ? 'y' : 'x'}.webp';

/// Art only. The placement and CargoContainer remain the sole authorities.
/// Fit to the authored envelope rather than changing geometry for the sprite.
class QuaysideCargoArt extends StatelessWidget {
  const QuaysideCargoArt({
    required this.cargo,
    required this.fallbackColor,
    this.vertical = false,
    super.key,
  });
  final CargoContainer cargo;
  final Color fallbackColor;
  final bool vertical;

  @override
  Widget build(BuildContext context) => Image.asset(
    quaysideCargoAsset(cargo, vertical: vertical),
    fit: BoxFit.fill,
    excludeFromSemantics: true,
    filterQuality: FilterQuality.medium,
    errorBuilder: (_, _, _) => CustomPaint(
      painter: QuaysideCargoPainter(color: fallbackColor, vertical: vertical),
    ),
  );
}

/// Resolution-independent fallback for unavailable raster assets.
/// No baked labels, inventories or matching rules.
class QuaysideCargoPainter extends CustomPainter {
  const QuaysideCargoPainter({required this.color, this.vertical = false});
  final Color color;
  final bool vertical;

  @override
  void paint(Canvas c, Size s) {
    if (s.isEmpty) return;
    final dx = s.width * (vertical ? .10 : .035);
    final dy = s.height * (vertical ? .075 : .12);
    final roof = s.height * (vertical ? .67 : .50);
    final w = s.width - dx;
    final paint = Paint()..isAntiAlias = true;
    Path polygon(List<Offset> points) => Path()..addPolygon(points, true);
    final top = polygon([
      Offset(dx, 0),
      Offset(s.width, 0),
      Offset(w, roof),
      Offset(0, roof + dy),
    ]);
    final front = polygon([
      Offset(0, roof + dy),
      Offset(w, roof),
      Offset(w, s.height),
      Offset(0, s.height),
    ]);
    final end = polygon([
      Offset(w, roof),
      Offset(s.width, 0),
      Offset(s.width, s.height - dy),
      Offset(w, s.height),
    ]);
    void face(Path path, List<Color> colors) {
      c.drawPath(
        path,
        paint
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ).createShader(Offset.zero & s),
      );
      paint.shader = null;
    }

    Color shade(double amount) => Color.lerp(
      color,
      amount > 0 ? Colors.white : const Color(0xFF102336),
      amount.abs(),
    )!;
    face(front, [shade(-.08), shade(-.31)]);
    face(end, [shade(-.30), shade(-.51)]);
    face(top, [shade(.23), shade(.02)]);

    // Real roof corrugations switch direction with the physical orientation.
    c.save();
    c.clipPath(top);
    final ribs = math.max(4, ((vertical ? roof : w) / 8).round());
    for (var i = 1; i < ribs; i++) {
      final t = i / ribs;
      final a = vertical
          ? Offset(dx * (1 - t), roof * t)
          : Offset(dx + w * t, 2);
      final b = vertical
          ? Offset(s.width - dx * t, roof * t)
          : Offset(w * t, roof + dy * (1 - t));
      c.drawLine(
        a,
        b,
        paint
          ..color = shade(-.18)
          ..strokeWidth = 2.1,
      );
      c.drawLine(
        a + const Offset(1, 0),
        b + const Offset(1, 0),
        paint
          ..color = shade(.40)
          ..strokeWidth = .8,
      );
    }
    c.restore();
    c.save();
    c.clipPath(front);
    for (double x = 5; x < w; x += 8) {
      c.drawLine(
        Offset(x, roof + 2),
        Offset(x, s.height - 2),
        paint
          ..color = shade(-.37)
          ..strokeWidth = 2,
      );
      c.drawLine(
        Offset(x + 1.3, roof + 2),
        Offset(x + 1.3, s.height - 2),
        paint
          ..color = shade(.14)
          ..strokeWidth = .8,
      );
    }
    c.restore();
    // Reinforced perimeter rails, sunlit seams and corner castings.
    for (final path in [top, front, end]) {
      c.drawPath(
        path,
        paint
          ..color = shade(-.44)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeJoin = StrokeJoin.round,
      );
      c.drawPath(
        path,
        paint
          ..color = shade(.32)
          ..strokeWidth = .6,
      );
    }
    paint.style = PaintingStyle.fill;
    if (vertical) {
      final door = Rect.fromLTRB(2, roof + dy + 2, w - 2, s.height - 2);
      c.drawRect(door, paint..color = shade(-.16));
      c.drawLine(
        door.topCenter,
        door.bottomCenter,
        paint
          ..color = shade(-.55)
          ..strokeWidth = 1.2,
      );
      for (final t in [.25, .75]) {
        final x = door.left + door.width * t;
        c.drawLine(
          Offset(x, door.top),
          Offset(x, door.bottom),
          paint
            ..color = const Color(0xFFB9C4BE)
            ..strokeWidth = 1.4,
        );
        c.drawLine(
          Offset(x - 2, door.center.dy),
          Offset(x + 2, door.center.dy),
          paint
            ..color = const Color(0xFFE8E9CC)
            ..strokeWidth = 1.5,
        );
      }
    }
    for (final p in [
      Offset(dx + 2, 3),
      Offset(s.width - 3, 3),
      Offset(3, roof + dy + 1),
      Offset(w - 2, roof + 2),
      Offset(3, s.height - 3),
      Offset(w - 2, s.height - 3),
    ]) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: p, width: 4, height: 3),
          const Radius.circular(.6),
        ),
        paint..color = shade(.4),
      );
      c.drawCircle(p, .65, paint..color = const Color(0xFF273E45));
    }
    c.drawRect(
      Rect.fromLTWH(w * .10, roof + dy + 4, math.min(8, w * .12), 2),
      paint..color = const Color(0xFFECDFBC),
    );
  }

  @override
  bool shouldRepaint(QuaysideCargoPainter old) =>
      old.color != color || old.vertical != vertical;
}
