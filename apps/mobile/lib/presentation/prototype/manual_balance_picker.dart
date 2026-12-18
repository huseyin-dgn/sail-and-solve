// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/harbor_session.dart';
import '../widgets/harbor_approved_art.dart';
import '../widgets/harbor_final_art.dart';
import '../widgets/harbor_reward_art.dart';
import 'balance_deck.dart';
import 'harbor_arena.dart' show cargoColor;
import 'prototype_l10n.dart';

List<EntityId> manualBalanceMembers(
  GameState state,
  Map<EntityId, EntityId> assignments,
) => [
  for (final entry in assignments.entries)
    if (state.transfer.fleet
            .shipById(entry.value)
            ?.balance
            ?.configuration
            .manualPlacement ==
        true)
      entry.key,
];

/// A transient choice only. Core validates the exact route and full group when
/// forecasting and again when the caller submits the original versioned move.
Future<Map<EntityId, CargoRegion>?> chooseManualBalance(
  BuildContext context, {
  required GameState state,
  required HarborSelection selection,
  required Map<EntityId, EntityId> assignments,
  CargoDestination? destination,
  HarborSession? session,
}) async {
  final members = manualBalanceMembers(state, assignments);
  if (members.isEmpty) return const {};
  return showDialog<Map<EntityId, CargoRegion>>(
    context: context,
    builder: (_) => _BalancePicker(
      state: state,
      session: session,
      selection: selection,
      assignments: assignments,
      destination: destination,
      members: members,
    ),
  );
}

class _BalancePicker extends StatefulWidget {
  const _BalancePicker({
    required this.state,
    this.session,
    required this.selection,
    required this.assignments,
    required this.destination,
    required this.members,
  });
  final GameState state;
  final HarborSession? session;
  final HarborSelection selection;
  final Map<EntityId, EntityId> assignments;
  final CargoDestination? destination;
  final List<EntityId> members;
  @override
  State<_BalancePicker> createState() => _BalancePickerState();
}

class _BalancePickerState extends State<_BalancePicker> {
  final choices = <EntityId, CargoRegion>{};
  late EntityId selected = widget.members.first;
  bool submitted = false;

  @override
  Widget build(BuildContext context) => widget.session == null
      ? _build(context)
      : AnimatedBuilder(
          animation: widget.session!,
          builder: (context, _) => _build(context),
        );

