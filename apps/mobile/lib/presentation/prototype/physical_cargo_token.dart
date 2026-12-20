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

  // Fit the artwork to the orthogonal axes, not their enclosing rectangle.
  // Transform only the paint. The outer ClipPath owns hit testing.
  Widget _body(Color color) {
    final f = placement.physicalFootprint!;
    final long = f.longAxis, side = f.sideAxis;
    final vertical = long.y.abs() > long.x.abs();
    final x = vertical ? side : long;
    final y = vertical ? long : side;
    final matrix = Matrix4.identity()
      ..setEntry(0, 0, x.x.abs() / placement.width)
      ..setEntry(1, 0, x.y * x.x.sign / placement.width)
      ..setEntry(0, 1, y.x * y.y.sign / placement.height)
      ..setEntry(1, 1, y.y.abs() / placement.height);
    return Transform(
      transform: matrix,
      alignment: Alignment.center,
      transformHitTests: false,
      child: ToyCargoSprite(
        color: color,
        vertical: vertical,
        elongated: cargo.capacityUnits > 1,
      ),
    );
  }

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
            color: Color(0xFFFFFFFF),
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
                _body(color),
                if (blocked) const ColoredBox(color: Color(0x48364a58)),
                if (placement.layer > 0)
                  Positioned(
                    top: .48,
                    right: .6,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xff103b58),
                        borderRadius: BorderRadius.circular(.55),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: .32,
                          vertical: .1,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.layers_rounded,
                              size: 1.95,
                              color: Color(0xffffd970),
                            ),
                            Text(
                              '${placement.layer + 1}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                fontSize: 2.05,
                                height: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (badges.isNotEmpty)
                  Align(
                    alignment: const Alignment(0, .29),
                    child: Padding(
                      padding: const EdgeInsets.all(.85),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Transform.rotate(
                          angle: -labelAngle,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0xE5092D49),
                              borderRadius: BorderRadius.circular(1.2),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: .45,
                                vertical: .3,
                              ),
                              child: IconTheme(
                                data: const IconThemeData(
                                  color: Color(0xFFFFFFFF),
                                ),
                                child: DefaultTextStyle.merge(
                                  style: const TextStyle(color: Colors.white),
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
                  ),
                if (blocked)
                  Positioned(
                    left: .7,
                    top: .3,
                    child: Transform.rotate(
                      angle: -labelAngle,
                      child: const Icon(
                        Icons.lock_rounded,
                        size: 3,
                        shadows: [
                          Shadow(
                            color: Colors.black,
                            offset: Offset(0, .18),
                            blurRadius: .2,
                          ),
                        ],
                        color: Color(0xFFFFFFFF),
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

/// Neutral exposed edges imply depth without leaking a hidden color or
/// introducing hit targets below the top container.
class StackEdges extends CustomPainter {
  const StackEdges(this.placement);
  final ArenaPlacement placement;
  @override
  void paint(Canvas canvas, Size size) {
    final diagonal = placement.physicalFootprint!.longAxis;
    final straight = diagonal.x == 0 || diagonal.y == 0;
    final path = straight
        ? (Path()..addRRect(
            RRect.fromRectAndRadius(
              (Offset.zero & size).deflate(.12),
              const Radius.circular(.72),
            ),
          ))
        : PhysicalCargoClipper(placement).getClip(size);
    final depth = placement.layer.clamp(0, 4);
    final paint = Paint();
    canvas.drawPath(
      path.shift(Offset(.32, .55 + depth * .82)),
      paint..color = const Color(0x55301f16),
    );
    for (var i = depth; i > 0; i--) {
      canvas.drawPath(
        path.shift(Offset(0, i * .82)),
        paint..color = const Color(0xff344456),
      );
      canvas.drawPath(
        path.shift(Offset(0, i * .82 - .24)),
        paint..color = const Color(0xff8ca6b5),
      );
      if (straight) {
        final line = size.height + i * .82 - .81;
        for (double x = .82; x < size.width - .5; x += 1.2) {
          canvas.drawRect(
            Rect.fromLTWH(x, line, .48, .42),
            paint..color = const Color(0xff4a6378),
          );
        }
        for (final x in [.48, size.width - 1.38]) {
          canvas.drawRect(
            Rect.fromLTWH(x, line, .87, .45),
            paint..color = const Color(0xffe8e2ce),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(StackEdges old) => old.placement != placement;
}
