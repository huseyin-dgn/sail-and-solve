// ignore: deprecated_member_use
import 'dart:math' as math;

// ignore: deprecated_member_use
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'quayside_cargo_art.dart';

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
        height: 172.5,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/art/gameplay_final/ship-v2.webp',
              fit: BoxFit.contain,
              cacheWidth: 586,
              excludeFromSemantics: true,
            ),
            if (acceptanceColor != null)
              Positioned(
                right: 18,
                top: 4,
                width: 48,
                height: 45,
                child: FreightPennant(
                  gameplayCargoColor(acceptanceColor, const Color(0xff7d90a2)),
                ),
              ),
            for (var i = 0; i < cargo.length; i++)
              Positioned(
                left: 88 + (i % 5) * 23.0,
                top: 63 - (i ~/ 5) * 16.0,
                width: 25,
                height: 20,
                child: QuaysideCargoArt(
                  cargo: cargo[i],
                  fallbackColor: const Color(0xFF94A9BB),
                  fit: BoxFit.contain,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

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
