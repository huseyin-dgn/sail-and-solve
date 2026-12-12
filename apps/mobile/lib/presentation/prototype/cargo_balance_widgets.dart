// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'harbor_game_art.dart';
import 'prototype_l10n.dart';

class CargoWeightBadge extends StatelessWidget {
  const CargoWeightBadge({required this.cargo, super.key});
  final CargoContainer cargo;
  @override
  Widget build(BuildContext context) => Positioned(
    right: 8,
    bottom: 7,
    child: Semantics(
      label: '${PrototypeL10n(context).t('weight')}: ${cargo.weight}',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: harborInk,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.fitness_center, size: 10, color: Colors.white),
              Text(
                ' ${cargo.weight}',
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Two axis arrows plus text keep balance understandable without color.
class ShipBalanceIndicator extends StatelessWidget {
  const ShipBalanceIndicator({
    required this.ship,
    this.preview,
    this.reservation = false,
    super.key,
  });
  final GameShipView ship;
  final GameBalanceView? preview;
  final bool reservation;
  @override
  Widget build(BuildContext context) {
    final actual = ship.balance;
    if (actual == null) return const SizedBox.shrink();
    final balance =
        preview ??
        (ship.reservedCapacity > 0 ? ship.projectedBalance! : actual);
    final p = PrototypeL10n(context);
    final forecast = preview != null || ship.reservedCapacity > 0;
    final label =
        '${forecast ? '${p.t(reservation || ship.reservedCapacity > 0 ? 'futureReserved' : 'balancePreview')}: ' : ''}${p.t(balance.isBalanced ? 'balanced' : 'unbalanced')}';
    return Tooltip(
      message:
          '$label\n${p.t('balanceLeftRight')}: ${balance.left}/${balance.right}\n${p.t('balanceFrontRear')}: ${balance.front}/${balance.rear}',
      child: Semantics(
        label: label,
        child: SizedBox(
          height: 20,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  balance.isBalanced
                      ? Icons.balance
                      : Icons.warning_amber_rounded,
                  size: 13,
                  color: balance.isBalanced ? Colors.white : harborGold,
                ),
                Text(
                  ' ↔${balance.left}/${balance.right} ↕${balance.front}/${balance.rear}${forecast ? ' ◷' : ''}',
                  style: const TextStyle(
                    color: Color(0xFFFFEBCD),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Transform the complete hull/deck together, leaving its hit target fixed.
class BalancedShipMotion extends StatelessWidget {
  const BalancedShipMotion({
    required this.balance,
    required this.child,
    super.key,
  });
  final GameBalanceView? balance;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final b = balance;
    if (b == null) return child;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final total = b.left + b.right;
    final angle = reduced || b.isBalanced || total == 0
        ? 0.0
        : ((b.right - b.left) / total).clamp(-1, 1).toDouble() * .055;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: angle),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 240),
      child: Padding(padding: const EdgeInsets.all(5), child: child),
      builder: (_, value, hull) =>
          Transform.rotate(angle: value, transformHitTests: false, child: hull),
    );
  }
}
