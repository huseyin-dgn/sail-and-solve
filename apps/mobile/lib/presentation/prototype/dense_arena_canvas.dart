import 'dart:math' as math;

// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/harbor_drag_controller.dart';
import '../../application/harbor_session.dart';
import '../../development/arena_layout.dart';
import 'cargo_balance_widgets.dart';
import 'future_move_widgets.dart';
import 'harbor_arena.dart' show cargoColor;
import 'harbor_cargo_draggable.dart';
import 'harbor_game_art.dart';
import 'linked_cargo_widgets.dart';
import 'prototype_l10n.dart';

Path cargoHull(Size size, double height) {
  final d = math.min(height, size.height * .35),
      bevel = math.min(10.0, size.width * .18);
  return Path()..addPolygon([
    Offset(0, d),
    Offset(bevel, 0),
    Offset(size.width, 0),
    Offset(size.width, size.height - d),
    Offset(size.width - bevel, size.height),
    Offset(0, size.height),
  ], true);
}

class CargoHullClipper extends CustomClipper<Path> {
  const CargoHullClipper(this.height);
  final double height;
  @override
  Path getClip(Size size) => cargoHull(size, height);
  @override
  bool shouldReclip(CargoHullClipper old) => old.height != height;
}

/// Normalized convex silhouettes sampled from the independent sprite alpha.
/// Rendering and gestures use the same silhouette. The Core still decides
/// whether a cargo is accessible; this clip never creates a game rule.
class Pro04CargoClipper extends CustomClipper<Path> {
  const Pro04CargoClipper({required this.long, required this.vertical});
  final bool long, vertical;
  @override
  Path getClip(Size size) {
    final points = switch ((long, vertical)) {
      (true, true) => const [Offset(.7314, .9938), Offset(.0108, .9525),
        Offset(.0108, .7694), Offset(.2702, .0062), Offset(.9908, .0475), Offset(.9908, .2306)],
      (true, false) => const [Offset(.9283, .9925), Offset(.0062, .8439),
        Offset(.0062, .5516), Offset(.0717, .01), Offset(.9938, .1586), Offset(.9938, .4508)],
      (false, true) => const [Offset(.828, .9938), Offset(.008, .9308),
        Offset(.008, .652), Offset(.172, .0062), Offset(.9919, .0692), Offset(.9919, .348)],
      (false, false) => const [Offset(.8818, .9933), Offset(.0062, .9044),
        Offset(.0062, .5897), Offset(.1182, .0063), Offset(.9938, .0952), Offset(.9938, .4099)],
    };
    return Path()..addPolygon([
      for (final p in points) Offset(p.dx * size.width, p.dy * size.height),
    ], true);
  }

  @override
  bool shouldReclip(Pro04CargoClipper old) =>
      old.long != long || old.vertical != vertical;
}

/// Independent sprite presentation, preserving the original gesture and Core model.
class DenseCargoVisual extends StatelessWidget {
  const DenseCargoVisual({
    required this.cargo,
    this.placement,
    this.blocked = false,
    this.highlight = false,
    this.showWeight = false,
    this.blockerCount = 0,
    this.blocksCount = 0,
    this.inspected = false,
    this.requiredBlocker = false,
    super.key,
  });
  final bool showWeight;
  final CargoContainer cargo;
  final ArenaPlacement? placement;
  final bool blocked, highlight, inspected, requiredBlocker;
  final int blockerCount, blocksCount;
  @override
  Widget build(BuildContext context) {
    final hull = Pro04CargoClipper(
      long: cargo.capacityUnits > 1,
      vertical: placement?.rotation.swapsAxes ?? false,
    );
    final p = PrototypeL10n(context);
    final outline = inspected
        ? const Color(0xFFF6F6E9)
        : requiredBlocker || highlight
        ? harborGold
        : null;
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        CustomPaint(painter: _CargoDepth(hull, placement?.layer ?? 0)),
        HarborArt(
          pro04CargoArtName(cargo, vertical: hull.vertical),
          fit: BoxFit.fill,
          tint: blocked ? const Color(0x240D2636) : null,
          fallback: CustomPaint(
            painter: DenseCargoPainter(cargoColor(cargo.properties.colorId),
              placement?.visualHeight.toDouble() ?? 12,
              placement?.rotation ?? CargoRotation.degrees0, blocked, highlight),
          ),
        ),
        if (outline != null)
          CustomPaint(painter: _CargoOutline(hull, outline)),
        if (showWeight) CargoWeightBadge(cargo: cargo),
        if (blocked || blocksCount > 0)
          Positioned(
            left: 5,
            bottom: 5,
            child: _LayerBadge(
              icon: blocked ? Icons.lock_rounded : Icons.layers_rounded,
              count: blocked ? blockerCount : blocksCount,
              label: blocked
                  ? '${p.t('blocked')} ($blockerCount)'
                  : p.tr ? '$blocksCount yükü engelliyor' : 'Blocks $blocksCount cargo',
              locked: blocked,
            ),
          ),
      ],
    );
  }
}

