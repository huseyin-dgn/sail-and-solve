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
import 'physical_cargo_token.dart';
import 'premium_harbor_art.dart';
import 'prototype_l10n.dart';
import 'quayside_cargo_art.dart';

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

/// Compatibility name retained for existing callers. The sprite clip and
/// gestures share this exact envelope; Core still decides accessibility.
class Pro04CargoClipper extends CustomClipper<Path> {
  const Pro04CargoClipper({required this.long, required this.vertical});
  final bool long, vertical;
  @override
  Path getClip(Size size) {
    return quaysideCargoHull(size, vertical: vertical, long: long);
  }

  @override
  bool shouldReclip(Pro04CargoClipper old) =>
      old.long != long || old.vertical != vertical;
}

/// Independent live cargo presentation, preserving the gesture and Core model.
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
        ? const Color(0xFF65E5FF)
        : null;
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        CustomPaint(painter: _CargoDepth(hull, placement?.layer ?? 0)),
        RepaintBoundary(
          child: ClipPath(
            clipper: hull,
            child: Stack(
              fit: StackFit.expand,
              children: [
                QuaysideCargoArt(
                  cargo: cargo,
                  fallbackColor: cargoColor(cargo.properties.colorId),
                  vertical: hull.vertical,
                ),
                if (blocked && !inspected && !requiredBlocker)
                  const ColoredBox(color: Color(0x2920333C)),
              ],
            ),
          ),
        ),
        if (outline != null) CustomPaint(painter: _CargoOutline(hull, outline)),
        if (showWeight) CargoWeightBadge(cargo: cargo),
        if (!blocked && (placement?.layer ?? 0) > 0)
          Positioned(
            right: 4,
            top: 3,
            child: _LayerBadge(
              icon: Icons.layers_rounded,
              count: placement!.layer + 1,
              label: '${p.tr ? "Katman" : "Layer"} ${placement!.layer + 1}',
              locked: false,
            ),
          ),
        if (blocked || (blocksCount > 0 && inspected))
          Positioned(
            left: 4,
            bottom: 3,
            child: _LayerBadge(
              icon: blocked
                  ? Icons.lock_rounded
                  : Icons.vertical_align_top_rounded,
              count: blocked ? (inspected ? blockerCount : 0) : blocksCount,
              label: blocked
                  ? '${p.t('blocked')} ($blockerCount)'
                  : p.tr
                  ? '$blocksCount yükü engelliyor'
                  : 'Blocks $blocksCount cargo',
              locked: blocked,
            ),
          ),
      ],
    );
  }
}

