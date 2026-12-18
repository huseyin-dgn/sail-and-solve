// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../development/arena_layout.dart';
import 'harbor_arena.dart' show cargoColor;
import 'prototype_l10n.dart';
import 'quayside_cargo_art.dart';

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

/// Shared toy cargo within the exact physical polygon. All selection and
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
        : gameplayCargoColor(
            cargo.properties.colorId,
            cargoColor(cargo.properties.colorId),
          );
    final colorLabel = colorMasked
        ? (p.tr ? 'Rengi gizli yük' : 'Mystery cargo')
        : p.color(cargo.properties.colorId);
    final clipper = PhysicalCargoClipper(placement);
    final raw =
        !colorMasked &&
        cargo.properties.colorId?.value.startsWith(
              'physical-advanced-v1/raw-',
            ) ==
            true;
    final badges = <Widget>[
      if (colorMasked)
        const Text(
          '?',
          style: TextStyle(
            fontSize: 4,
            fontWeight: FontWeight.w900,
            color: Color(0xFF234966),
          ),
        ),
      if (linked) const Icon(Icons.link_rounded, size: 2.6),
      if (raw) const Icon(Icons.auto_fix_high_rounded, size: 2.5),
      if (pending || delay > 0)
        const Icon(Icons.hourglass_top_rounded, size: 2.5),
      if (showWeight)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.scale_rounded, size: 2.4),
            Text(
              '${cargo.weight}',
              style: const TextStyle(
                fontSize: 2.4,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
    ];
    return ClipPath(
      clipper: clipper,
      child: Semantics(
        button: true,
        selected: selected,
        excludeSemantics: true,
        onTap: onTap,
        label:
            '${colorLabel} ${cargo.capacityUnits}'
            '${showWeight ? ' · ${p.t('weight')} ${cargo.weight}' : ''}'
            '${linked ? ' · ${p.t('linkedGroup')}' : ''}'
            '${raw ? (p.tr ? ' · Ham yük' : ' · Raw cargo') : ''}'
            '${delay > 0 && !pending ? ' · ${p.t('futureDelay')} $delay' : ''}'
            '${placement.layer > 0 ? ' · ${p.tr ? 'Katman' : 'Layer'} ${placement.layer + 1}' : ''}'
            '${blocked ? ' · ${p.t('blocked')}' : ''}'
            '${pending ? ' · ${p.t('futurePending')}' : ''}',
        child: GestureDetector(
          key: ValueKey('arena-${cargo.id.value}'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: CustomPaint(
            foregroundPainter: selected
                ? CargoHullOutlinePainter(clipper)
                : null,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ToyCargoSprite(
                  color: color,
                  vertical: placement.height > placement.width,
                  elongated: cargo.capacityUnits > 1,
                ),
                if (badges.isNotEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(1.6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Transform.rotate(
                          angle: -labelAngle,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0xEBFFFFFF),
                              borderRadius: BorderRadius.circular(1.2),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: .6,
                                vertical: .3,
                              ),
                              child: IconTheme(
                                data: const IconThemeData(
                                  color: Color(0xFF234966),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: badges,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (blocked)
                  Positioned(
                    right: 1.5,
                    bottom: 1.2,
                    child: Transform.rotate(
                      angle: -labelAngle,
                      child: const Icon(
                        Icons.lock_rounded,
                        size: 3.2,
                        color: Color(0xFF244961),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
