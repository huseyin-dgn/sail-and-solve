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
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${p.t('futureTurn')}: ${view.turn}  •  ${p.t('futurePending')}: ${view.pending.length}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
          IconButton(
            key: const ValueKey('future-wait'),
            tooltip: p.t('futureWait'),
            onPressed: enabled && view.canWait ? () => onWait(false) : null,
            icon: const Icon(Icons.hourglass_bottom),
          ),
          IconButton(
            key: const ValueKey('future-next'),
            tooltip: p.t('futureNext'),
            onPressed: enabled && view.canWait ? () => onWait(true) : null,
            icon: const Icon(Icons.fast_forward),
          ),
          PopupMenuButton<EntityId>(
            key: const ValueKey('future-cancel'),
            tooltip: '${p.t('futureCancel')} (${view.cancellationsRemaining})',
            enabled: enabled && view.canCancel,
            icon: const Icon(Icons.cancel_schedule_send),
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
        ],
      ),
    );
  }
}
