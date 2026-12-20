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
      placement.roofY,
      placement.width,
      placement.height + (placement.physicalFootprint == null
          ? 0.0
          : ArenaPlacement.physicalLayerRise),
    );
    result = result?.expandToInclude(rect) ?? rect;
  }
  if (result == null) {
    return physical ? whole : const Rect.fromLTWH(0, 0, 100, 100);
  }
  if (!physical) return result.inflate(24);
  // Physical coordinates are grid units, not legacy screen pixels. The old
  // 24-unit padding was larger than the cargo itself on starter levels.
  final padding = (result.shortestSide * .10).clamp(2.0, 4.0).toDouble();
  return result.inflate(padding).intersect(whole);
}

class ConsequenceControls extends StatelessWidget {
  const ConsequenceControls({
    required this.session,
    required this.drag,
    required this.onArea,
    required this.onDrop,
    this.onTransfer,
    this.transferKey,
    this.selectedTransferPoints = const {},
    super.key,
  });
  final HarborSession session;
  final HarborDragController drag;
  final ValueChanged<EntityId> onArea;
  final ValueChanged<EntityId>? onTransfer;
  final Key Function(EntityId)? transferKey;
  final Set<EntityId> selectedTransferPoints;
  final void Function(HarborDragPayload, CargoDestination) onDrop;
  @override
  Widget build(BuildContext context) {
    final view = session.view.consequence, p = PrototypeL10n(context);
    int areaCount(EntityId area) =>
        session.state.transfer.allCargo.where((cargo) {
          final source = session.state.transfer.locate(cargo.id)!;
          if (source.kind != CargoLocationKind.activeWagon &&
              source.kind != CargoLocationKind.transferPoint)
            return false;
          return session.configuration
              .transfersFor(session.state)
              .sourceAreas(session.state.transfer, source)
              .any((a) => a.id == area);
        }).length;
    final compact = MediaQuery.sizeOf(context).height < 740;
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

    if (!view.enabled) return const SizedBox.shrink();
    String areaLabel(EntityId id) => String.fromCharCode(
      65 + view.areas.indexWhere((area) => area.id == id),
    );
    EntityId targetArea(AreaTransferPoint point) =>
        point.direction == AreaTransferDirection.bidirectional &&
            view.activeAreaId == point.toAreaId
        ? point.fromAreaId
        : point.toAreaId;
    bool isTransferTarget(EntityId area) =>
        session.canInteract &&
        view.transferPoints.any(
          (point) =>
              (selectedTransferPoints.contains(point.id) &&
                  targetArea(point) == area) ||
              choicesFor(
                drag.active,
                point.id,
              ).any((choice) => choice.targetAreaId == area),
        );
    return LayoutBuilder(
      builder: (context, panel) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF285F87), Color(0xFF082C4C), Color(0xFF041F3A)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF82B4DC), width: 2),
          boxShadow: const [
            BoxShadow(color: Color(0x99052139), offset: Offset(0, 3)),
          ],
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: 4,
            vertical: compact ? 2 : 6,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ...[
                if (!compact)
                  Icon(
                    Icons.location_on,
                    color: const Color(0xFFFFD45A),
                    size: compact ? 16 : 24,
                  ),
                Text(
                  p.tr ? 'Alan\nSe\u00e7imi' : 'Area\nSelection',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: compact ? 10 : 11,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
              SizedBox(height: compact ? 0 : 4),
              for (var i = 0; i < view.areas.length; i++)
                Padding(
                  padding: EdgeInsets.only(bottom: compact ? 0 : 6),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF327CA5), Color(0xFF0B3557)],
                      ),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: view.activeAreaId == view.areas[i].id
                            ? const Color(0xFFFFDC55)
                            : const Color(0xFF689EC5),
                        width: 2,
                      ),
                      boxShadow: [
                        const BoxShadow(
                          color: Color(0xAA02192D),
                          offset: Offset(0, 3),
                        ),
                        if (view.activeAreaId == view.areas[i].id)
                          const BoxShadow(
                            color: Color(0xBBFFD84B),
                            blurRadius: 6,
                            spreadRadius: 1,
                          ),
                      ],
                    ),
                    child: Semantics(
                      selected: view.activeAreaId == view.areas[i].id,
                      child: TextButton(
                        key: ValueKey(
                          'consequence-area-${view.areas[i].id.value}',
                        ),
                        onPressed: !session.canInteract
                            ? null
                            : () => onArea(view.areas[i].id),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.symmetric(
                            vertical: compact ? 0 : 8,
                          ),
                          minimumSize: const Size(double.infinity, 44),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: view.activeAreaId == view.areas[i].id
                              ? const Color(0xFFFFE791)
                              : Colors.white,
                          disabledForegroundColor: const Color(0xFFC0D4E3),
                        ),
                        child: SizedBox(
                          width: (panel.maxWidth - 12).clamp(
                            1.0,
                            double.infinity,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  isTransferTarget(view.areas[i].id)
                                      ? Icons.move_to_inbox_rounded
                                      : Icons.grid_on_rounded,
                                  size: compact ? 16 : 20,
                                  color: const Color(0xFF9FDFFF),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${String.fromCharCode(65 + i)} · ${areaCount(view.areas[i].id)}',
                                  semanticsLabel:
                                      '${p.t('area')} ${String.fromCharCode(65 + i)}: ${areaCount(view.areas[i].id)} ${p.tr ? 'yük' : 'cargo'}',
                                  style: TextStyle(
                                    fontFamily: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.fontFamily,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Divider(color: const Color(0xFF87AEC7), height: compact ? 2 : 14),
              for (final point in view.transferPoints)
                Container(
                  margin: compact
                      ? EdgeInsets.zero
                      : const EdgeInsets.only(top: 3, bottom: 5),
                  padding: compact
                      ? EdgeInsets.zero
                      : const EdgeInsets.fromLTRB(2, 5, 2, 0),
                  decoration: BoxDecoration(
                    color: const Color(0xFF082940),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF597F9D)),
                  ),
                  child: Column(
                    children: [
                      Semantics(
                        label:
                            '${areaLabel(point.fromAreaId)} ${point.direction == AreaTransferDirection.bidirectional ? '<->' : '->'} ${areaLabel(point.toAreaId)}',
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                areaLabel(
                                  view.activeAreaId == point.toAreaId &&
                                          point.direction ==
                                              AreaTransferDirection
                                                  .bidirectional
                                      ? point.toAreaId
                                      : point.fromAreaId,
                                ),
                                style: const TextStyle(
                                  fontFamily: 'Roboto',
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                              Text(
                                areaLabel(targetArea(point)),
                                style: const TextStyle(
                                  fontFamily: 'Roboto',
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: compact ? 0 : 5),
                      DragTarget<HarborDragPayload>(
                        key: transferKey?.call(point.id),
                        onWillAcceptWithDetails: (details) {
                          final choices = choicesFor(
                            details.data.ticket,
                            point.id,
                          );
                          return choices.length == 1 &&
                              drag.accepts(
                                details.data.ticket,
                                choices.single.destination,
                              );
                        },
                        onAcceptWithDetails: (details) {
                          final choices = choicesFor(
                            details.data.ticket,
                            point.id,
                          );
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
                            key: ValueKey(
                              'consequence-transfer-${point.id.value}',
                            ),
                            margin: EdgeInsets.only(bottom: compact ? 0 : 8),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: accepts && session.canInteract
                                    ? const [
                                        Color(0xFF80F4C4),
                                        Color(0xFF0DB877),
                                        Color(0xFF007844),
                                      ]
                                    : const [
                                        Color(0xFF7995A8),
                                        Color(0xFF3B596E),
                                        Color(0xFF294358),
                                      ],
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: accepts
                                    ? const Color(0xFFFFD541)
                                    : const Color(0xFF8DA9BB),
                                width: 2,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0xFF03533E),
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Semantics(
                              button: true,
                              label:
                                  '${p.t('transfer')} ${areaLabel(view.activeAreaId == point.toAreaId && point.direction == AreaTransferDirection.bidirectional ? point.toAreaId : point.fromAreaId)} ${areaLabel(targetArea(point))}',
                              enabled: session.canInteract && accepts,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: session.canInteract && accepts
                                    ? () => onTransfer?.call(point.id)
                                    : null,
                                child: SizedBox(
                                  height: compact ? 44 : 64,
                                  width: double.infinity,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          point.direction ==
                                                      AreaTransferDirection
                                                          .bidirectional &&
                                                  view.activeAreaId ==
                                                      point.toAreaId
                                              ? Icons.arrow_back_rounded
                                              : Icons.arrow_forward_rounded,
                                          color: const Color(0xFFFFF6CE),
                                          size: 28,
                                        ),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            p.tr ? 'Aktar' : 'Transfer',
                                            style: const TextStyle(
                                              fontFamily: 'Roboto',
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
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
    final p = PrototypeL10n(context);
    final areas = session.view.consequence.areas;
    String areaLabel(EntityId id) =>
        String.fromCharCode(65 + areas.indexWhere((a) => a.id == id));
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF246797), Color(0xFF102E51)],
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF85C5EB), width: 2),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.all(4),
              child: SizedBox(
                width: 72,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.compare_arrows,
                        color: Color(0xFFFFDA78),
                        size: 22,
                      ),
                      Text(
                        p.tr ? 'Aktarım' : 'Transfer',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${held.length} ${p.tr ? 'yük' : 'loads'}',
                        style: const TextStyle(
                          color: Color(0xFFCAE8FF),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            for (final entry in held)
              SizedBox(
                width: 82,
                height: 64,
                child: Column(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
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
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${areaLabel(entry.areaId)} · ${session.state.transfer.locate(entry.cargo.id)!.isAccessible ? (p.tr ? 'Hazır' : 'Ready') : (p.tr ? 'Sırada' : 'Waiting')}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
