// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

/// Cumulative values remain correct after archival; no departed manifests are
/// reconstructed from summaries and no rewards are inferred from these totals.
class QuaysideEndlessStatistics extends StatelessWidget {
  const QuaysideEndlessStatistics({required this.state, super.key});
  final GameState state;
  @override
  Widget build(BuildContext context) {
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    final stats = EndlessStatistics(state);
    final seconds = stats.activeMilliseconds ~/ 1000;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${tr ? "Gönderilen yük" : "Shipped cargo"}: ${stats.physicalShipped}',
        ),
        Text(
          '${tr ? "Ayrılan gemi" : "Departed ships"}: ${stats.departedShips}',
        ),
        Text(
          '${tr ? "Tamamlanan dalga" : "Completed waves"}: ${stats.completedWaves}',
        ),
        Text('${tr ? "Aşama" : "Stage"}: ${stats.stage + 1}'),
        Text(
          '${tr ? "Etkin süre" : "Active time"}: ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
        ),
      ],
    );
  }
}
