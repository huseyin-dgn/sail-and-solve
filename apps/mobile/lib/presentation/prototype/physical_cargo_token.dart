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

/// Technical top-down presentation, intentionally not the final 2.5D art.
/// Tapping delegates to the same HarborSession selection/command path as the
/// legacy arena. There is no local movement, visibility or matching rule.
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
    super.key,
  });
  final CargoContainer cargo;
  final ArenaPlacement placement;
  final VoidCallback onTap;
  final bool blocked, selected, linked, pending, showWeight, colorMasked;
  final int delay;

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
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(.7),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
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
    );
  }
}

class _PhysicalCargoPainter extends CustomPainter {
  const _PhysicalCargoPainter(this.clipper, this.color, this.selected);
  final PhysicalCargoClipper clipper;
  final Color color;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final path = clipper.getClip(size);
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = selected ? Colors.white : const Color(0xB3203540)
        ..strokeWidth = selected ? 1.3 : .65
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_PhysicalCargoPainter oldDelegate) =>
      oldDelegate.clipper.placement != clipper.placement ||
      oldDelegate.color != color ||
      oldDelegate.selected != selected;
}