class _LayerBadge extends StatelessWidget {
  const _LayerBadge({required this.icon, required this.count,
    required this.label, required this.locked});
  final IconData icon;
  final int count;
  final String label;
  final bool locked;
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: locked ? const Color(0xF0183345) : harborCream,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: const Color(0xBFFFFFFF), width: .8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: locked ? Colors.white : harborInk),
          if (count > 0) Text(' $count', textScaler: TextScaler.noScaling,
            style: TextStyle(fontSize: 11, height: 1, fontWeight: FontWeight.w800,
              color: locked ? Colors.white : harborInk)),
        ]),
      ),
    ),
  );
}

class _CargoDepth extends CustomPainter {
  const _CargoDepth(this.hull, this.layer);
  final Pro04CargoClipper hull;
  final int layer;
  @override
  void paint(Canvas canvas, Size size) {
    final path = hull.getClip(size);
    // A contact shadow follows the actual silhouette, not a bounding box.
    canvas.drawShadow(path.shift(Offset(1, 2 + math.min(layer, 4) * .7)),
      const Color(0xB02A2119), 3 + math.min(layer, 4).toDouble(), false);
  }
  @override
  bool shouldRepaint(_CargoDepth old) =>
      hull.shouldReclip(old.hull) || layer != old.layer;
}

class _CargoOutline extends CustomPainter {
  const _CargoOutline(this.hull, this.color);
  final Pro04CargoClipper hull;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final path = hull.getClip(size);
    canvas.drawPath(path, Paint()..color = const Color(0xFF153747)
      ..style = PaintingStyle.stroke..strokeWidth = 4.5..strokeJoin = StrokeJoin.round);
    canvas.drawPath(path, Paint()..color = color
      ..style = PaintingStyle.stroke..strokeWidth = 2.5..strokeJoin = StrokeJoin.round);
  }
  @override
  bool shouldRepaint(_CargoOutline old) => color != old.color || hull.shouldReclip(old.hull);
}

class DenseCargoPainter extends CustomPainter {
  const DenseCargoPainter(
    this.color,
    this.height,
    this.rotation,
    this.blocked,
    this.highlight,
  );
  final Color color;
  final double height;
  final CargoRotation rotation;
  final bool blocked, highlight;
  @override
  void paint(Canvas c, Size s) {
    final d = math.min(height, s.height * .35),
        b = math.min(10.0, s.width * .18);
    Path face(List<Offset> vertices) => Path()..addPolygon(vertices, true);
    final base = blocked
        ? Color.lerp(color, const Color(0xFF536F75), .25)!
        : color;
    c.drawPath(
      face([
        Offset(0, d),
        Offset(s.width - b, d),
        Offset(s.width - b, s.height),
        Offset(0, s.height),
      ]),
      Paint()..color = base,
    );
    c.drawPath(
      face([
        Offset(0, d),
        Offset(b, 0),
        Offset(s.width, 0),
        Offset(s.width - b, d),
      ]),
      Paint()..color = Color.lerp(base, Colors.white, .35)!,
    );
    c.drawPath(
      face([
        Offset(s.width - b, d),
        Offset(s.width, 0),
        Offset(s.width, s.height - d),
        Offset(s.width - b, s.height),
      ]),
      Paint()..color = Color.lerp(base, Colors.black, .22)!,
    );
    final rib = Paint()
      ..color = Colors.black.withValues(alpha: .15)
      ..strokeWidth = 2;
    if (rotation.swapsAxes) {
      for (double y = d + 9; y < s.height - 4; y += 10)
        c.drawLine(Offset(5, y), Offset(s.width - b - 4, y), rib);
    } else {
      for (double x = 9; x < s.width - b - 4; x += 10)
        c.drawLine(Offset(x, d + 4), Offset(x, s.height - 4), rib);
    }
    c.drawPath(
      cargoHull(s, height),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlight ? 4 : 1.5
        ..color = highlight
            ? const Color(0xFFFFE58B)
            : Colors.black.withValues(alpha: .18),
    );
  }

