// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../app_scope.dart';
import '../localization.dart';
import 'components.dart';
import 'harbor_support_page.dart';

/// Saved player progression; the harbor presentation is opt-in.
class PlayerProgressionPanel extends StatefulWidget {
  const PlayerProgressionPanel({this.harborStyle = false, super.key});
  final bool harborStyle;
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
    final animation = widget.harborStyle
        ? MediaQuery.disableAnimationsOf(context)
              ? AnimationStyle.noAnimation
              : const AnimationStyle(duration: Duration(milliseconds: 140))
        : null;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.harborStyle)
          _HarborProgressSummary(xp: xp, progression: p)
        else ...[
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
        ],
        Text(l.progressDevelopment),
        ExpansionTile(
          key: const ValueKey('player-achievements'),
          title: Text(l.progressAchievements),
          expansionAnimationStyle: animation,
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
                    contentPadding: widget.harborStyle ? EdgeInsets.zero : null,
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
          expansionAnimationStyle: animation,
          children: [
            if (_failed) Text(l.progressSaveError),
            for (final r in p.rewards.values.where(
              (r) => r.mode == RewardClaimMode.manual,
            ))
              ListTile(
                contentPadding: widget.harborStyle ? EdgeInsets.zero : null,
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
                  child: Text(r.claimed ? l.progressClaimed : l.progressClaim),
                ),
              ),
          ],
        ),
        ExpansionTile(
          key: const ValueKey('player-records'),
          title: Text(l.progressRecords),
          expansionAnimationStyle: animation,
          children: [
            for (final r in p.recent)
              ListTile(
                contentPadding: widget.harborStyle ? EdgeInsets.zero : null,
                title: Text('${l.progressScore}: ${r.score}'),
                subtitle: Text(
                  'v${r.policyVersion} / ${r.metrics[PlayerMetric.waves] ?? 0}',
                ),
              ),
          ],
        ),
      ],
    );
    return widget.harborStyle
        ? HarborSupportPanel(padding: 12, child: content)
        : GameCard(child: content);
  }
}

/// All values originate in the saved model, never in the visual reference.
class _HarborProgressSummary extends StatelessWidget {
  const _HarborProgressSummary({required this.xp, required this.progression});

  final XpView xp;
  final PlayerProgression progression;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final threshold = xp.nextThreshold;
    final unlocked = progression.achievements.values
        .where((a) => a.unlocked)
        .length;
    final unclaimed = progression.rewards.values
        .where((r) => !r.claimed)
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.workspace_premium_rounded,
              color: HarborSupportColors.gold,
              size: 32,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${l.progressLevel}: ${xp.level}',
                    key: const ValueKey('player-level'),
                    style: const TextStyle(
                      color: HarborSupportColors.text,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${l.progressXp}: ${xp.total}${threshold == null ? '' : ' / $threshold'}',
                    key: const ValueKey('player-xp'),
                    style: const TextStyle(color: HarborSupportColors.gold),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: xp.fraction,
            minHeight: 10,
            color: HarborSupportColors.gold,
            backgroundColor: HarborSupportColors.deep,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          xp.atMaximum ? l.progressMaximum : l.progressNext(xp.remaining),
          style: const TextStyle(color: HarborSupportColors.muted),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, bounds) {
            final scale = MediaQuery.textScalerOf(context).scale(14);
            final columns = bounds.maxWidth >= 270 && scale <= 17 ? 3 : 1;
            final width = (bounds.maxWidth - (columns - 1) * 6) / columns;
            return Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _ProgressStat(
                  width: width,
                  icon: Icons.monetization_on_outlined,
                  label: '${l.progressCurrency}: ${progression.wallet.balance}',
                  textKey: const ValueKey('player-wallet'),
                ),
                _ProgressStat(
                  width: width,
                  icon: Icons.emoji_events_outlined,
                  label: '${l.progressAchievements}: $unlocked',
                  textKey: const ValueKey('profile-unlocked-achievements'),
                ),
                _ProgressStat(
                  width: width,
                  icon: Icons.card_giftcard_rounded,
                  label: Localizations.localeOf(context).languageCode == 'tr'
                      ? 'Alınmamış ödüller: $unclaimed'
                      : 'Unclaimed rewards: $unclaimed',
                  textKey: const ValueKey('profile-unclaimed-rewards'),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _ProgressStat extends StatelessWidget {
  const _ProgressStat({
    required this.width,
    required this.icon,
    required this.label,
    required this.textKey,
  });

  final double width;
  final IconData icon;
  final String label;
  final Key textKey;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: HarborSupportColors.deep,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Icon(icon, color: HarborSupportColors.gold, size: 24),
            const SizedBox(height: 4),
            Text(
              label,
              key: textKey,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    ),
  );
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
