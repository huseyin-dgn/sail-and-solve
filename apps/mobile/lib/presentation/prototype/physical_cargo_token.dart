// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../development/arena_layout.dart';
import 'harbor_arena.dart' show cargoColor;
import 'prototype_l10n.dart';

/// One exact projected polygon, shared by paint and pointer clipping. The
/// bounding rectangle is only the Flutter layout box, never a legal hit area.
class PhysicalCargoClipper extends CustomClipper<Path> {
  const PhysicalCargoClipper(this.placement);
  final ArenaPlacement placement;

  @override
  Path getClip(Size size) => Path()
    ..addPolygon([
      for (final p in placement.physicalFootprint!.vertices)
        Offset(
          (p.x - placement.x) * size.width / placement.width,
          (p.y - placement.y) * size.height / placement.height,
        ),
    ], true);

  @override
  bool shouldReclip(PhysicalCargoClipper oldClipper) =>
      oldClipper.placement != placement;
}

/// Premium shaded cargo within the exact physical polygon. All selection and
/// legality remain in HarborSession. No apparent side face creates a hit area.
class PhysicalCargoToken extends StatelessWidget {
  const PhysicalCargoToken({
    required this.cargo,
    required this.placement,
    required this.onTap,
    this.blocked = false,
    this.selected = false,
    this.linked = false,
    this.delay = 0,
    this.pending = false,
    this.showWeight = false,
    this.colorMasked = false,
    this.isometric = false,
    this.labelAngle = 0,
    super.key,
  });
  final CargoContainer cargo;
  final ArenaPlacement placement;
  final VoidCallback onTap;
  final bool blocked, selected, linked, pending, showWeight, colorMasked;
  final int delay;
  final bool isometric;
  final double labelAngle;

  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context);
    final color = colorMasked
        ? const Color(0xFF7B8792)
        : cargoColor(cargo.properties.colorId);
    final colorLabel = colorMasked
        ? (p.tr ? 'Rengi gizli yük' : 'Mystery cargo')
        : p.color(cargo.properties.colorId);
    final clipper = PhysicalCargoClipper(placement);
    final label = [
      if (colorMasked) '?',
      if (!colorMasked &&
          cargo.properties.colorId?.value.startsWith(
                'physical-advanced-v1/raw-',
              ) ==
              true)
        'R',
      if (linked) 'L',
      if (pending) '…' else if (delay > 0) 'T$delay',
      if (showWeight) '${cargo.weight}',
      if (placement.layer > 0) '↑${placement.layer + 1}',
      if (blocked) '×',
    ].join(' ');
    return ClipPath(
      clipper: clipper,
      child: Semantics(
        button: true,
        selected: selected,
        label:
            '${colorLabel} ${cargo.capacityUnits}'
            '${blocked ? ' · ${p.t('blocked')}' : ''}'
            '${pending ? ' · ${p.t('futurePending')}' : ''}',
        child: GestureDetector(
          key: ValueKey('arena-${cargo.id.value}'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: CustomPaint(
            painter: _PhysicalCargoPainter(
              clipper,
              blocked || pending
                  ? Color.lerp(color, Colors.black, .26)!
                  : color,
              selected,
              isometric,
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(.7),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Transform.rotate(
                    angle: -labelAngle,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 7,
                        shadows: [Shadow(color: Colors.black, blurRadius: 1)],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PhysicalCargoPainter extends CustomPainter {
  const _PhysicalCargoPainter(
    this.clipper,
    this.color,
    this.selected,
    this.isometric,
  );
  final PhysicalCargoClipper clipper;
  final Color color;
  final bool selected, isometric;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final path = clipper.getClip(size);
    final rect = Offset.zero & size;
    final light = Color.lerp(color, Colors.white, .33)!;
    final dark = Color.lerp(color, const Color(0xFF14293B), .48)!;
    final p = Paint()..isAntiAlias = true;
    canvas.save();
    canvas.clipPath(path);
    canvas.drawPath(
      path,
      p
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [light, color, dark],
          stops: const [0, .55, 1],
        ).createShader(rect),
    );
    p.shader = null;
    final short = size.shortestSide;
    final bevel = short * (isometric ? .20 : .10);
    // Raised rim and corrugated roof remain entirely inside the footprint.
    canvas.drawPath(
      path,
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = bevel
        ..color = dark,
    );
    canvas.drawPath(
      path.shift(Offset(-bevel * .45, -bevel * .45)),
      p
        ..strokeWidth = bevel * .55
        ..color = light,
    );
    p.style = PaintingStyle.fill;
    final horizontal = size.width >= size.height;
    final extent = horizontal ? size.width : size.height;
    final step = (short * .24).clamp(1.5, 8.0).toDouble();
    for (double a = step; a < extent - step; a += step) {
      final from = horizontal ? Offset(a, 0) : Offset(0, a);
      final to = horizontal ? Offset(a, size.height) : Offset(size.width, a);
      canvas.drawLine(
        from,
        to,
        p
          ..color = dark.withValues(alpha: .55)
          ..strokeWidth = .7,
      );
      final shift = horizontal ? const Offset(.8, 0) : const Offset(0, .8);
      canvas.drawLine(
        from + shift,
        to + shift,
        p
          ..color = light.withValues(alpha: .65)
          ..strokeWidth = .5,
      );
    }
    canvas.restore();
    canvas.drawPath(
      path,
      p
        ..color = selected ? const Color(0xFFFFE2A0) : const Color(0xCC203540)
        ..strokeWidth = selected ? 1.5 : .65
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_PhysicalCargoPainter oldDelegate) =>
      oldDelegate.clipper.placement != clipper.placement ||
      oldDelegate.color != color ||
      oldDelegate.selected != selected ||
      oldDelegate.isometric != isometric;
}
