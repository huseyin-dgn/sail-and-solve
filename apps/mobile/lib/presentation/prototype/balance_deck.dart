// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'harbor_arena.dart' show cargoColor;
import 'prototype_l10n.dart';
import 'quayside_cargo_art.dart';

String deckRegionLabel(BuildContext context, CargoRegion region) {
  final tr = PrototypeL10n(context).tr;
  return switch (region) {
    CargoRegion.frontLeft => tr ? 'Ön sol' : 'Front left',
    CargoRegion.frontRight => tr ? 'Ön sağ' : 'Front right',
    CargoRegion.rearLeft => tr ? 'Arka sol' : 'Rear left',
    CargoRegion.rearRight => tr ? 'Arka sağ' : 'Rear right',
  };
}

/// Real manifests and transient proposed placements share the same four regions.
class BalanceDeck extends StatelessWidget {
  const BalanceDeck({
    required this.cargo,
    required this.regions,
    this.draftIds = const {},
    this.selectedId,
    this.onCargo,
    this.onRegion,
    this.regionKey,
    super.key,
  });
  final List<CargoContainer> cargo;
  final Map<EntityId, CargoRegion> regions;
  final Set<EntityId> draftIds;
  final EntityId? selectedId;
  final ValueChanged<EntityId>? onCargo;
  final ValueChanged<CargoRegion>? onRegion;
  final String Function(CargoRegion)? regionKey;
  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assets/art/premium_results/ship_deck.webp'),
          fit: BoxFit.fill,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
        child: Column(
          children: [
            Text(
              p.tr ? '▲ Gemi önü' : '▲ Bow',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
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
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Material(
                            color: const Color(0xFFFFF1D2),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9),
                              side: BorderSide(
                                color: regions[selectedId] == region
                                    ? const Color(0xFF16817C)
                                    : const Color(0xFFB49154),
                                width: 2,
                              ),
                            ),
                            child: InkWell(
                              key: regionKey == null
                                  ? null
                                  : ValueKey(regionKey!(region)),
                              onTap: onRegion == null
                                  ? null
                                  : () => onRegion!(region),
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: 70,
                                ),
                                padding: const EdgeInsets.all(5),
                                child: Column(
                                  children: [
                                    Text(
                                      deckRegionLabel(context, region),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                    for (final item in cargo.where(
                                      (c) => regions[c.id] == region,
                                    ))
                                      Semantics(
                                        selected: selectedId == item.id,
                                        child: InkWell(
                                          key: ValueKey(
                                            'dense-retrieve-${item.id.value}',
                                          ),
                                          onTap: onCargo == null
                                              ? null
                                              : () => onCargo!(item.id),
                                          child: Container(
                                            constraints: const BoxConstraints(
                                              minHeight: 44,
                                            ),
                                            margin: const EdgeInsets.only(
                                              top: 4,
                                            ),
                                            padding: const EdgeInsets.all(3),
                                            decoration: BoxDecoration(
                                              color: selectedId == item.id
                                                  ? const Color(0xFFB7E8D9)
                                                  : Colors.white70,
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                              border: Border.all(
                                                color:
                                                    draftIds.contains(item.id)
                                                    ? const Color(0xFF178C82)
                                                    : const Color(0xFFBFA97F),
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                SizedBox(
                                                  width: item.capacityUnits > 1
                                                      ? 43
                                                      : 33,
                                                  height: 31,
                                                  child: QuaysideCargoArt(
                                                    cargo: item,
                                                    fallbackColor: cargoColor(
                                                      item.properties.colorId,
                                                    ),
                                                    fit: BoxFit.contain,
                                                  ),
                                                ),
                                                const SizedBox(width: 3),
                                                Expanded(
                                                  child: Text(
                                                    '${draftIds.contains(item.id) ? (p.tr ? 'Yeni' : 'New') : '#${cargo.indexOf(item) + 1}'} · ${p.t('weight')} ${item.weight}',
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w700,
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
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            Text(
              p.tr ? 'Gemi arkası' : 'Stern',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class BalanceReadout extends StatelessWidget {
  const BalanceReadout({
    required this.ship,
    this.preview,
    this.added = const [],
    this.incomplete = false,
    super.key,
  });
  final GameShipView ship;
  final GameBalanceView? preview;
  final List<CargoContainer> added;
  final bool incomplete;
  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context);
    final balance = preview ?? ship.balance;
    final color = balance?.isBalanced == false
        ? const Color(0xFF9D492D)
        : const Color(0xFF176B4B);
    return DefaultTextStyle.merge(
      style: const TextStyle(color: Color(0xFF123C57), fontSize: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${p.tr ? 'Yük kapasitesi' : 'Cargo capacity'}: ${ship.usedCapacity + added.fold<int>(0, (n, c) => n + c.capacityUnits)}/${ship.totalCapacity}',
            key: const ValueKey('balance-capacity'),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          Text(
            '${p.tr ? 'Ağırlık kapasitesi' : 'Weight capacity'}: ${ship.totalWeight + added.fold<num>(0, (n, c) => n + c.weight)}/${ship.maxWeight}',
            key: const ValueKey('balance-weight'),
          ),
          if (balance != null) ...[
            Text(
              '${p.tr ? 'Sol / Sağ' : 'Left / Right'}: ${balance.left} / ${balance.right}',
              key: const ValueKey('balance-left-right'),
            ),
            _BalanceAxis(
              balance.left,
              balance.right,
              balance.leftRightTolerance,
            ),
            Text(
              '${p.tr ? 'Ön / Arka' : 'Bow / Stern'}: ${balance.front} / ${balance.rear}',
              key: const ValueKey('balance-front-rear'),
            ),
            _BalanceAxis(
              balance.front,
              balance.rear,
              balance.frontRearTolerance,
            ),
            Text(
              '${p.tr ? 'İzin verilen fark' : 'Allowed difference'}: ${balance.leftRightTolerance} · ${balance.frontRearTolerance}',
              style: const TextStyle(fontSize: 11),
            ),
            Row(
              children: [
                Icon(
                  balance.isBalanced
                      ? Icons.balance_rounded
                      : Icons.warning_amber_rounded,
                  color: color,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    p.t(balance.isBalanced ? 'balanced' : 'unbalanced'),
                    style: TextStyle(color: color, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
            if (!balance.isBalanced)
              Text(
                p.tr
                    ? 'İşaret ağır tarafı gösterir. Yükü karşı tarafa koy. Gemi dengelenene kadar bekler.'
                    : 'The marker points to the heavier side. Load the opposite side. The ship waits until balanced.',
              ),
          ],
          if (incomplete)
            Text(
              p.tr
                  ? 'Her yeni yük için güvertede bir bölge seç. Sonucu onaylamadan önce görebilirsin.'
                  : 'Choose a deck area for each new load to preview the result.',
            ),
          if (preview != null)
            Text(
              p.tr
                  ? 'Bu seçimden sonraki denge. Değiştirmek için başka bir bölgeye dokun.'
                  : 'Balance after this move. Tap a different area to adjust.',
              key: const ValueKey('balance-preview-note'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }
}

class _BalanceAxis extends StatelessWidget {
  const _BalanceAxis(this.left, this.right, this.tolerance);
  final num left, right, tolerance;
  @override
  Widget build(BuildContext context) {
    final total = left + right;
    final delta = total == 0 ? 0.0 : (right - left) / total;
    final out = (left - right).abs() > tolerance;
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 5),
      child: SizedBox(
        height: 9,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              height: 5,
              decoration: BoxDecoration(
                color: const Color(0xffbac9cc),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Container(width: 2, color: const Color(0xff174666)),
            Align(
              alignment: Alignment(delta, 0),
              child: Container(
                width: 14,
                height: 9,
                decoration: BoxDecoration(
                  color: out
                      ? const Color(0xffcf501e)
                      : const Color(0xff0b916f),
                  border: Border.all(color: Colors.white),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
