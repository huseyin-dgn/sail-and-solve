// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'prototype_l10n.dart';

class FutureCargoBadge extends StatelessWidget {
  const FutureCargoBadge({
    required this.view,
    required this.cargoId,
    this.groupDelay,
    super.key,
  });
  final FutureMovePlayerView view;
  final EntityId cargoId;
  final int? groupDelay;
  @override
  Widget build(BuildContext context) {
    final operation = view.pending
        .where((p) => p.members.any((m) => m.cargoId == cargoId))
        .firstOrNull;
    final delay = groupDelay ?? view.delayFor(cargoId);
    if (!view.enabled || (operation == null && delay == 0))
      return const SizedBox.shrink();
    final turns = operation == null ? delay : view.remainingTurns(operation);
    final p = PrototypeL10n(context);
    return Positioned(
      top: 1,
      right: 1,
      child: IgnorePointer(
        child: Semantics(
          label:
              '${p.t(operation == null ? 'futureDelay' : 'futurePending')}: $turns',
          child: Container(
            key: ValueKey('future-cargo-${cargoId.value}'),
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
            decoration: BoxDecoration(
              color: operation == null
                  ? const Color(0xFF153E5B)
                  : const Color(0xFF62427C),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  operation == null ? Icons.schedule : Icons.lock_clock,
                  color: Colors.white,
                  size: 12,
                ),
                Text(
                  '$turns',
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FutureMoveControls extends StatelessWidget {
  const FutureMoveControls({
    required this.view,
    required this.enabled,
    required this.onWait,
    required this.onCancel,
    super.key,
  });
  final FutureMovePlayerView view;
  final bool enabled;
  final ValueChanged<bool> onWait;
  final ValueChanged<EntityId> onCancel;
  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context);
    final summary = Text(
      '${p.tr ? 'Gecikmeli yük' : 'Delayed cargo'} · ${view.pending.length}\n'
      '${p.t('futureTurn')}: ${view.turn}',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: Color(0xFFFFEBCD),
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );
    final controls = <Widget>[
      SizedBox(
        width: 56,
        height: 48,
        child: IconButton(
          key: const ValueKey('future-wait'),
          tooltip: p.t('futureWait'),
          onPressed: enabled && view.canWait ? () => onWait(false) : null,
          padding: EdgeInsets.zero,
          iconSize: 32,
          color: const Color(0xFFFFEBCD),
          icon: _FutureActionIcon(
            icon: Icons.hourglass_bottom,
            label: p.tr ? 'Bekle' : 'Wait',
          ),
        ),
      ),
      SizedBox(
        width: 56,
        height: 48,
        child: IconButton(
          key: const ValueKey('future-next'),
          tooltip: p.t('futureNext'),
          onPressed: enabled && view.canWait ? () => onWait(true) : null,
          padding: EdgeInsets.zero,
          iconSize: 32,
          color: const Color(0xFFFFEBCD),
          icon: _FutureActionIcon(
            icon: Icons.fast_forward,
            label: p.tr ? 'İleri' : 'Next',
          ),
        ),
      ),
      SizedBox(
        width: 56,
        height: 48,
        child: PopupMenuButton<EntityId>(
          key: const ValueKey('future-cancel'),
          tooltip: '${p.t('futureCancel')} (${view.cancellationsRemaining})',
          enabled: enabled && view.canCancel,
          padding: EdgeInsets.zero,
          iconSize: 32,
          iconColor: const Color(0xFFFFEBCD),
          icon: _FutureActionIcon(
            icon: Icons.cancel_schedule_send,
            label: p.tr ? 'İptal' : 'Cancel',
          ),
          onSelected: onCancel,
          itemBuilder: (_) => [
            for (final operation in view.pending)
              PopupMenuItem(
                value: operation.id,
                child: Text(
                  '${p.t('futureCancel')} • ${operation.cargoId.value} (${view.remainingTurns(operation)})',
                ),
              ),
          ],
        ),
      ),
    ];
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 7),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF123C57),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE4BF81)),
      ),
      child: LayoutBuilder(
        builder: (context, bounds) {
          // Three 56px actions plus at least 80px for the status. The narrow
          // landscape sidebar scrolls vertically, so let actions wrap there.
          if (bounds.maxWidth >= 248) {
            return Row(
              children: [
                Expanded(child: summary),
                ...controls,
              ],
            );
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(padding: const EdgeInsets.only(top: 4), child: summary),
              Wrap(alignment: WrapAlignment.center, children: controls),
            ],
          );
        },
      ),
    );
  }
}

class _FutureActionIcon extends StatelessWidget {
  const _FutureActionIcon({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17),
        Text(label, style: const TextStyle(fontSize: 9, height: 1)),
      ],
    ),
  );
}
