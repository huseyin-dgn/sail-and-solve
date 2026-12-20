import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

Color gameplayCargoColor(EntityId? id, Color fallback) =>
    switch (id?.value.split('/').last) {
      'red' || 'coral' => const Color(0xFFF04440),
      'blue' => const Color(0xFF118BEE),
      'green' => const Color(0xFF25C645),
      'gold' || 'yellow' => const Color(0xFFFFD51E),
      'purple' || 'violet' || 'raw-red' => const Color(0xFFBA62CE),
      'raw-blue' => const Color(0xFF758CE5),
      'raw-gold' => const Color(0xFFD69D4D),
      _ => fallback,
    };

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
    this.fit = BoxFit.fill,
    super.key,
  });
  final CargoContainer cargo;
  final Color fallbackColor;
  final bool vertical;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => ToyCargoSprite(
    color: gameplayCargoColor(cargo.properties.colorId, fallbackColor),
    vertical: vertical,
    elongated: cargo.capacityUnits > 1,
    fit: fit,
  );
}

/// Shared markings on the roof, the ship's pennant and the practice deck.
/// Unknown and masked colors carry no destination mark.
IconData? freightMark(Color color) => switch (color.toARGB32()) {
  0xff118bee => Icons.diamond_rounded,
  0xfff04440 => Icons.circle,
  0xffffd51e => Icons.star_rounded,
  0xff25c645 => Icons.change_history_rounded,
  _ => null,
};

class FreightPennant extends StatelessWidget {
  const FreightPennant(this.color, {super.key});
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: Colors.white, width: 3),
      boxShadow: const [
        BoxShadow(offset: Offset(0, 4), color: Color(0xaa00203b)),
      ],
    ),
    child: Center(
      child: Icon(
        freightMark(color),
        size: 32,
        color: color.computeLuminance() > .5
            ? const Color(0xff6a4306)
            : Colors.white,
      ),
    ),
  );
}

/// Pressed steel ribs and reinforced corner castings. The lower lip stays
/// inside the footprint so two adjacent loads never cover each other.
class _SteelContainer extends CustomPainter {
  const _SteelContainer(this.color, this.vertical);
  final Color color;
  final bool vertical;
  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    final u = size.shortestSide / 100;
    c.save();
    c.scale(u);
    final w = size.width / u, h = size.height / u, roof = h - 17;
    Color tone(double t) => Color.lerp(
      color,
      t < 0 ? const Color(0xff001732) : Colors.white,
      t.abs(),
    )!;
    final paint = Paint();
    void plate(Rect rect, double radius, Color a, [Color? b]) {
      paint.color = a;
      paint.shader = b == null
          ? null
          : LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [a, b],
            ).createShader(rect);
      c.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(radius)),
        paint,
      );
    }

    final outer = Rect.fromLTRB(1, 1, w - 1, h - 1);
    plate(outer, 8, tone(-.60));
    plate(outer.deflate(2), 6, tone(-.16), tone(-.42));
    final lid = Rect.fromLTRB(2, 2, w - 2, roof);
    plate(lid, 6, tone(.66), tone(-.29));
    plate(lid.deflate(3), 4, tone(.24), color);
    plate(lid.deflate(9), 3, tone(-.34), tone(-.14));
    final length = vertical ? roof : w;
    final ribs = ((length - 20) / 12).round();
    final pitch = (length - 20) / ribs;
    for (var i = 0; i < ribs; i++) {
      final x = 10 + i * pitch;
      final face = vertical
          ? Rect.fromLTRB(11, x + 1, w - 11, x + pitch - 1)
          : Rect.fromLTRB(x + 1, 11, x + pitch - 1, roof - 11);
      plate(face, 2, tone(.48), tone(-.11));
      plate(face.translate(1.2, 1.6), 1.8, tone(.11), tone(-.09));
    }
    for (double x = 12; x < w - 10; x += 12) {
      plate(Rect.fromLTWH(x, roof + 2, 6, 10), 1, tone(-.08), tone(-.36));
    }
    for (final x in [3.0, w - 15]) {
      for (final y in [3.0, roof - 13, h - 15]) {
        plate(Rect.fromLTWH(x, y, 12, 11), 2, tone(.33), tone(-.32));
        plate(Rect.fromLTWH(x + 3, y + 3, 6, 5), 2, tone(-.70));
      }
    }
    plate(Rect.fromLTWH(20, roof + 3, 15, 7), 1, const Color(0xfffff5cd));
    for (double x = 23; x < 34; x += 3) {
      plate(Rect.fromLTWH(x, roof + 4, 1, 5), 0, const Color(0xff435367));
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_SteelContainer old) =>
      old.color != color || old.vertical != vertical;
}

class ToyCargoSprite extends StatelessWidget {
  const ToyCargoSprite({
    this.vertical = false,
    this.elongated = false,
    this.fit = BoxFit.fill,
    this.color = Colors.white,
    super.key,
  });
  final bool vertical, elongated;
  final BoxFit fit;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final mark = freightMark(color);
    final art = CustomPaint(
      painter: _SteelContainer(color, vertical),
      child: mark == null
          ? null
          : Align(
              alignment: const Alignment(-.57, -.48),
              child: FractionallySizedBox(
                widthFactor: .24,
                heightFactor: .24,
                child: FittedBox(
                  child: Icon(
                    mark,
                    color: color.computeLuminance() > .5
                        ? const Color(0xd6805104)
                        : const Color(0xeeffffff),
                    shadows: const [
                      Shadow(color: Color(0x80032239), offset: Offset(0, 1)),
                    ],
                  ),
                ),
              ),
            ),
    );
    if (fit == BoxFit.fill) return art;
    // Canonical one-cell/two-cell bounds match the real physical cargo size in
    // previews too; keep the long side aligned with the source.
    return FittedBox(
      fit: fit,
      child: SizedBox(
        width: elongated && !vertical ? 160 : 80,
        height: elongated && vertical ? 160 : 80,
        child: art,
      ),
    );
  }
}

/// Selection follows the exact same authored physical polygon as hit testing.
class CargoHullOutlinePainter extends CustomPainter {
  const CargoHullOutlinePainter(this.clipper);
  final CustomClipper<Path> clipper;
  @override
  void paint(Canvas canvas, Size size) {
    final hull = clipper.getClip(size);
    canvas.save();
    canvas.clipPath(hull);
    canvas.drawPath(
      hull,
      Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.shortestSide * .10
        ..color = const Color(0xFF124F72),
    );
    canvas.drawPath(
      hull,
      Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.shortestSide * .055
        ..color = const Color(0xFFFFED91),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(CargoHullOutlinePainter old) =>
      clipper.shouldReclip(old.clipper);
}

/// A small neutral specular edge is drawn after tint, retaining a white glint
/// instead of multiplying every highlight by the gameplay color.
class CargoRimLight extends CustomPainter {
  const CargoRimLight();
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint()
      ..isAntiAlias = true
      ..color = const Color(0x88FFFFFF)
      ..strokeWidth = size.shortestSide * .022
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width * .12, size.height * .045),
      Offset(size.width * .88, size.height * .045),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * .045, size.height * .14),
      Offset(size.width * .045, size.height * .59),
      paint..color = const Color(0x55FFFFFF),
    );
  }

  @override
  bool shouldRepaint(CargoRimLight oldDelegate) => false;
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
