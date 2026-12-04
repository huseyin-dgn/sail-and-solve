// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../development/beta_campaign.dart';
import '../app_scope.dart';
import '../localization.dart';
import 'journey_screens.dart';

class BetaContentScreen extends StatelessWidget {
  const BetaContentScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), campaign = BetaCampaign.catalog;
    final progress = app.journeyProgress(campaign);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.betaContent)),
      body: ListView(
        children: [
          for (final level in campaign.levels)
            ListTile(
              title: Text('${context.l10n.betaLevel} ${level.order + 1}'),
              subtitle: Text(
                '${context.l10n.betaDifficulty} · ${progress.bestStars(level) ?? 0}/3',
              ),
              enabled: campaign.unlocked(progress, level.id),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      JourneyPlayScreen(app: app, levelId: level.id),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
