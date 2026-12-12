// ignore: deprecated_member_use
import 'dart:math' as math;

// ignore: deprecated_member_use
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'harbor_arena.dart' show cargoColor;

/// Decorative open flatbeds based on the visible extent of each live wagon.
/// They do not replace Core's wagon geometry, capacity, access or hit areas.
class PremiumWagonDeckPainter extends CustomPainter {
  const PremiumWagonDeckPainter(this.decks, {required this.isometric});
  final List<Rect> decks;
  final bool isometric;
  @override
  void paint(Canvas c, Size size) {
    final p = Paint()..isAntiAlias = true;
    for (final deck in decks) {
      if (deck.isEmpty) continue;
      final radius = Radius.circular(math.min(4.0, deck.shortestSide * .12));
      final shape = RRect.fromRectAndRadius(deck, radius);
      final rail = Paint()
        ..color = const Color(0xFF485A5D)
        ..strokeWidth = .8;
      final sleeper = Paint()
        ..color = const Color(0xFF94734D)
        ..strokeWidth = 1.1;
      final horizontal = deck.width >= deck.height;
      final extent = horizontal ? deck.width : deck.height;
      final stride = (deck.shortestSide * .3).clamp(2.5, 8.0).toDouble();
      for (double along = stride / 2; along < extent; along += stride) {
        c.drawLine(
          horizontal
              ? Offset(deck.left + along, deck.top - 2)
              : Offset(deck.left - 2, deck.top + along),
          horizontal
              ? Offset(deck.left + along, deck.bottom + 2)
              : Offset(deck.right + 2, deck.top + along),
          sleeper,
        );
      }
      if (horizontal) {
        c.drawLine(
          deck.topLeft - const Offset(0, 1),
          deck.topRight - const Offset(0, 1),
          rail,
        );
        c.drawLine(
          deck.bottomLeft + const Offset(0, 1),
          deck.bottomRight + const Offset(0, 1),
          rail,
        );
      } else {
        c.drawLine(
          deck.topLeft - const Offset(1, 0),
          deck.bottomLeft - const Offset(1, 0),
          rail,
        );
        c.drawLine(
          deck.topRight + const Offset(1, 0),
          deck.bottomRight + const Offset(1, 0),
          rail,
        );
      }
      if (isometric)
        c.drawRRect(
          shape.shift(const Offset(1.5, 2.5)),
          p..color = const Color(0x55304750),
        );
      c.drawRRect(
        shape,
        p
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF9BA9A9), Color(0xFF667C82)],
          ).createShader(deck),
      );
      p.shader = null;
      c.drawRRect(
        shape,
        p
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xFF344B51),
      );
      p.style = PaintingStyle.fill;
      if (deck.width >= 18 && deck.height >= 10) {
        final wheelRadius = math.min(2.0, deck.shortestSide * .08);
        for (final x in [
          deck.left + deck.width * .2,
          deck.right - deck.width * .2,
        ]) {
          c.drawCircle(
            Offset(x, deck.bottom - wheelRadius),
            wheelRadius,
            p..color = const Color(0xFF233944),
          );
        }
      }
      c.drawLine(
        deck.topLeft + const Offset(2, 2),
        deck.topRight + const Offset(-2, 2),
        p
          ..color = const Color(0xFFE1C387)
          ..strokeWidth = 1.3,
      );
      c.drawLine(
        deck.bottomLeft + const Offset(2, -2),
        deck.bottomRight + const Offset(-2, -2),
        p
          ..color = const Color(0xFFD5B780)
          ..strokeWidth = 1.3,
      );
    }
  }

  @override
  bool shouldRepaint(PremiumWagonDeckPainter oldDelegate) =>
      oldDelegate.isometric != isometric ||
      !listEqualsRects(oldDelegate.decks, decks);
}