class _LayerBadge extends StatelessWidget {
  const _LayerBadge({
    required this.icon,
    required this.count,
    required this.label,
    required this.locked,
  });
  final IconData icon;
  final int count;
  final String label;
  final bool locked;
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: locked ? const Color(0xF0183345) : const Color(0xF9FFF0CF),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: const Color(0xBFFFFFFF), width: .8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: locked ? Colors.white : harborInk),
            if (count > 0)
              Text(
                ' $count',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 11,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  color: locked ? Colors.white : harborInk,
                ),
              ),
          ],
        ),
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
    final elevation = math.min(layer, 4).toDouble();
    // Directional cast shadow, plus a small contact shadow at the base.
    // This follows the same silhouette as the live touch target.
    canvas.drawPath(
      path.shift(Offset(2 + elevation * 2.2, 3 + elevation * 2.8)),
      Paint()
        ..color = const Color(0x59261D16)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1.8 + elevation),
    );
    canvas.drawPath(
      path.shift(const Offset(1.5, 2)),
      Paint()
        ..color = const Color(0x7834271C)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
    );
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
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: .8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF153747)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CargoOutline old) =>
      color != old.color || hull.shouldReclip(old.hull);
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
      clipBehavior: Clip.none,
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
          clipBehavior: Clip.none,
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
    this.isometric = false,
    this.labelAngle = 0,
    super.key,
  });
  final HarborSession session;
  final ArenaLayout layout;
  final HarborDragController drag;
  final ValueChanged<EntityId> onCargo;
  final VoidCallback onInvalid;
  final double progress;
  final Animation<double>? motion;
  final bool isometric;
  final double labelAngle;
  final GlobalKey worldKey;
  final EntityId? selectedGroupId, inspectedCargoId;
  final Set<EntityId> selectedCargoIds;
  final VoidCallback? onBackground;
  @override
  Widget build(BuildContext context) {
    final state = session.state;
    final yard = state.transfer.yard;
    final items = <EntityId, CargoContainer>{
      for (final t in session.view.activeTrains)
        for (final w in t.activeWagons)
          for (final c in w.cargo)
            if (!yard.isFullyOccluded(c.id)) c.id: c,
    };
    // Resolve each live location only once per scene build. Blocker marks are
    // derived from the current Core snapshot, never sprite intersections.
    final locations = {
      for (final id in items.keys) id: state.transfer.locate(id)!,
    };
    final counts = <EntityId, int>{};
    for (final location in locations.values) {
      for (final id in location.blockingCargoIds) {
        counts[id] = (counts[id] ?? 0) + 1;
      }
    }
    final inspectedBlockers =
        locations[inspectedCargoId]?.blockingCargoIds ?? const <EntityId>[];
    final events = session.transition?.result.events ?? <GameEvent>[];
    final opened = {
      for (final e in events)
        if (e.kind == GameEventKind.cargoOpened) e.subjectId,
    };
    final decks = <Rect>[];
    if (layout.placements.any((p) => p.physicalFootprint != null)) {
      for (final train in session.view.activeTrains) {
        for (final wagon in train.activeWagons) {
          Rect? envelope;
          for (final cargo in wagon.cargo) {
            final p = layout.byId[cargo.id];
            if (p == null || !items.containsKey(cargo.id)) continue;
            final rect = Rect.fromLTWH(p.x, p.y, p.width, p.height);
            envelope = envelope?.expandToInclude(rect) ?? rect;
          }
          if (envelope != null) decks.add(envelope.inflate(3));
        }
      }
    }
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
                child: RepaintBoundary(
                  child:
                      layout.placements.any((p) => p.physicalFootprint != null)
                      ? const CustomPaint(painter: PremiumQuayPainter())
                      : const _ReferenceQuay(),
                ),
              ),
            ),
            if (decks.isNotEmpty)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: PremiumWagonDeckPainter(
                      decks,
                      isometric: isometric,
                    ),
                  ),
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
                  child: p.physicalFootprint != null
                      ? PhysicalCargoToken(
                          cargo: c,
                          placement: p,
                          isometric: isometric,
                          labelAngle: labelAngle,
                          onTap: () => onCargo(c.id),
                          blocked: !locations[c.id]!.isAccessible,
                          colorMasked: yard.isColorMasked(c.id),
                          selected:
                              selectedCargoIds.contains(c.id) ||
                              c.id == inspectedCargoId ||
                              inspectedBlockers.contains(c.id) ||
                              (selectedGroupId != null &&
                                  session.configuration.linkedCargo
                                          ?.groupFor(c.id)
                                          ?.id ==
                                      selectedGroupId),
                          linked:
                              session.configuration.linkedCargo?.groupFor(
                                c.id,
                              ) !=
                              null,
                          delay: session.view.futureMove.delayFor(c.id),
                          pending: session.view.futureMove.isLocked(c.id),
                          showWeight: state.transfer.hasCargoBalance,
                        )
                      : ArenaCargoToken(
                          cargo: c,
                          placement: p,
                          drag: drag,
                          onTap: () => onCargo(c.id),
                          onInvalid: onInvalid,
                          blocked: !locations[c.id]!.isAccessible,
                          blockerCount:
                              locations[c.id]!.blockingCargoIds.length,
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
            if (inspectedCargoId != null && inspectedBlockers.isNotEmpty)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _BlockingGuide(layout.byId[inspectedCargoId], [
                      for (final id in inspectedBlockers)
                        if (items.containsKey(id) && layout.byId[id] != null)
                          layout.byId[id]!,
                    ]),
                  ),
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

/// Visible inspection overlay, sourced solely from the current Core blockers.
class _BlockingGuide extends CustomPainter {
  const _BlockingGuide(this.cargo, this.blockers);
  final ArenaPlacement? cargo;
  final List<ArenaPlacement> blockers;
  Offset _center(ArenaPlacement p) =>
      Offset(p.x + p.width / 2, p.y + p.height / 2);
  @override
  void paint(Canvas canvas, Size size) {
    final source = cargo;
    if (source == null) return;
    final from = _center(source);
    final line = Paint()
      ..color = const Color(0xFFFFD75A)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final dark = Paint()
      ..color = const Color(0xDD143441)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (final upper in blockers) {
      final to = _center(upper);
      if ((to - from).distance < 4) continue;
      canvas.drawLine(from, to, dark);
      canvas.drawLine(from, to, line);
      canvas.drawCircle(to, 5, Paint()..color = const Color(0xFF143441));
      canvas.drawCircle(to, 3, Paint()..color = const Color(0xFFFFD75A));
    }
    canvas.drawCircle(from, 5, Paint()..color = const Color(0xFF143441));
    canvas.drawCircle(from, 3, Paint()..color = const Color(0xFFFFF4D9));
  }

