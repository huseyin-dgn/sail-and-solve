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
          ListTile(
            title: Text(
              Localizations.localeOf(context).languageCode == 'tr'
                  ? 'Uzaktan içerik paketleri'
                  : 'Remote content packs',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pushNamed(context, '/remote-content'),
          ),
          for (final level in campaign.levels.where(
            (level) =>
                level.order < app.remoteConfig.betaVisible ||
                campaign.completed(progress, level),
          ))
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