bool listEqualsRects(List<Rect> a, List<Rect> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Scalable original vector hull. The capacity controls decorative hull size;
/// the cargo list supplies the deck inventory. This is not a slot simulation.
class PremiumCargoShipArt extends StatelessWidget {
  const PremiumCargoShipArt({
    required this.cargo,
    required this.capacity,
    this.acceptanceColor,
    this.topDown = false,
    super.key,
  });
  final List<CargoContainer> cargo;
  final int capacity;
  final EntityId? acceptanceColor;
  final bool topDown;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: 240,
        height: 150,
        child: CustomPaint(
          painter: _PremiumHullPainter(
            cargo,
            capacity,
            cargoColor(acceptanceColor),
            topDown,
          ),
        ),
      ),
    ),
  );
}

class _PremiumHullPainter extends CustomPainter {
  const _PremiumHullPainter(
    this.cargo,
    this.capacity,
    this.color,
    this.topDown,
  );
  final List<CargoContainer> cargo;
  final int capacity;
  final Color color;
  final bool topDown;

  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    c.save();
    c.scale(size.width / 240, size.height / 150);
    final width = capacity <= 4
        ? 166.0
        : capacity <= 8
        ? 202.0
        : 228.0;
    final left = (240 - width) / 2;
    final right = left + width;
    final top = topDown ? 30.0 : 38.0;
    final bottom = topDown ? 120.0 : 103.0;
    final mid = (top + bottom) / 2;
    final p = Paint()..isAntiAlias = true;
    final hull = Path()
      ..moveTo(left + 10, top)
      ..lineTo(right - 36, top)
      ..quadraticBezierTo(right - 9, top + 8, right, mid)
      ..quadraticBezierTo(right - 9, bottom - 8, right - 36, bottom)
      ..lineTo(left + 10, bottom)
      ..quadraticBezierTo(left, bottom, left, bottom - 11)
      ..lineTo(left, top + 11)
      ..quadraticBezierTo(left, top, left + 10, top)
      ..close();
    c.drawOval(
      Rect.fromLTRB(left - 2, bottom - 12, right + 3, bottom + 19),
      p..color = const Color(0x66324D63),
    );
    if (!topDown) {
      final side = hull.shift(const Offset(0, 15));
      c.drawPath(
        side,
        p
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color, Color.lerp(color, const Color(0xFF102D42), .72)!],
          ).createShader(side.getBounds()),
      );
      p.shader = null;
      c.drawPath(
        side,
        p
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFF16374A),
      );
      p.style = PaintingStyle.fill;
    }
    c.drawPath(
      hull,
      p
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(color, Colors.white, .48)!, color],
        ).createShader(hull.getBounds()),
    );
    p.shader = null;
    c.drawPath(
      hull,
      p
        ..style = PaintingStyle.stroke
        ..color = const Color(0xFFFFF3DA)
        ..strokeWidth = 3,
    );
    p.style = PaintingStyle.fill;
    c.save();
    c.clipPath(hull);
    final deck = Rect.fromLTRB(left + 39, top + 7, right - 26, bottom - 7);
    c.drawRRect(
      RRect.fromRectAndRadius(deck, const Radius.circular(5)),
      p..color = const Color(0xFF536D75),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(deck.deflate(2), const Radius.circular(4)),
      p..color = const Color(0xFFB8B49E),
    );
    for (double x = deck.left + 7; x < deck.right; x += 12) {
      c.drawLine(
        Offset(x, deck.top + 2),
        Offset(x, deck.bottom - 2),
        p
          ..color = const Color(0x447D7766)
          ..strokeWidth = 1,
      );
    }
    // Exact inventory, arranged only for display. No simulated loading slots.
    final columns = math.max(
      1,
      math.sqrt(math.max(1, cargo.length) * deck.width / deck.height).ceil(),
    );
    final rows = math.max(1, (cargo.length / columns).ceil());
    final cellW = deck.width / columns, cellH = deck.height / rows;
    for (var i = 0; i < cargo.length; i++) {
      final box = Rect.fromLTWH(
        deck.left + i % columns * cellW + 1,
        deck.top + i ~/ columns * cellH + 1,
        math.max(.2, (cellW - 2) * (cargo[i].capacityUnits > 1 ? 1.0 : .77)),
        math.max(.2, cellH - 2),
      );
      final shade = cargoColor(cargo[i].properties.colorId);
      final rr = RRect.fromRectAndRadius(
        box,
        Radius.circular(math.min(3.0, box.shortestSide / 4)),
      );
      c.drawRRect(
        rr,
        p
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(shade, Colors.white, .28)!,
              shade,
              Color.lerp(shade, Colors.black, .29)!,
            ],
          ).createShader(box),
      );
      p.shader = null;
      c.drawRRect(
        rr,
        p
          ..style = PaintingStyle.stroke
          ..strokeWidth = .9
          ..color = const Color(0xAA183344),
      );
      p.style = PaintingStyle.fill;
    }
    final bridge = Rect.fromLTRB(left + 6, top + 9, left + 34, bottom - 9);
    c.drawRRect(
      RRect.fromRectAndRadius(
        bridge.shift(const Offset(2, 3)),
        const Radius.circular(5),
      ),
      p..color = const Color(0xFF465D69),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(bridge, const Radius.circular(5)),
      p..color = const Color(0xFFFBF3DF),
    );
    for (var i = 0; i < 3; i++) {
      final y = bridge.top + 4 + i * (bridge.height - 8) / 3;
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            bridge.right - 11,
            y,
            7,
            math.max(2.0, (bridge.height - 8) / 3 - 3),
          ),
          const Radius.circular(2),
        ),
        p..color = const Color(0xFF24728B),
      );
    }
    c.restore();
    // Maritime marker at the bow, kept separate from matching and capacity.
    c.drawCircle(
      Offset(right - 15, mid),
      3,
      p..color = const Color(0xFFE9DBB8),
    );
    c.restore();
  }

  @override
  bool shouldRepaint(_PremiumHullPainter oldDelegate) =>
      oldDelegate.cargo != cargo ||
      oldDelegate.capacity != capacity ||
      oldDelegate.color != color ||
      oldDelegate.topDown != topDown;
}