  @override
  bool shouldRepaint(_BlockingGuide oldDelegate) =>
      oldDelegate.cargo != cargo ||
      oldDelegate.blockers.length != blockers.length ||
      List.generate(
        blockers.length,
        (i) => oldDelegate.blockers[i] != blockers[i],
      ).any((v) => v);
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
        left: 9,
        right: 9,
        top: 8,
        bottom: 18,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0xFFBBA38A),
              image: DecorationImage(
                image: AssetImage('assets/art/quayside_hd_stone.webp'),
                repeat: ImageRepeat.repeat,
                fit: BoxFit.none,
                scale: 1.225,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        ),
      ),
      const Positioned.fill(
        child: IgnorePointer(child: CustomPaint(painter: _QuayRim())),
      ),
      // The decorative posts sit below live cargo in draw order. They never
      // change the platform boundary or create additional touch targets.
      for (final alignment in [
        Alignment.topLeft,
        Alignment.topRight,
        Alignment.bottomLeft,
        Alignment.bottomRight,
      ])
        Align(
          alignment: alignment,
          child: const Padding(
            padding: EdgeInsets.all(3),
            child: IgnorePointer(
              child: SizedBox(
                width: 19,
                height: 23,
                child: HarborArt('rope_bollard'),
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
    if (s.width < 22 || s.height < 26) return;
    final body = RRect.fromRectAndRadius(
      (Offset.zero & s).deflate(1),
      const Radius.circular(12),
    );
    final paint = Paint();
    c.drawRRect(body, paint..color = const Color(0xFF234D55));
    final side = RRect.fromRectAndRadius(
      Rect.fromLTRB(2, 6, s.width - 2, s.height - 3),
      const Radius.circular(10),
    );
    c.drawRRect(
      side,
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFB29B7C), Color(0xFF746047), Color(0xFF4D6D66)],
          stops: [0, .83, 1],
        ).createShader(Offset.zero & s),
    );
    paint.shader = null;
    final top = RRect.fromRectAndRadius(
      Rect.fromLTRB(3, 2, s.width - 3, s.height - 13),
      const Radius.circular(9),
    );
    c.drawRRect(top, paint..color = const Color(0xFFD8C0A1));
  }

  @override
  bool shouldRepaint(_ArenaGround old) => false;
}

/// Raised masonry and a shallow front face; no decorative hit targets.
class _QuayRim extends CustomPainter {
  const _QuayRim();
  @override
  void paint(Canvas c, Size s) {
    if (s.width < 22 || s.height < 26) return;
    final paint = Paint();
    void stone(Rect r, int i) {
      if (r.width < 2 || r.height < 2) return;
      final shape = RRect.fromRectAndRadius(
        r.deflate(.7),
        const Radius.circular(2),
      );
      c.drawRRect(
        shape.shift(const Offset(0, 1.8)),
        paint..color = const Color(0xFF8E785D),
      );
      final colors = [
        const Color(0xFFE2CDB3),
        const Color(0xFFCFB69A),
        const Color(0xFFE9D5BD),
      ];
      c.drawRRect(shape, paint..color = colors[i % colors.length]);
      c.drawLine(
        Offset(r.left + 2, r.top + 1.8),
        Offset(r.right - 2, r.top + 1.8),
        paint
          ..color = const Color(0xFFF8E8D2)
          ..strokeWidth = 1.2,
      );
    }

    final countX = math.max(1, (s.width / 28).round());
    final countY = math.max(1, ((s.height - 20) / 26).round());
    final stepX = (s.width - 6) / countX;
    final stepY = (s.height - 20) / countY;
    for (var i = 0; i < countX; i++) {
      final x = 3 + i * stepX;
      stone(Rect.fromLTWH(x, 2, stepX, 8), i);
      stone(Rect.fromLTWH(x, s.height - 20, stepX, 8), i + 1);
      c.drawLine(
        Offset(x, s.height - 10),
        Offset(x, s.height - 4),
        paint
          ..color = const Color(0xFF75644E)
          ..strokeWidth = 1,
      );
    }
    for (var i = 0; i < countY; i++) {
      final y = 9 + i * stepY;
      stone(Rect.fromLTWH(2, y, 8, stepY), i + 1);
      stone(Rect.fromLTWH(s.width - 10, y, 8, stepY), i);
    }
  }

  @override
  bool shouldRepaint(_QuayRim oldDelegate) => false;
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
