// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/harbor_session.dart';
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
  final choices = <EntityId, CargoRegion>{};
  return showDialog<Map<EntityId, CargoRegion>>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) {
        final p = PrototypeL10n(context);
        String label(CargoRegion region) => switch (region) {
          CargoRegion.frontLeft => p.tr ? 'Ön sol' : 'Front left',
          CargoRegion.frontRight => p.tr ? 'Ön sağ' : 'Front right',
          CargoRegion.rearLeft => p.tr ? 'Arka sol' : 'Rear left',
          CargoRegion.rearRight => p.tr ? 'Arka sağ' : 'Rear right',
        };
        final complete = choices.length == members.length;
        final preview = complete
            ? HarborSession.queries.previewBalance(
                state,
                assignments,
                areaId: selection.areaId,
                groupId: selection.linkedGroup?.group?.id,
                balanceRegions: choices,
                directDestination:
                    destination?.kind == CargoDestinationKind.areaTransfer
                    ? destination
                    : null,
              )
            : <EntityId, GameBalanceView>{};
        String shipLabel(EntityId shipId) {
          final index = state.transfer.fleet.loadingPoints.indexWhere(
            (p) => p.ship?.id == shipId,
          );
          return '${p.t('ship')} ${String.fromCharCode(65 + index)}';
        }

        return AlertDialog(
          scrollable: true,
          title: Text(p.tr ? 'Yük bölgesini seç' : 'Choose cargo region'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.tr ? 'Her yük için bir bölge seç. Ön izleme hamle tüketmez.' : 'Choose a region for each load. Preview does not spend a move.',
              ),
              for (final id in members) ...[
                const SizedBox(height: 12),
                Text(
                  '${shipLabel(assignments[id]!)} · ${p.t('weight')} ${state.transfer.locate(id)!.cargo.weight}${members.length > 1 ? ' · ${members.indexOf(id) + 1}/${members.length}' : ''}',
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final region in CargoRegion.values)
                      ChoiceChip(
                        key: ValueKey(
                          'manual-region-${id.value}-${region.name}',
                        ),
                        label: Text(label(region)),
                        selected: choices[id] == region,
                        onSelected: (selected) => update(() {
                          if (selected) {
                            choices[id] = region;
                          } else {
                            choices.remove(id);
                          }
                        }),
                      ),
                  ],
                ),
              ],
              for (final entry in preview.entries) ...[
                const SizedBox(height: 12),
                Text(
                  '${shipLabel(entry.key)} · ${p.t(entry.value.isBalanced ? 'balanced' : 'unbalanced')}',
                ),
                Text(
                  '${p.t('balanceLeftRight')}: ${entry.value.left}/${entry.value.right}',
                ),
                Text(
                  '${p.t('balanceFrontRear')}: ${entry.value.front}/${entry.value.rear}',
                ),
                for (final region in CargoRegion.values)
                  Text(
                    '${label(region)}: ${entry.value.regionWeights[region]}',
                  ),
              ],
              if (complete && preview.isEmpty)
                Text(
                  p.tr
                      ? 'Bu yerleşim geçerli değil.'
                      : 'This placement is not valid.',
                ),
            ],
          ),
          actions: [
            TextButton(
              key: const ValueKey('manual-balance-cancel'),
              onPressed: () => Navigator.pop(context),
              child: Text(p.t('cancel')),
            ),
            FilledButton(
              key: const ValueKey('manual-balance-confirm'),
              onPressed: complete && preview.isNotEmpty
                  ? () => Navigator.pop(
                      context,
                      Map<EntityId, CargoRegion>.of(choices),
                    )
                  : null,
              child: Text(p.t('confirm')),
            ),
          ],
        );
      },
    ),
  );
}