  Widget _build(BuildContext context) {
    final p = PrototypeL10n(context);
    String local(String tr, String en) => p.tr ? tr : en;
    String label(CargoRegion region) => switch (region) {
      CargoRegion.frontLeft => local('Ön sol', 'Front left'),
      CargoRegion.frontRight => local('Ön sağ', 'Front right'),
      CargoRegion.rearLeft => local('Arka sol', 'Rear left'),
      CargoRegion.rearRight => local('Arka sağ', 'Rear right'),
    };
    String shipLabel(EntityId id) {
      final index = widget.state.transfer.fleet.loadingPoints.indexWhere(
        (p) => p.ship?.id == id,
      );
      return '${p.t('ship')} ${String.fromCharCode(65 + index)}';
    }

    final stale =
        widget.session != null && !widget.session!.isCurrent(widget.selection);
    final complete = choices.length == widget.members.length;
    final preview = complete && !stale
        ? HarborSession.queries.previewBalance(
            widget.state,
            widget.assignments,
            areaId: widget.selection.areaId,
            groupId: widget.selection.linkedGroup?.group?.id,
            balanceRegions: choices,
            directDestination:
                widget.destination?.kind == CargoDestinationKind.areaTransfer
                ? widget.destination
                : null,
          )
        : <EntityId, GameBalanceView>{};
    final ships = widget.members.map((id) => widget.assignments[id]!).toSet();
    final activeShip = widget.assignments[selected];
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FinalArtHeading(
          text: local('Yük bölgesini seç', 'Choose cargo region'),
          large: true,
        ),
        const SizedBox(height: 10),
        DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xB8053B59),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            local(
              'Yükü seç, güverteye dokun. Seçimini değiştirebilirsin; ön izleme hamle tüketmez.',
              'Select a load, then tap the deck. Change it freely; preview does not spend a move.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: HarborFinalPalette.cream,
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(height: 12),
        FinalArtFrame(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: [
              for (final id in widget.members)
                Builder(
                  builder: (context) {
                    final cargo = widget.state.transfer.locate(id)!.cargo;
                    final region = choices[id];
                    final active = selected == id;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Material(
                        color: active
                            ? const Color(0xFFBFE2D7)
                            : const Color(0xFFFFF5DE),
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          key: ValueKey('manual-cargo-${id.value}'),
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => setState(() => selected = id),
                          child: Semantics(
                            selected: active,
                            button: true,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: active
                                      ? const Color(0xFF217875)
                                      : const Color(0xFFC7A56B),
                                  width: active ? 2 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  FinalArtCargo(
                                    color: cargoColor(cargo.properties.colorId),
                                    number: widget.members.indexOf(id) + 1,
                                    units: cargo.capacityUnits,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${p.color(cargo.properties.colorId)} · ${shipLabel(widget.assignments[id]!)}',
                                          style: const TextStyle(
                                            color: HarborFinalPalette.ink,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 14,
                                            height: 1.15,
                                          ),
                                        ),
                                        Text(
                                          '${p.t('weight')}: ${cargo.weight} · ${local('Boyut', 'Size')}: ${cargo.capacityUnits}',
                                          style: const TextStyle(
                                            color: HarborFinalPalette.ink,
                                            fontSize: 12,
                                            height: 1.15,
                                          ),
                                        ),
                                        Text(
                                          region == null
                                              ? local(
                                                  'Bölge seçilmedi',
                                                  'Unassigned',
                                                )
                                              : label(region),
                                          style: const TextStyle(
                                            color: Color(0xFF215F66),
                                            fontSize: 12,
                                            height: 1.15,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (widget.selection.linkedGroup?.group !=
                                      null)
                                    Icon(
                                      Icons.link_rounded,
                                      color: const Color(0xFF90652B),
                                      semanticLabel: local(
                                        'Bağlı yük',
                                        'Linked cargo',
                                      ),
                                    ),
                                  if (active)
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      color: Color(0xFF237874),
                                      size: 18,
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
        for (final ship in ships) ...[
          const SizedBox(height: 13),
          Text(
            shipLabel(ship),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: HarborFinalPalette.cream,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Builder(
            builder: (context) {
              final vessel = widget.state.transfer.fleet.shipById(ship)!;
              final view = HarborSession.queries
                  .snapshot(widget.state, areaId: widget.selection.areaId)
                  .activeShips
                  .singleWhere((s) => s.id == ship);
              final added = [
                for (final id in widget.members.where(
                  (id) => widget.assignments[id] == ship,
                ))
                  widget.state.transfer.locate(id)!.cargo,
              ];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BalanceDeck(
                    key: ValueKey('manual-ship-${ship.value}'),
                    cargo: [...vessel.loadedCargo, ...added],
                    regions: {...?vessel.balance?.assignments, ...choices},
                    draftIds: added.map((c) => c.id).toSet(),
                    selectedId: selected,
                    regionKey: (region) =>
                        'manual-region-${activeShip == ship ? selected.value : ship.value}-${region.name}',
                    onRegion: submitted || stale
                        ? null
                        : (region) => setState(() {
                            if (activeShip != ship)
                              selected = widget.members.firstWhere(
                                (id) => widget.assignments[id] == ship,
                              );
                            choices[selected] = region;
                          }),
                  ),
                  const SizedBox(height: 8),
                  FinalArtFrame(
                    padding: const EdgeInsets.all(9),
                    child: BalanceReadout(
                      ship: view,
                      preview: preview[ship],
                      added: added,
                      incomplete: !complete,
                    ),
                  ),
                  if (complete && !preview.containsKey(ship))
                    Text(
                      local(
                        'Yerleştirme mevcut kurallara uygun değil.',
                        'Placement is not legal under the current rules.',
                      ),
                    ),
                  if (stale)
                    Text(
                      p.t('stale'),
                      key: const ValueKey('manual-balance-stale'),
                    ),
                ],
              );
            },
          ),
        ],
      ],
    );
    final actions = LayoutBuilder(
      builder: (context, box) {
        final buttons = [
          FinalArtButton(
            actionKey: const ValueKey('manual-balance-cancel'),
            label: p.t('cancel'),
            icon: Icons.close_rounded,
            onPressed: submitted ? null : () => Navigator.pop(context),
          ),
          FinalArtButton(
            actionKey: const ValueKey('manual-balance-confirm'),
            label: p.t('confirm'),
            icon: Icons.check_rounded,
            primary: true,
            onPressed:
                !stale &&
                    !submitted &&
                    complete &&
                    ships.every(preview.containsKey)
                ? () {
                    if (submitted) return;
                    submitted = true;
                    Navigator.pop(
                      context,
                      Map<EntityId, CargoRegion>.of(choices),
                    );
                  }
                : null,
          ),
        ];
        if (MediaQuery.textScalerOf(context).scale(14) > 21 ||
            box.maxWidth < 260)
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [buttons[0], const SizedBox(height: 8), buttons[1]],
          );
        return Row(
          children: [
            Expanded(child: buttons[0]),
            const SizedBox(width: 8),
            Expanded(child: buttons[1]),
          ],
        );
      },
    );
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      backgroundColor: Colors.transparent,
      child: SizedBox(
        width: 560,
        height: MediaQuery.sizeOf(context).height * .96,
        child: FinalArtFrame(
          paper: false,
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              children: [
                const FinalArtBackdrop(),
                HarborResultLayout(
                  content: content,
                  actions: actions,
                  scrollKey: const ValueKey('manual-balance-scroll'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