/// Static, resolution-independent modern quay. Drawn inside authored usable
/// regions by DenseArenaCanvas; all lines and edge markings are decorative.
class PremiumQuayPainter extends CustomPainter {
  const PremiumQuayPainter();
  @override
  void paint(Canvas c, Size s) {
    if (s.isEmpty) return;
    final bounds = Offset.zero & s;
    final p = Paint()..isAntiAlias = true;
    c.drawRect(
      bounds,
      p
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE4D4BD), Color(0xFFB8A58E)],
        ).createShader(bounds),
    );
    p.shader = null;
    for (double x = 16; x < s.width; x += 24) {
      c.drawLine(
        Offset(x, 0),
        Offset(x, s.height),
        p
          ..color = const Color(0x28786653)
          ..strokeWidth = .6,
      );
    }
    for (double y = 16; y < s.height; y += 24) {
      c.drawLine(
        Offset(0, y),
        Offset(s.width, y),
        p
          ..color = const Color(0x28786653)
          ..strokeWidth = .6,
      );
    }
    if (s.width > 12 && s.height > 12) {
      final rim = RRect.fromRectAndRadius(
        bounds.deflate(2),
        const Radius.circular(5),
      );
      c.drawRRect(
        rim,
        p
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = const Color(0xFFF0C35A),
      );
      c.drawRRect(
        RRect.fromRectAndRadius(bounds.deflate(5), const Radius.circular(3)),
        p
          ..strokeWidth = 1.5
          ..color = const Color(0xFFD6BC7B),
      );
      p.style = PaintingStyle.fill;
    }
  }

  @override
  bool shouldRepaint(PremiumQuayPainter oldDelegate) => false;
}
