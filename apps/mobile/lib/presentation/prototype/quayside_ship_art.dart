import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'harbor_arena.dart' show cargoColor;
import 'quayside_cargo_art.dart';

/// One camera/material language for the empty hull and the live deck inventory.
/// The deck is an illustration of loadedCargo, never a second slot authority.
class QuaysideShipArt extends StatelessWidget {
  const QuaysideShipArt({required this.cargo, this.color, super.key});
  final List<CargoContainer> cargo;
  final EntityId? color;
  @override
  Widget build(BuildContext context) {
    final columns = math.max(4, math.sqrt(cargo.length * 3).ceil());
    final rows = math.max(1, (cargo.length / columns).ceil());
    // The raster hold has no baked cargo. This grid is only an illustration
    // of the actual loadedCargo list, not a second capacity/balance model.
    final cellWidth = 137.0 / columns;
    final cellHeight = 36.0 / rows;
    final artColor = quaysideAssetColor(color);
    return IgnorePointer(
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 240,
          height: 156,
          child: Stack(
            children: [
              const Positioned.fill(child: CustomPaint(painter: _ShipWake())),
              Positioned.fill(
                child: Image.asset(
                  'assets/art/quayside_hd_boat_$artColor.webp',
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => CustomPaint(
                    painter: QuaysideShipPainter(cargoColor(color)),
                  ),
                ),
              ),
              for (var i = 0; i < cargo.length; i++)
                Positioned(
                  left: 78 + (i % columns) * cellWidth,
                  top: 58 + (i ~/ columns) * cellHeight,
                  width:
                      (cellWidth - 1) * (cargo[i].capacityUnits > 1 ? 1 : .75),
                  height: math.min(21, cellHeight + 4),
                  child: QuaysideCargoArt(
                    cargo: cargo[i],
                    fallbackColor: cargoColor(cargo[i].properties.colorId),
                  ),
                ),
              // The matching transparent foreground uses the same registered
              // dimensions as the hull. Loaded cargo is drawn between layers.
              Positioned.fill(
                child: Image.asset(
                  'assets/art/quayside_hd_boat_${artColor}_front.webp',
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) =>
                      const CustomPaint(painter: _ForeRail()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Subtle water contact under the independent hull; no extra hit target.
class _ShipWake extends CustomPainter {
  const _ShipWake();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 240, size.height / 156);
    canvas.drawOval(
      const Rect.fromLTWH(8, 91, 224, 46),
      Paint()
        ..color = const Color(0x66304A4A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(
        Rect.fromLTWH(2.0 + i * 2, 91.0 + i * 5, 236.0 - i * 4, 45),
        .1,
        2.9,
        false,
        Paint()
          ..color = const Color(0x99B8F3F5).withValues(alpha: .55 - i * .13)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShipWake oldDelegate) => false;
}

class QuaysideShipPainter extends CustomPainter {
  const QuaysideShipPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 240, size.height / 156);
    final p = Paint()..isAntiAlias = true;
    Path poly(List<Offset> vertices) => Path()..addPolygon(vertices, true);
    final hull = Path()
      ..moveTo(17, 71)
      ..quadraticBezierTo(5, 110, 43, 126)
      ..quadraticBezierTo(164, 148, 220, 103)
      ..lineTo(233, 66)
      ..quadraticBezierTo(143, 93, 17, 71)
      ..close();
    canvas.drawOval(
      const Rect.fromLTWH(10, 96, 223, 37),
      p
        ..color = const Color(0x44304A4A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    p.maskFilter = null;
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(
        Rect.fromLTWH(1.0 - i * 3, 85.0 + i * 7, 234.0 + i * 5, 43),
        .1,
        2.8,
        false,
        p
          ..color = const Color(0x6678D8E4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
    p.style = PaintingStyle.fill;
    canvas.drawPath(
      hull,
      p
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(color, Colors.white, .15)!,
            color,
            Color.lerp(color, const Color(0xFF16293B), .65)!,
          ],
        ).createShader(const Rect.fromLTWH(0, 60, 240, 78)),
    );
    p.shader = null;
    final deck = Path()
      ..moveTo(21, 66)
      ..quadraticBezierTo(111, 40, 226, 62)
      ..quadraticBezierTo(224, 108, 124, 114)
      ..quadraticBezierTo(24, 113, 21, 66)
      ..close();
    canvas.drawPath(deck, p..color = const Color(0xFF6D4E38));
    canvas.drawPath(
      deck,
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = const Color(0xFFF4E8CB),
    );
    p.style = PaintingStyle.fill;
    canvas.save();
    canvas.clipPath(deck);
    for (double y = 61; y < 116; y += 6) {
      canvas.drawLine(
        Offset(20, y),
        Offset(233, y),
        p
          ..color = const Color(0xFFC29762)
          ..strokeWidth = 4.5,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(79, 63, 119, 37),
        const Radius.circular(5),
      ),
      p..color = const Color(0xFF896B4A),
    );
    canvas.restore();
    final bow = Path()
      ..moveTo(25, 94)
      ..quadraticBezierTo(130, 133, 224, 87)
      ..lineTo(215, 111)
      ..quadraticBezierTo(140, 152, 43, 125)
      ..close();
    canvas.drawPath(
      bow,
      p
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color, Color.lerp(color, const Color(0xFF132B3A), .55)!],
        ).createShader(const Rect.fromLTWH(20, 90, 205, 49)),
    );
    p.shader = null;
    canvas.drawPath(
      Path()
        ..moveTo(25, 94)
        ..quadraticBezierTo(130, 133, 224, 87),
      p
        ..color = const Color(0xFFFFF3D5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    p.style = PaintingStyle.fill;
    // Raised wheelhouse and blue glass, left of the open cargo hold.
    canvas.drawPath(
      poly([
        const Offset(29, 45),
        const Offset(64, 39),
        const Offset(75, 81),
        const Offset(37, 91),
      ]),
      p..color = const Color(0xFFD8D9C9),
    );
    canvas.drawPath(
      poly([
        const Offset(25, 39),
        const Offset(63, 32),
        const Offset(66, 64),
        const Offset(29, 73),
      ]),
      p..color = const Color(0xFFFFF9E6),
    );
    canvas.drawPath(
      poly([
        const Offset(63, 32),
        const Offset(74, 40),
        const Offset(76, 69),
        const Offset(66, 64),
      ]),
      p..color = const Color(0xFFB9C5BC),
    );
    for (var i = 0; i < 3; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(30.0 + i * 11, 44.0 - i * 2, 8, 12),
          const Radius.circular(2),
        ),
        p..color = const Color(0xFF163C59),
      );
      canvas.drawLine(
        Offset(32.0 + i * 11, 46.0 - i * 2),
        Offset(32.0 + i * 11, 52.0 - i * 2),
        p
          ..color = const Color(0xFF83C5D7)
          ..strokeWidth = 1,
      );
    }
    canvas.drawPath(
      poly([
        const Offset(23, 38),
        const Offset(62, 30),
        const Offset(77, 37),
        const Offset(29, 47),
      ]),
      p..color = color,
    );
    canvas.drawLine(
      const Offset(48, 32),
      const Offset(48, 5),
      p
        ..color = const Color(0xFFF2EDCE)
        ..strokeWidth = 2,
    );
    canvas.drawLine(
      const Offset(34, 18),
      const Offset(64, 18),
      p..strokeWidth = 1.5,
    );
    canvas.drawPath(
      poly([const Offset(49, 6), const Offset(66, 10), const Offset(49, 15)]),
      p..color = color,
    );
    canvas.drawOval(
      const Rect.fromLTWH(52, 19, 9, 15),
      p..color = const Color(0xFFCCCAB7),
    );
    // Life ring and mooring rail stanchions.
    canvas.drawCircle(
      const Offset(189, 113),
      6,
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFFFF5DF),
    );
    canvas.drawLine(
      const Offset(185, 109),
      const Offset(193, 117),
      p
        ..strokeWidth = 2
        ..color = const Color(0xFFDC6A41),
    );
    for (double x = 83; x < 222; x += 23) {
      canvas.drawLine(
        Offset(x, 57),
        Offset(x, 65),
        p
          ..color = const Color(0xFFE3DAC4)
          ..strokeWidth = 1.5,
      );
    }
    canvas.drawLine(
      const Offset(82, 57),
      const Offset(221, 57),
      p..strokeWidth = 1,
    );
    // Wooden gangway shares the quay's vertical camera direction.
    p.style = PaintingStyle.fill;
    final ramp = poly([
      const Offset(111, 115),
      const Offset(145, 114),
      const Offset(153, 154),
      const Offset(104, 154),
    ]);
    canvas.drawPath(
      ramp.shift(const Offset(3, 2)),
      p..color = const Color(0x553B3025),
    );
    canvas.drawPath(ramp, p..color = const Color(0xFFB9874B));
    for (double y = 120; y < 153; y += 5) {
      canvas.drawLine(
        Offset(109, y),
        Offset(148, y),
        p
          ..color = const Color(0xFFE2B86F)
          ..strokeWidth = 2,
      );
    }
    canvas.drawLine(
      const Offset(110, 115),
      const Offset(103, 153),
      p
        ..color = const Color(0xFF70492C)
        ..strokeWidth = 2,
    );
    canvas.drawLine(const Offset(145, 115), const Offset(153, 153), p);
    canvas.restore();
  }

  @override
  bool shouldRepaint(QuaysideShipPainter old) => color != old.color;
}

class _ForeRail extends CustomPainter {
  const _ForeRail();
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 240, s.height / 156);
    c.drawPath(
      Path()
        ..moveTo(79, 111)
        ..quadraticBezierTo(167, 124, 217, 91),
      Paint()
        ..color = const Color(0xFFF4E8CB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    c.restore();
  }

  @override
  bool shouldRepaint(_ForeRail old) => false;
}
