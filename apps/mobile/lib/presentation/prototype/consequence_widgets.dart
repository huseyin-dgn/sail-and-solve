// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/harbor_drag_controller.dart';
import '../../application/harbor_session.dart';
import '../../development/arena_layout.dart';
import 'dense_arena_canvas.dart';
import 'prototype_l10n.dart';

Rect consequenceArenaBounds(HarborSession session, ArenaLayout layout) {
  final area = session.configuration.consequence?.area(
    session.interactionAreaId ?? EntityId('none'),
  );
  final whole =
      Offset.zero &
      Size(layout.size.width.toDouble(), layout.size.height.toDouble());
  final physical = layout.placements.any((p) => p.physicalFootprint != null);
  if (area == null && !physical) return whole;
  // Use authored positions even after a load is shipped: moving cargo must
  // not cause camera jumps. Live sources cover renewed Endless wagons.
  final activeCargo = {
    for (final train in session.view.activeTrains)
      for (final wagon in train.activeWagons)
        for (final cargo in wagon.cargo) cargo.id,
  };
  Rect? result;
  for (final placement in layout.placements) {
    final source = session.configuration.initialTransfer.yard.sourceOf(
      placement.cargoId,
    );
    if (area != null &&
        (!physical || !activeCargo.contains(placement.cargoId)) &&
        (source == null || !area.trainIds.contains(source.train.id))) {
      continue;
    }
    final rect = Rect.fromLTWH(
      placement.x,
      placement.y,
      placement.width,
      placement.height,
    );
    result = result?.expandToInclude(rect) ?? rect;
  }
  if (result == null) {
    return physical ? whole : const Rect.fromLTWH(0, 0, 100, 100);
  }
  if (!physical) return result.inflate(24);
  // Physical coordinates are grid units, not legacy screen pixels. The old
  // 24-unit padding was larger than the cargo itself on starter levels.
  final padding = (result.shortestSide * .22).clamp(4.0, 10.0).toDouble();
  return result.inflate(padding).intersect(whole);
}

class ConsequenceControls extends StatelessWidget {
  const ConsequenceControls({
    required this.session,
    required this.drag,
    required this.onArea,
    required this.onDrop,
    this.onTransfer,
    this.selectedTransferPoints = const {},
    super.key,
  });
  final HarborSession session;
  final HarborDragController drag;
  final ValueChanged<EntityId> onArea;
  final ValueChanged<EntityId>? onTransfer;
  final Set<EntityId> selectedTransferPoints;
  final void Function(HarborDragPayload, CargoDestination) onDrop;
  @override
  Widget build(BuildContext context) {
    final view = session.view.consequence, p = PrototypeL10n(context);
    List<CargoAreaTransferTarget> choicesFor(
      HarborDragTicket? ticket,
      EntityId pointId,
    ) {
      if (ticket == null || !session.isCurrent(ticket.selection))
        return const [];
      return HarborSession.queries
          .selectCargo(
            session.state,
            ticket.selection.cargoId,
            areaId: ticket.selection.areaId,
          )
          .areaTargets
          .where((target) => target.pointId == pointId)
          .toList();
    }

    return SizedBox(
      height: 44,
      child: Row(
        children: [
          for (var i = 0; i < view.areas.length; i++)
            SizedBox(
              width: 60,
              child: TextButton(
                key: ValueKey('consequence-area-${view.areas[i].id.value}'),
                onPressed: !session.canInteract
                    ? null
                    : () => onArea(view.areas[i].id),
                style: TextButton.styleFrom(
                  backgroundColor: view.activeAreaId == view.areas[i].id
                      ? const Color(0xFFE4BF81)
                      : const Color(0xFF123C57),
                  foregroundColor: view.activeAreaId == view.areas[i].id
                      ? const Color(0xFF123C57)
                      : const Color(0xFFFFEBCD),
                  side: const BorderSide(color: Color(0xFFE4BF81)),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(48, 40),
                  textStyle: TextStyle(
                    fontFamily: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.fontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: Text(
                  String.fromCharCode(65 + i),
                  semanticsLabel:
                      '${p.t('area')} ${String.fromCharCode(65 + i)}',
                  textScaler: TextScaler.noScaling,
                ),
              ),
            ),
          for (final point in view.transferPoints)
            Expanded(
              child: DragTarget<HarborDragPayload>(
                onWillAcceptWithDetails: (details) {
                  final choices = choicesFor(details.data.ticket, point.id);
                  return choices.length == 1 &&
                      drag.accepts(
                        details.data.ticket,
                        choices.single.destination,
                      );
                },
                onAcceptWithDetails: (details) {
                  final choices = choicesFor(details.data.ticket, point.id);
                  if (choices.length == 1)
                    onDrop(details.data, choices.single.destination);
                },
                builder: (_, candidates, rejected) {
                  final choices = choicesFor(drag.active, point.id);
                  final accepts =
                      selectedTransferPoints.contains(point.id) ||
                      (choices.length == 1 &&
                          drag.accepts(
                            drag.active,
                            choices.single.destination,
                          ));
                  return Container(
                    key: ValueKey('consequence-transfer-${point.id.value}'),
                    margin: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      color: accepts
                          ? const Color(0xFF367A67)
                          : const Color(0xFF123C57),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: accepts
                            ? const Color(0xFFFFD541)
                            : const Color(0xFFE4BF81),
                        width: 1.5,
                      ),
                    ),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: session.canInteract
                          ? () => onTransfer?.call(point.id)
                          : null,
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'A',
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                            Icon(
                              point.direction ==
                                      AreaTransferDirection.bidirectional
                                  ? Icons.swap_horiz
                                  : Icons.arrow_forward,
                              color: Colors.white,
                              size: 18,
                            ),
                            Flexible(
                              child: Text(
                                'B  •  ${p.t('transfer')}',
                                textScaler: TextScaler.noScaling,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class ConsequenceHoldingStrip extends StatelessWidget {
  const ConsequenceHoldingStrip({
    required this.session,
    required this.drag,
    required this.onCargo,
    required this.onInvalid,
    this.selectedCargoIds = const {},
    super.key,
  });
  final HarborSession session;
  final HarborDragController drag;
  final ValueChanged<EntityId> onCargo;
  final VoidCallback onInvalid;
  final Set<EntityId> selectedCargoIds;
  @override
  Widget build(BuildContext context) {
    final held = session.view.consequence.heldCargo;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xDD174B63),
        borderRadius: BorderRadius.circular(10),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                Icons.compare_arrows,
                semanticLabel: PrototypeL10n(context).t('holding'),
                color: Colors.white,
                size: 22,
              ),
            ),
            for (final entry in held)
              SizedBox(
                width: 60,
                height: 48,
                child: ArenaCargoToken(
                  cargo: entry.cargo,
                  highlight: selectedCargoIds.contains(entry.cargo.id),
                  drag: drag,
                  onTap: () => onCargo(entry.cargo.id),
                  onInvalid: onInvalid,
                  blocked: !session.state.transfer
                      .locate(entry.cargo.id)!
                      .isAccessible,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
