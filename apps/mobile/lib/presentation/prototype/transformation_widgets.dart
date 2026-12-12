// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/harbor_drag_controller.dart';
import '../../application/harbor_session.dart';
import 'dense_arena_canvas.dart';
import 'harbor_game_art.dart';
import 'prototype_l10n.dart';

/// Selection contains IDs only; ownership stays in Core until confirmation.
Future<TransformCargo?> showTransformationDialog(
  BuildContext context,
  HarborSession session,
  GameStationView station, {
  EntityId? initialCargo,
  Set<EntityId> initialCargoIds = const {},
}) async {
  if (!session.canInteract || !station.reachable) return null;
  final p = PrototypeL10n(context),
      version = session.state.version,
      sessionId = session.state.sessionId,
      areaId = session.interactionAreaId;
  final options = HarborSession.queries.transformations(
    session.state,
    areaId: session.interactionAreaId,
    stationId: station.id,
  );
  final initial = {...initialCargoIds, if (initialCargo != null) initialCargo};
  final available = station.recipes
      .where(
        (r) => options.choices.any(
          (c) =>
              c.recipeId == r.id && c.sources.keys.toSet().containsAll(initial),
        ),
      )
      .toList();
  if (available.isEmpty) return null;
  var recipe = available.first;
  final selected = <EntityId>{...initial};
  return showDialog<TransformCargo>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        if (session.state.sessionId != sessionId ||
            session.state.version != version ||
            session.interactionAreaId != areaId) {
          return AlertDialog(
            content: Text(p.t('stale')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  p.t('cancel'),
                  style: TextStyle(
                    fontFamily: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.fontFamily,
                  ),
                ),
              ),
            ],
          );
        }
        final choices = options.choices
            .where((c) => c.recipeId == recipe.id)
            .toList();
        final candidates = choices.expand((c) => c.sources.keys).toSet();
        final compatible = choices
            .where((c) => c.sources.keys.toSet().containsAll(selected))
            .toList();
        final exact = selected.length == recipe.inputCount
            ? compatible.firstOrNull
            : null;
        return AlertDialog(
          key: const ValueKey('transformation-dialog'),
          backgroundColor: const Color(0xFFFFF4DE),
          surfaceTintColor: Colors.transparent,
          shape: harborDialogShape,
          title: Text(p.t('station')),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: 4,
                    children: [
                      for (final r in available)
                        ChoiceChip(
                          key: ValueKey('recipe-${r.id.value}'),
                          label: Text(p.t(r.kind.name)),
                          selected: r.id == recipe.id,
                          onSelected: (_) => setState(() {
                            recipe = r;
                            selected.clear();
                          }),
                        ),
                    ],
                  ),
                  Text(
                    '${p.t('transformRights')}: ${station.rights}  |  -${recipe.rightCost}',
                  ),
                  if (recipe.inputCount > 1)
                    Text(
                      '${p.t('transformSelect')} (${selected.length}/${recipe.inputCount})',
                    ),
                  for (final id in candidates)
                    CheckboxListTile(
                      key: ValueKey('transform-input-${id.value}'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: selected.contains(id),
                      onChanged:
                          !selected.contains(id) &&
                              (selected.length >= recipe.inputCount ||
                                  !compatible.any(
                                    (c) => c.sources.containsKey(id),
                                  ))
                          ? null
                          : (value) => setState(() {
                              if (value == true) {
                                selected.add(id);
                              } else {
                                selected.remove(id);
                              }
                            }),
                      secondary: SizedBox(
                        width: 44,
                        height: 32,
                        child: HarborArt(
                          cargoArtName(
                            session.state.transfer.locate(id)!.cargo,
                          ),
                        ),
                      ),
                      title: Text(
                        '${p.color(session.state.transfer.locate(id)!.cargo.properties.colorId)} / ${session.state.transfer.locate(id)!.cargo.capacityUnits}',
                        maxLines: 2,
                      ),
                    ),
                  Text(
                    '${p.t('transformMissing')}: ${(recipe.inputCount - selected.length).clamp(0, recipe.inputCount)}',
                  ),
                  Text(p.t('transformPreview')),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final output in recipe.outputs)
                        Chip(
                          avatar: const Icon(
                            Icons.inventory_2_outlined,
                            size: 18,
                          ),
                          label: Text(
                            '${p.color(output.properties.colorId)} / ${output.size.capacityUnits} / ${p.t('weight')} ${output.size.weight}',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              key: const ValueKey('transform-cancel'),
              onPressed: () => Navigator.pop(context),
              child: Text(
                p.t('cancel'),
                style: TextStyle(
                  fontFamily: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.fontFamily,
                ),
              ),
            ),
            FilledButton(
              key: const ValueKey('transform-confirm'),
              onPressed: exact == null
                  ? null
                  : () {
                      if (session.state.sessionId != sessionId ||
                          session.state.version != version ||
                          session.interactionAreaId != areaId ||
                          !session.canInteract) {
                        Navigator.pop(context);
                        return;
                      }
                      Navigator.pop(
                        context,
                        TransformCargo(
                          sessionId: sessionId,
                          expectedVersion: version,
                          stationId: station.id,
                          recipeId: recipe.id,
                          sources: exact.sources,
                          areaId: exact.areaId,
                        ),
                      );
                    },
              child: Text(
                p.t('transformConfirm'),
                style: TextStyle(
                  fontFamily: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.fontFamily,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class TransformationStationPanel extends StatelessWidget {
  const TransformationStationPanel({
    required this.session,
    required this.drag,
    required this.station,
    required this.progress,
    required this.onOpen,
    required this.onDrop,
    required this.onCargo,
    this.tapAccepts = false,
    this.selectedCargoIds = const {},
    super.key,
  });
  final HarborSession session;
  final HarborDragController drag;
  final GameStationView station;
  final Animation<double> progress;
  final VoidCallback onOpen;
  final void Function(HarborDragPayload, CargoDestination) onDrop;
  final ValueChanged<EntityId> onCargo;
  final bool tapAccepts;
  final Set<EntityId> selectedCargoIds;
  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context),
        target = CargoDestination.transformation(station.id);
    final accepts = tapAccepts || drag.accepts(drag.active, target);
    final transformed = session.transition?.result.transformation;
    return Opacity(
      opacity: station.reachable ? 1 : .45,
      child: DragTarget<HarborDragPayload>(
        onWillAcceptWithDetails: (d) => drag.accepts(d.data.ticket, target),
        onAcceptWithDetails: (d) => onDrop(d.data, target),
        builder: (context, candidates, rejected) => Container(
          key: ValueKey('transformation-station-${station.id.value}'),
          height: 70,
          margin: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFF123C57),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: accepts ? harborGold : const Color(0xFFE4BF81),
              width: accepts ? 3 : 1,
            ),
          ),
          child: Stack(
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 108,
                    child: TextButton(
                      key: const ValueKey('open-transformation'),
                      onPressed: station.reachable && session.canInteract
                          ? onOpen
                          : null,
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFFFEBCD),
                        disabledForegroundColor: const Color(0xFFB4C3CA),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.auto_fix_high, size: 20),
                            Text(
                              '${p.t('station')}\n${station.rights} ${p.t('transformRights')}',
                              textAlign: TextAlign.center,
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(
                                fontFamily: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.fontFamily,
                                fontSize: 11,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Opacity(
                      opacity: transformed == null ? 1 : 0,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final output in station.outputs)
                              Padding(
                                padding: const EdgeInsets.all(3),
                                child: SizedBox(
                                  width: 72,
                                  height: 50,
                                  child: ArenaCargoToken(
                                    cargo: output.cargo,
                                    drag: drag,
                                    onTap: () => onCargo(output.cargo.id),
                                    onInvalid: () {},
                                    highlight: selectedCargoIds.contains(
                                      output.cargo.id,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (transformed != null &&
                  transformed.record.stationId == station.id)
                Positioned.fill(
                  child: IgnorePointer(
                    child: TransformationAnimation(
                      result: transformed,
                      progress: progress,
                      before: session.transition!.before,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sprites are read from committed records; animation never creates cargo.
class TransformationAnimation extends StatelessWidget {
  const TransformationAnimation({
    required this.result,
    required this.progress,
    required this.before,
    super.key,
  });
  final TransformationResult result;
  final Animation<double> progress;
  final GameState before;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) => AnimatedBuilder(
      animation: progress,
      builder: (context, _) {
        final t = MediaQuery.disableAnimationsOf(context)
            ? 1.0
            : progress.value;
        final inputs = [
          for (final id in result.record.inputIds)
            before.transfer.locate(id)!.cargo,
        ];
        final outputs = result.record.outputs;
        return Stack(
          children: [
            for (var i = 0; i < inputs.length; i++)
              Positioned(
                left:
                    12 +
                    (bounds.maxWidth / 2 - 24 - i * 22) * (t * 2).clamp(0, 1),
                top: 12 + i * 4,
                width: 44,
                height: 36,
                child: Opacity(
                  opacity: (1 - t * 2).clamp(0, 1),
                  child: HarborArt(cargoArtName(inputs[i])),
                ),
              ),
            for (var i = 0; i < outputs.length; i++)
              Positioned(
                left:
                    bounds.maxWidth / 2 +
                    ((i - outputs.length / 2) * 48) * (t * 2 - 1).clamp(0, 1),
                top: 16,
                width: 44,
                height: 36,
                child: Opacity(
                  opacity: (t * 2 - 1).clamp(0, 1),
                  child: HarborArt(cargoArtName(outputs[i])),
                ),
              ),
          ],
        );
      },
    ),
  );
}
