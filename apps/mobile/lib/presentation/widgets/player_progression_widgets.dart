// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../app_scope.dart';
import '../localization.dart';
import 'components.dart';
import 'harbor_final_art.dart';
import 'harbor_support_page.dart';

/// Saved player progression; the harbor presentation is opt-in.
class PlayerProgressionPanel extends StatefulWidget {
  const PlayerProgressionPanel({
    this.harborStyle = false,
    this.showSummary = true,
    this.showDetails = true,
    super.key,
  });
  final bool harborStyle;
  final bool showSummary;
  final bool showDetails;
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
    final detailBorder = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: HarborSupportColors.gold),
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showSummary) ...[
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
            Text(
              xp.atMaximum ? l.progressMaximum : l.progressNext(xp.remaining),
            ),
            Text(
              '${l.progressCurrency}: ${p.wallet.balance}',
              key: const ValueKey('player-wallet'),
            ),
          ],
        ],
        if (widget.showDetails) ...[
          if (!widget.showSummary) ...[
            HarborSupportPanel(
              padding: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${l.progressCurrency}: ${p.wallet.balance}',
                    key: const ValueKey('player-wallet'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: HarborSupportColors.gold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${Localizations.localeOf(context).languageCode == 'tr' ? 'Alınmamış ödüller' : 'Unclaimed rewards'}: ${p.rewards.values.where((r) => !r.claimed).length}',
                    key: const ValueKey('profile-unclaimed-rewards'),
                  ),
                  const SizedBox(height: 6),
                  Text(l.progressDevelopment),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ] else
            Text(l.progressDevelopment),
          ExpansionTile(
            key: const ValueKey('player-achievements'),
            shape: widget.harborStyle ? detailBorder : null,
            collapsedShape: widget.harborStyle ? detailBorder : null,
            backgroundColor: widget.harborStyle
                ? HarborSupportColors.panel
                : null,
            collapsedBackgroundColor: widget.harborStyle
                ? HarborSupportColors.panel
                : null,
            childrenPadding: widget.harborStyle
                ? const EdgeInsets.fromLTRB(12, 0, 12, 10)
                : EdgeInsets.zero,
            title: Text(l.progressAchievements),
            leading: widget.harborStyle
                ? const Icon(
                    Icons.emoji_events_outlined,
                    color: HarborSupportColors.gold,
                  )
                : null,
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
                      contentPadding: widget.harborStyle
                          ? EdgeInsets.zero
                          : null,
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
          if (widget.harborStyle) const SizedBox(height: 8),
          ExpansionTile(
            key: const ValueKey('player-rewards'),
            shape: widget.harborStyle ? detailBorder : null,
            collapsedShape: widget.harborStyle ? detailBorder : null,
            backgroundColor: widget.harborStyle
                ? HarborSupportColors.panel
                : null,
            collapsedBackgroundColor: widget.harborStyle
                ? HarborSupportColors.panel
                : null,
            childrenPadding: widget.harborStyle
                ? const EdgeInsets.fromLTRB(12, 0, 12, 10)
                : EdgeInsets.zero,
            title: Text(l.progressRewards),
            leading: widget.harborStyle
                ? const Icon(
                    Icons.card_giftcard_rounded,
                    color: HarborSupportColors.gold,
                  )
                : null,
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
                    child: Text(
                      r.claimed ? l.progressClaimed : l.progressClaim,
                    ),
                  ),
                ),
            ],
          ),
          if (widget.harborStyle) const SizedBox(height: 8),
          ExpansionTile(
            key: const ValueKey('player-records'),
            shape: widget.harborStyle ? detailBorder : null,
            collapsedShape: widget.harborStyle ? detailBorder : null,
            backgroundColor: widget.harborStyle
                ? HarborSupportColors.panel
                : null,
            collapsedBackgroundColor: widget.harborStyle
                ? HarborSupportColors.panel
                : null,
            childrenPadding: widget.harborStyle
                ? const EdgeInsets.fromLTRB(12, 0, 12, 10)
                : EdgeInsets.zero,
            title: Text(l.progressRecords),
            leading: widget.harborStyle
                ? const Icon(
                    Icons.history_rounded,
                    color: HarborSupportColors.gold,
                  )
                : null,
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
      ],
    );
    return widget.harborStyle
        ? widget.showDetails
              ? widget.showSummary
                    ? HarborSupportPanel(padding: 12, child: content)
                    : content
              : HarborFinalFrame(
                  radius: 18,
                  shadow: false,
                  padding: const EdgeInsets.all(8),
                  child: content,
                )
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
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    final ports = progression.statistics[PlayerMetric.ports] ?? 0;
    final puzzles = progression.statistics[PlayerMetric.uniqueLevels] ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const HarborFinalFrame(
              radius: 13,
              padding: EdgeInsets.all(4),
              child: Icon(
                Icons.workspace_premium_rounded,
                color: HarborFinalPalette.gold,
                size: 29,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    runSpacing: 3,
                    spacing: 8,
                    children: [
                      Text(
                        '${tr ? 'Seviye' : 'Level'} ${xp.level}',
                        key: const ValueKey('player-level'),
                        style: const TextStyle(
                          color: HarborFinalPalette.cream,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        '${xp.total}${threshold == null ? '' : ' / $threshold'} XP',
                        key: const ValueKey('player-xp'),
                        style: const TextStyle(
                          color: HarborFinalPalette.gold,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  HarborFinalProgress(
                    value: xp.fraction,
                    complete: xp.atMaximum,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          xp.atMaximum ? l.progressMaximum : l.progressNext(xp.remaining),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: HarborSupportColors.muted,
            fontSize: 11,
          ),
        ),
        const Divider(color: HarborFinalPalette.gold, height: 18),
        LayoutBuilder(
          builder: (context, bounds) {
            final scale = MediaQuery.textScalerOf(context).scale(14);
            final columns = bounds.maxWidth >= 250 && scale <= 17 ? 3 : 1;
            final width = (bounds.maxWidth - (columns - 1) * 6) / columns;
            return Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _ProgressStat(
                  width: width,
                  icon: Icons.anchor_rounded,
                  label: tr ? 'Limanlar' : 'Ports',
                  value: '$ports',
                  textKey: const ValueKey('profile-completed-ports'),
                ),
                _ProgressStat(
                  width: width,
                  icon: Icons.extension_rounded,
                  label: tr ? 'Bulmacalar' : 'Puzzles',
                  value: '$puzzles',
                  textKey: const ValueKey('profile-completed-puzzles'),
                ),
                _ProgressStat(
                  width: width,
                  icon: Icons.emoji_events_outlined,
                  label: l.progressAchievements,
                  value: '$unlocked',
                  textKey: const ValueKey('profile-unlocked-achievements'),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ProgressStat extends StatelessWidget {
  const _ProgressStat({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    required this.textKey,
  });

  final double width;
  final IconData icon;
  final String label;
  final String value;
  final Key textKey;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: HarborSupportColors.gold, size: 24),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12,
            color: HarborSupportColors.muted,
          ),
        ),
        Text(
          value,
          key: textKey,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: HarborSupportColors.text,
          ),
        ),
      ],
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
