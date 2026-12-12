// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/harbor_session.dart';
import '../widgets/harbor_approved_art.dart';
import '../widgets/harbor_final_art.dart';
import '../widgets/harbor_reward_art.dart';
import '../widgets/harbor_stage.dart';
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
}) async {
  final members = manualBalanceMembers(state, assignments);
  if (members.isEmpty) return const {};
  return showDialog<Map<EntityId, CargoRegion>>(
    context: context,
    builder: (_) => _BalancePicker(
      state: state,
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
    required this.selection,
    required this.assignments,
    required this.destination,
    required this.members,
  });
  final GameState state;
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
  Widget build(BuildContext context) {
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

    final complete = choices.length == widget.members.length;
    final preview = complete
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
    final reduced =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const HarborPageLogo(height: 36),
        const SizedBox(height: 8),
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
          FinalArtDeck(
            key: ValueKey('manual-ship-${ship.value}'),
            child: Column(
              children: [
                const Icon(
                  Icons.navigation_rounded,
                  color: HarborFinalPalette.ink,
                  size: 18,
                ),
                Text(
                  local('Gemi önü', 'Bow'),
                  style: const TextStyle(
                    color: HarborFinalPalette.ink,
                    fontSize: 12,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                for (final row in const [
                  [CargoRegion.frontLeft, CargoRegion.frontRight],
                  [CargoRegion.rearLeft, CargoRegion.rearRight],
                ])
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final region in row)
                          Expanded(
                            child: Builder(
                              builder: (context) {
                                final loads = widget.members
                                    .where(
                                      (id) =>
                                          widget.assignments[id] == ship &&
                                          choices[id] == region,
                                    )
                                    .toList();
                                final active =
                                    activeShip == ship &&
                                    choices[selected] == region;
                                return Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Semantics(
                                    button: true,
                                    selected: active,
                                    child: AnimatedContainer(
                                      duration: reduced
                                          ? Duration.zero
                                          : const Duration(milliseconds: 160),
                                      constraints: const BoxConstraints(
                                        minHeight: 68,
                                      ),
                                      decoration: BoxDecoration(
                                        image: const DecorationImage(
                                          image: AssetImage(
                                            'assets/art/premium_results/wood_grain.webp',
                                          ),
                                          repeat: ImageRepeat.repeat,
                                          scale: 1.5,
                                          opacity: .25,
                                        ),
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(
                                          color: active
                                              ? HarborFinalPalette.gold
                                              : loads.isNotEmpty
                                              ? const Color(0xFF2B8A86)
                                              : const Color(0xFF91672F),
                                          width: active ? 3 : 1.5,
                                        ),
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: loads.isNotEmpty
                                              ? const [
                                                  Color(0xFFD9F0E4),
                                                  Color(0xFF7ABBB3),
                                                ]
                                              : const [
                                                  Color(0xF2FFF3D1),
                                                  Color(0xDDE1BD80),
                                                ],
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x3303283B),
                                            offset: Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          key: ValueKey(
                                            'manual-region-${activeShip == ship ? selected.value : ship.value}-${region.name}',
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          onTap: submitted
                                              ? null
                                              : () => setState(() {
                                                  if (activeShip != ship)
                                                    selected = widget.members
                                                        .firstWhere(
                                                          (id) =>
                                                              widget
                                                                  .assignments[id] ==
                                                              ship,
                                                        );
                                                  choices[selected] = region;
                                                }),
                                          child: Padding(
                                            padding: const EdgeInsets.all(6),
                                            child: Column(
                                              children: [
                                                Text(
                                                  label(region),
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                    color:
                                                        HarborFinalPalette.ink,
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 13,
                                                    height: 1.15,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                Wrap(
                                                  alignment:
                                                      WrapAlignment.center,
                                                  spacing: 4,
                                                  runSpacing: 4,
                                                  children: [
                                                    for (final id in loads)
                                                      Semantics(
                                                        label:
                                                            '${p.t('weight')}: ${widget.state.transfer.locate(id)!.cargo.weight}',
                                                        child: FinalArtCargo(
                                                          units: widget
                                                              .state
                                                              .transfer
                                                              .locate(id)!
                                                              .cargo
                                                              .capacityUnits,
                                                          color: cargoColor(
                                                            widget
                                                                .state
                                                                .transfer
                                                                .locate(id)!
                                                                .cargo
                                                                .properties
                                                                .colorId,
                                                          ),
                                                          number:
                                                              widget.members
                                                                  .indexOf(id) +
                                                              1,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 7),
              ],
            ),
          ),
          Text(
            local('Gemi arkası', 'Stern'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: HarborFinalPalette.cream,
              fontSize: 12,
              height: 1.15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          FinalArtFrame(
            padding: const EdgeInsets.all(9),
            child: Builder(
              builder: (context) {
                final balance = preview[ship];
                final color = balance == null
                    ? (complete
                          ? const Color(0xFFA4492C)
                          : const Color(0xFF95691C))
                    : balance.isBalanced
                    ? const Color(0xFF20734C)
                    : const Color(0xFFA4492C);
                final status = Row(
                  children: [
                    Icon(
                      balance == null
                          ? Icons.pending_outlined
                          : balance.isBalanced
                          ? Icons.balance_rounded
                          : Icons.warning_amber_rounded,
                      color: color,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        balance == null
                            ? complete
                                  ? local(
                                      'Geçersiz yerleşim',
                                      'Invalid placement',
                                    )
                                  : local(
                                      'Atamalar bekleniyor',
                                      'Assignments pending',
                                    )
                            : p.t(
                                balance.isBalanced ? 'balanced' : 'unbalanced',
                              ),
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                );
                final values = balance == null
                    ? Text(
                        local(
                          'Ön izleme için tüm yüklere bölge ata.',
                          'Assign every load to see the balance preview.',
                        ),
                        style: const TextStyle(
                          color: HarborFinalPalette.ink,
                          fontSize: 12,
                          height: 1.15,
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${p.t('balanceLeftRight')}: ${balance.left} / ${balance.right}',
                          ),
                          Text(
                            '${p.t('balanceFrontRear')}: ${balance.front} / ${balance.rear}',
                          ),
                          Text(
                            '${local('Tolerans (sol/sağ · ön/arka)', 'Tolerance (left/right · bow/stern)')}: ${balance.leftRightTolerance} · ${balance.frontRearTolerance}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          if (!balance.isBalanced)
                            Text(
                              local(
                                'Dengesiz yükleme: Core kuralları uygulanır.',
                                'Unbalanced load: Core rules apply.',
                              ),
                              style: TextStyle(color: color, fontSize: 12),
                            ),
                        ],
                      );
                return DefaultTextStyle.merge(
                  style: const TextStyle(
                    color: HarborFinalPalette.ink,
                    fontSize: 12,
                    height: 1.15,
                  ),
                  child:
                      MediaQuery.textScalerOf(context).scale(14) > 20 ||
                          MediaQuery.sizeOf(context).width < 360
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [status, const SizedBox(height: 5), values],
                        )
                      : Row(
                          children: [
                            Expanded(flex: 2, child: status),
                            const SizedBox(width: 10),
                            Expanded(flex: 3, child: values),
                          ],
                        ),
                );
              },
            ),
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
                !submitted && complete && ships.every(preview.containsKey)
                ? () {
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