  @override
  bool? hitTest(Offset point) => null; // ClipPath owns the exact silhouette.
  @override
  bool shouldRepaint(DenseCargoPainter old) =>
      old.color != color ||
      old.height != height ||
      old.rotation != rotation ||
      old.blocked != blocked ||
      old.highlight != highlight;
}

class ArenaCargoToken extends StatelessWidget {
  const ArenaCargoToken({
    required this.cargo,
    required this.drag,
    required this.onTap,
    required this.onInvalid,
    this.placement,
    this.blocked = false,
    this.highlight = false,
    this.blockerCount = 0,
    this.blocksCount = 0,
    this.inspected = false,
    this.requiredBlocker = false,
    super.key,
  });
  final CargoContainer cargo;
  final HarborDragController drag;
  final VoidCallback onTap, onInvalid;
  final ArenaPlacement? placement;
  final bool blocked, highlight, inspected, requiredBlocker;
  final int blockerCount, blocksCount;
  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context);
    final decision = HarborSession.queries.selectCargo(
      drag.session.state,
      cargo.id,
      areaId: drag.session.interactionAreaId,
    );
    final group = drag.session.configuration.linkedCargo?.groupFor(cargo.id);
    final groupOptions = group == null
        ? null
        : HarborSession.queries.linkedGroup(
            drag.session.state,
            group.id,
            areaId: drag.session.interactionAreaId,
          );
    final groupSelected =
        group != null &&
        (highlight || drag.selectedGroup?.group?.id == group.id);
    final canTransferArea = decision.areaTargets.isNotEmpty;
    final canTransform = drag.canTransformCargo(cargo.id);
    final canDrag =
        !blocked &&
        drag.canBegin &&
        (canTransform ||
            (groupOptions != null
                ? groupOptions.canMove
                : (canTransferArea ||
                      (decision.decision != CargoMoveDecision.invalid &&
                          decision.decision != CargoMoveDecision.noOption &&
                          decision.decision != CargoMoveDecision.incomplete))));
    final visual = Stack(
      fit: StackFit.expand,
      children: [
        DenseCargoVisual(
          cargo: cargo,
          showWeight: drag.session.state.transfer.hasCargoBalance,
          placement: placement,
          blocked: blocked || drag.session.view.futureMove.isLocked(cargo.id),
          highlight: highlight || groupSelected,
          blockerCount: blockerCount,
          blocksCount: blocksCount,
          inspected: inspected,
          requiredBlocker: requiredBlocker,
        ),
        if (group != null)
          LinkedCargoBadge(
            group: group,
            cargoId: cargo.id,
            selected: groupSelected,
          ),
        FutureCargoBadge(
          view: drag.session.view.futureMove,
          cargoId: cargo.id,
          groupDelay: groupOptions?.delayTurns,
        ),
      ],
    );
    return Semantics(
      button: true,
      selected: highlight || groupSelected,
      enabled: drag.session.canInteract,
      label:
          '${p.color(cargo.properties.colorId)} ${cargo.capacityUnits} - ${blocked ? p.t('blocked') : p.t('tapHint')}',
      child: HarborCargoDraggable(
        drag: drag,
        cargoId: cargo.id,
        canDrag: canDrag,
        onInvalid: onInvalid,
        feedback: Material(
          type: MaterialType.transparency,
          child: SizedBox(
            width: 96,
            height: 64,
            child: group == null
                ? DenseCargoVisual(
                    cargo: cargo,
                    showWeight: drag.session.state.transfer.hasCargoBalance,
                  )
                : Stack(
                    children: [
                      for (var i = 0; i < group.memberIds.length; i++)
                        Positioned(
                          left: i * 19.0,
                          top: i * 5.0,
                          width: 58,
                          height: 44,
                          child: DenseCargoVisual(
                            cargo: drag.session.state.transfer
                                .locate(group.memberIds[i])!
                                .cargo,
                          ),
                        ),
                      const Positioned(
                        right: 0,
                        top: 0,
                        child: Icon(Icons.link, color: Colors.white, size: 20),
                      ),
                    ],
                  ),
          ),
        ),
        childWhenDragging: Opacity(opacity: .18, child: visual),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Keep Future Move, weight and linked badges readable at the
            // transparent corners. Only the gesture surface is clipped.
            IgnorePointer(child: visual),
            ClipPath(
              clipper: Pro04CargoClipper(
                long: cargo.capacityUnits > 1,
                vertical: placement?.rotation.swapsAxes ?? false,
              ),
              child: GestureDetector(
                key: ValueKey('arena-${cargo.id.value}'),
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DenseArenaCanvas extends StatelessWidget {
  const DenseArenaCanvas({
    required this.session,
    required this.layout,
    required this.drag,
    required this.onCargo,
    required this.onInvalid,
    required this.progress,
    required this.worldKey,
    this.selectedCargoIds = const {},
    this.onBackground,
    this.inspectedCargoId,
    this.selectedGroupId,
    this.motion,
    super.key,
  });
  final HarborSession session;
  final ArenaLayout layout;
  final HarborDragController drag;
  final ValueChanged<EntityId> onCargo;
  final VoidCallback onInvalid;
  final double progress;
  final Animation<double>? motion;
  final GlobalKey worldKey;
  final EntityId? selectedGroupId, inspectedCargoId;
  final Set<EntityId> selectedCargoIds;
  final VoidCallback? onBackground;
  @override
  Widget build(BuildContext context) {
    final state = session.state;
    final items = <EntityId, CargoContainer>{
      for (final t in session.view.activeTrains)
        for (final w in t.activeWagons)
          for (final c in w.cargo) c.id: c,
    };
    // Resolve each live location only once per scene build. Blocker marks are
    // derived from the current Core snapshot, never sprite intersections.
    final locations = {for (final id in items.keys) id: state.transfer.locate(id)!};
    final counts = <EntityId, int>{};
    for (final location in locations.values) {
      for (final id in location.blockingCargoIds) {
        counts[id] = (counts[id] ?? 0) + 1;
      }
    }
    final inspectedBlockers = locations[inspectedCargoId]?.blockingCargoIds ?? const <EntityId>[];
    final events = session.transition?.result.events ?? <GameEvent>[];
    final opened = {
      for (final e in events)
        if (e.kind == GameEventKind.cargoOpened) e.subjectId,
    };
    return ClipPath(
      clipper: _ArenaBoundaryClipper(session.configuration.arenaProfile),
      child: SizedBox(
        key: worldKey,
        width: layout.size.width.toDouble(),
        height: layout.size.height.toDouble(),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onBackground,
                child: const RepaintBoundary(child: _ReferenceQuay()),
              ),
            ),
            if (session.configuration.linkedCargo?.enabled == true)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: LinkedCargoConnections(
                      layout: layout,
                      groups: session.configuration.linkedCargo!.groups,
                      visibleIds: items.keys.toSet(),
                      selectedGroupId: selectedGroupId,
                    ),
                  ),
                ),
              ),
            // Trains are still logical cargo sources. Keep the board clear of
            // decorative train tokens during active sorting.
            for (final p in layout.backToFront)
              if (items[p.cargoId] case final CargoContainer c)
                Positioned(
                  left: p.x,
                  top: p.y,
                  width: p.width,
                  height: p.height,
                  child: ArenaCargoToken(
                    cargo: c,
                    placement: p,
                    drag: drag,
                    onTap: () => onCargo(c.id),
                    onInvalid: onInvalid,
                    blocked: !locations[c.id]!.isAccessible,
                    blockerCount: locations[c.id]!.blockingCargoIds.length,
                    blocksCount: counts[c.id] ?? 0,
                    inspected: c.id == inspectedCargoId,
                    requiredBlocker: inspectedBlockers.contains(c.id),
                    highlight:
                        selectedCargoIds.contains(c.id) ||
                        (selectedGroupId != null &&
                            session.configuration.linkedCargo
                                    ?.groupFor(c.id)
                                    ?.id ==
                                selectedGroupId) ||
                        opened.contains(c.id) && progress < 1,
                  ),
                ),
            if (events.any((e) => e.kind == GameEventKind.wagonDeparted))
              AnimatedBuilder(
                animation: motion ?? const AlwaysStoppedAnimation<double>(1),
                child: const IgnorePointer(child: _TrainToken()),
                builder: (context, child) {
                  final t = motion?.value ?? progress;
                  return Positioned(
                    left: layout.size.width * (1 - t) - 100,
                    bottom: 8,
                    width: 100,
                    height: 30,
                    child: Opacity(opacity: 1 - t, child: child),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _TrainToken extends StatelessWidget {
  const _TrainToken();
  @override
  Widget build(BuildContext context) => const HarborArt('wagon_standard');
}

class _ReferenceQuay extends StatelessWidget {
  const _ReferenceQuay();

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const CustomPaint(painter: _ArenaGround()),
      Positioned(
        left: 10,
        right: 10,
        top: 9,
        bottom: 20,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/art/pro04c_quay.webp'),
                repeat: ImageRepeat.repeat,
                fit: BoxFit.none,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _ArenaGround extends CustomPainter {
  const _ArenaGround();
  @override
  void paint(Canvas c, Size s) {
    if (s.width < 16 || s.height < 16) return;
    final rect = Offset.zero & s;
    final body = RRect.fromRectAndRadius(
      rect.deflate(2),
      const Radius.circular(15),
    );
    final top = RRect.fromRectAndRadius(
      Rect.fromLTRB(5, 3, s.width - 5, s.height - 13),
      const Radius.circular(12),
    );
    final paint = Paint();
    c.drawShadow(Path()..addRRect(body), const Color(0xFF073E54), 8, false);
    c.drawRRect(body, paint..color = const Color(0xFF6F5A42));
    c.drawRRect(top, paint..color = const Color(0xFFB59A78));
    // Raised masonry cap, divided into short blocks rather than a UI grid.
    paint.style = PaintingStyle.stroke;
    paint.strokeWidth = 9;
    c.drawRRect(top, paint..color = const Color(0xFFE3C8A1));
    paint.strokeWidth = 1.5;
    c.drawRRect(top.deflate(5), paint..color = const Color(0xFF8E7657));
    paint.style = PaintingStyle.fill;
    for (double x = 18; x < s.width - 12; x += 26) {
      c.drawRect(
        Rect.fromLTWH(x, 2, 1.5, 8),
        paint..color = const Color(0xFFAB916F),
      );
      c.drawRect(Rect.fromLTWH(x, s.height - 17, 1.5, 8), paint);
    }
    for (double y = 18; y < s.height - 18; y += 27) {
      c.drawRect(Rect.fromLTWH(2, y, 9, 1.5), paint);
      c.drawRect(Rect.fromLTWH(s.width - 11, y, 9, 1.5), paint);
    }
  }

  @override
  bool shouldRepaint(_ArenaGround old) => false;
}

class _ArenaBoundaryClipper extends CustomClipper<Path> {
  const _ArenaBoundaryClipper(this.profile);
  final ArenaProfile? profile;
  @override
  Path getClip(Size size) {
    final result = Path();
    if (profile == null) return result..addRect(Offset.zero & size);
    for (final r in profile!.usableRegions) {
      result.addRect(
        Rect.fromLTWH(
          r.column.toDouble(),
          r.row.toDouble(),
          r.width.toDouble(),
          r.length.toDouble(),
        ),
      );
    }
    return result;
  }

  @override
  bool shouldReclip(_ArenaBoundaryClipper old) => old.profile != profile;
}
