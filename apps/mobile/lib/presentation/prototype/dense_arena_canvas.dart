import 'dart:math' as math;

// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/harbor_drag_controller.dart';
import '../../application/harbor_session.dart';
import '../../development/arena_layout.dart';
import 'future_move_widgets.dart';
import 'harbor_arena.dart' show cargoColor;
import 'harbor_cargo_draggable.dart';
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

/// Replace this visual with a sprite without changing its gesture or Core model.
class DenseCargoVisual extends StatelessWidget {
  const DenseCargoVisual({
    required this.cargo,
    this.placement,
    this.blocked = false,
    this.highlight = false,
    super.key,
  });
  final CargoContainer cargo;
  final ArenaPlacement? placement;
  final bool blocked, highlight;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: DenseCargoPainter(
      cargoColor(cargo.properties.colorId),
      placement?.visualHeight.toDouble() ?? 12,
      placement?.rotation ?? CargoRotation.degrees0,
      blocked,
      highlight,
    ),
    child: Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Icon(
          blocked ? Icons.lock_rounded : Icons.drag_indicator_rounded,
          color: Colors.white.withValues(alpha: .9),
          size: 16,
        ),
      ),
    ),
  );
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
    super.key,
  });
  final CargoContainer cargo;
  final HarborDragController drag;
  final VoidCallback onTap, onInvalid;
  final ArenaPlacement? placement;
  final bool blocked, highlight;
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
    final canDrag =
        !blocked &&
        drag.canBegin &&
        (groupOptions != null
            ? groupOptions.canMove
            : (canTransferArea ||
                  (decision.decision != CargoMoveDecision.invalid &&
                      decision.decision != CargoMoveDecision.noOption &&
                      decision.decision != CargoMoveDecision.incomplete)));
    final visual = Stack(
      fit: StackFit.expand,
      children: [
        DenseCargoVisual(
          cargo: cargo,
          placement: placement,
          blocked: blocked || drag.session.view.futureMove.isLocked(cargo.id),
          highlight: highlight || groupSelected,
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
      enabled: drag.session.canInteract,
      label:
          '${p.color(cargo.properties.colorId)} ${cargo.capacityUnits} - ${blocked ? p.t('blocked') : p.t('dragHint')}',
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
                ? DenseCargoVisual(cargo: cargo)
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
        child: ClipPath(
          clipper: CargoHullClipper(placement?.visualHeight.toDouble() ?? 12),
          child: GestureDetector(
            key: ValueKey('arena-${cargo.id.value}'),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: visual,
          ),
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
    this.selectedGroupId,
    super.key,
  });
  final HarborSession session;
  final ArenaLayout layout;
  final HarborDragController drag;
  final ValueChanged<EntityId> onCargo;
  final VoidCallback onInvalid;
  final double progress;
  final GlobalKey worldKey;
  final EntityId? selectedGroupId;
  @override
  Widget build(BuildContext context) {
    final state = session.state;
    final items = <EntityId, CargoContainer>{
      for (final t in session.view.activeTrains)
        for (final w in t.activeWagons)
          for (final c in w.cargo) c.id: c,
    };
    final events = session.transition?.result.events ?? <GameEvent>[];
    return SizedBox(
      key: worldKey,
      width: layout.size.width.toDouble(),
      height: layout.size.height.toDouble(),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned.fill(child: CustomPaint(painter: _ArenaGround())),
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
                  blocked: !state.transfer.locate(c.id)!.isAccessible,
                  highlight:
                      (selectedGroupId != null &&
                          session.configuration.linkedCargo
                                  ?.groupFor(c.id)
                                  ?.id ==
                              selectedGroupId) ||
                      events.any(
                            (e) =>
                                e.kind == GameEventKind.cargoOpened &&
                                e.subjectId == c.id,
                          ) &&
                          progress < 1,
                ),
              ),
          if (events.any((e) => e.kind == GameEventKind.wagonDeparted))
            Positioned(
              left: layout.size.width * (1 - progress) - 100,
              bottom: 8,
              width: 100,
              height: 30,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 1 - progress,
                  child: const _TrainToken(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TrainToken extends StatelessWidget {
  const _TrainToken();
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF123C59),
      border: Border.all(color: const Color(0xFFE4BA57), width: 3),
      borderRadius: BorderRadius.circular(8),
    ),
    child: const Icon(Icons.train_rounded, color: Color(0xFFE4BA57), size: 22),
  );
}

class _ArenaGround extends CustomPainter {
  const _ArenaGround();
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFF0DDB7));
    final paving = Paint()
      ..color = const Color(0xFFD7C29F)
      ..strokeWidth = 1;
    for (double y = 0; y < s.height; y += 55)
      c.drawLine(Offset(0, y), Offset(s.width, y - 35), paving);
    for (double x = -s.height * .2; x < s.width; x += 80)
      c.drawLine(Offset(x, 0), Offset(x + s.height * .2, s.height), paving);
    final rail = Paint()
      ..color = const Color(0xFF9D9384)
      ..strokeWidth = 3;
    c.drawLine(Offset(0, s.height - 16), Offset(s.width, s.height - 16), rail);
    c.drawLine(Offset(0, s.height - 28), Offset(s.width, s.height - 28), rail);
    for (double x = 8; x < s.width; x += 24)
      c.drawLine(
        Offset(x, s.height - 34),
        Offset(x + 4, s.height - 10),
        Paint()
          ..color = const Color(0xFFBAA98B)
          ..strokeWidth = 4,
      );
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s.width - 110, s.height - 55, 80, 30),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xFF173C58),
    );
    c.drawRect(
      Rect.fromLTWH(s.width - 100, s.height - 50, 20, 10),
      Paint()..color = const Color(0xFFEAC05F),
    );
  }

  @override
  bool shouldRepaint(_ArenaGround old) => false;
}
