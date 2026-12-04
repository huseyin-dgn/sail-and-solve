// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../app_scope.dart';
import '../localization.dart';
import 'components.dart';

/// Minimal functional content in existing components; no new visual theme.
class PlayerProgressionPanel extends StatefulWidget {
  const PlayerProgressionPanel({super.key});
  @override
  State<PlayerProgressionPanel> createState() => _PlayerProgressionPanelState();
}

class _PlayerProgressionPanelState extends State<PlayerProgressionPanel> {
  String? _claiming;
  bool _failed = false;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = context.l10n;
    PlayerProgression p;
    try {
      p = app.playerProgression;
    } catch (_) {
      return Text(l.progressSaveError);
    }
    final xp = app.playerXp;
    return GameCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${l.progressLevel}: ${xp.level}',
            key: const ValueKey('player-level'),
          ),
          Text(
            '${l.progressXp}: ${xp.total}',
            key: const ValueKey('player-xp'),
          ),
          LinearProgressIndicator(value: xp.fraction),
          Text(xp.atMaximum ? l.progressMaximum : l.progressNext(xp.remaining)),
          Text(
            '${l.progressCurrency}: ${p.wallet.balance}',
            key: const ValueKey('player-wallet'),
          ),
          Text(l.progressDevelopment),
          ExpansionTile(
            key: const ValueKey('player-achievements'),
            title: Text(l.progressAchievements),
            children: [
              for (final d in app.progressionPolicy.catalog.definitions)
                Builder(
                  builder: (context) {
                    final progress =
                        p.achievements[d.id] ??
                        const AchievementProgress(0, null);
                    final view = AchievementView(
                      d,
                      progress,
                      claimable: p.rewards.values.any(
                        (r) =>
                            r.source == RewardSource.achievement &&
                            r.sourceId == d.id &&
                            !r.claimed,
                      ),
                      claimed: p.rewards.values.any(
                        (r) =>
                            r.source == RewardSource.achievement &&
                            r.sourceId == d.id &&
                            r.claimed,
                      ),
                    );
                    return ListTile(
                      title: Text(
                        view.hidden
                            ? l.progressHidden
                            : l.progressAchievementName(view.titleKey!),
                      ),
                      subtitle: view.hidden
                          ? null
                          : Text(
                              '${l.progressAchievementDescription(view.descriptionKey!)}\n${view.value}/${view.target}',
                            ),
                      trailing: view.unlocked ? const Icon(Icons.check) : null,
                    );
                  },
                ),
            ],
          ),
          ExpansionTile(
            key: const ValueKey('player-rewards'),
            title: Text(l.progressRewards),
            children: [
              if (_failed) Text(l.progressSaveError),
              for (final r in p.rewards.values.where(
                (r) => r.mode == RewardClaimMode.manual,
              ))
                ListTile(
                  title: Text(
                    l.progressRewardTotals(r.bundle.xp, r.bundle.currency),
                  ),
                  trailing: TextButton(
                    key: ValueKey('claim-${r.claimId}'),
                    onPressed: r.claimed || _claiming != null
                        ? null
                        : () async {
                            setState(() {
                              _claiming = r.claimId;
                              _failed = false;
                            });
                            try {
                              await app.claimPlayerReward(r.claimId);
                            } catch (_) {
                              if (mounted) setState(() => _failed = true);
                            } finally {
                              if (mounted) setState(() => _claiming = null);
                            }
                          },
                    child: Text(
                      r.claimed ? l.progressClaimed : l.progressClaim,
                    ),
                  ),
                ),
            ],
          ),
          ExpansionTile(
            key: const ValueKey('player-records'),
            title: Text(l.progressRecords),
            children: [
              for (final r in p.recent)
                ListTile(
                  title: Text('${l.progressScore}: ${r.score}'),
                  subtitle: Text(
                    'v${r.policyVersion} / ${r.metrics[PlayerMetric.waves] ?? 0}',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class PlayerSettlementSummary extends StatelessWidget {
  const PlayerSettlementSummary({
    required this.settlement,
    required this.saved,
    super.key,
  });
  final PlayerSettlement? settlement;
  final bool saved;
  @override
  Widget build(BuildContext context) {
    final s = settlement, l = context.l10n;
    if (!saved || s == null) return const SizedBox.shrink();
    final endless = s.endlessResult;
    final previous = endless == null
        ? null
        : s
              .before
              .records[endless.comparisonKey]?[PersonalRecordKind.score]
              ?.score;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l.progressRewardTotals(s.xpAward.amount, s.currency),
          key: const ValueKey('player-result-reward'),
        ),
        Text('${l.progressLevel}: ${s.xpAward.after.level}'),
        if (s.after.rewards.values.any((r) => !r.claimed))
          Text(
            '${l.progressRewards}: ${s.after.rewards.values.where((r) => !r.claimed).length}',
          ),
        for (final id in s.newAchievements)
          Text(l.progressAchievementName('achievement_$id')),
        if (endless != null) ...[
          Text(
            '${l.progressScore}: ${endless.score}',
            key: const ValueKey('endless-player-score'),
          ),
          if (previous != null) Text('${l.progressPreviousRecord}: $previous'),
          if (s.newRecords.contains(PersonalRecordKind.score))
            Text(l.progressNewRecord),
        ],
      ],
    );
  }
}
