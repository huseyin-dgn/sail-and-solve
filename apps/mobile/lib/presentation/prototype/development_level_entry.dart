// SDK compatibility export, consistent with the existing app.
import 'package:flutter/foundation.dart' show kDebugMode;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'prototype_l10n.dart';

/// Explicit development entry, separate from authored production chapter data.
class DevelopmentLevelEntry extends StatelessWidget {
  const DevelopmentLevelEntry({super.key});
  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return const SizedBox.shrink();
    final p = PrototypeL10n(context);
    return Container(
      margin: const EdgeInsets.only(top: 22),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF2D4),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.anchor_rounded, size: 36, color: Color(0xFF123E53)),
          const SizedBox(height: 10),
          Text(
            '${p.t('arenaBadge')} - ${p.t('arenaTitle')}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(p.t('description'), textAlign: TextAlign.center),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => Navigator.pushNamed(context, '/prototype'),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(p.t('play')),
          ),
        ],
      ),
    );
  }
}
