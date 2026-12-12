// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/journey_controller.dart';
import '../journey/journey_geography.dart';
import '../localization.dart';
import '../prototype/harbor_scene_style.dart';
import '../prototype/prototype_l10n.dart';
import 'harbor_approved_art.dart';
import 'harbor_celebration.dart';
import 'harbor_reward_art.dart';
import 'harbor_stage.dart';

const _navy = Color(0xFF103E61);
const _deep = Color(0xFF082B49);
const _gold = Color(0xFFF1C16A);
const _cream = Color(0xFFFFEBC8);
const _ink = Color(0xFF163650);
const _red = Color(0xFFAD362F);

/// A presentation projection of already-persisted results. No reward grants,
/// save mutations, unlock commands or new campaign identities live here.
final class JourneyMilestoneArtData {
  const JourneyMilestoneArtData({
    required this.region,
    required this.name,
    required this.completed,
    required this.total,
    required this.stars,
    required this.maximumStars,
    required this.goals,
    required this.ships,
    required this.moves,
    required this.milliseconds,
    this.asset,
    this.planned = 0,
  });
  final bool region;
  final String name;
  final int completed, total, stars, maximumStars, goals, ships, moves, planned;
  final int? milliseconds;
  final String? asset;

  /// Show a milestone only when the current saved win crosses its completion
  /// boundary for the first time. Replays cannot grant or repeat a milestone.
  static bool newlyComplete(
    JourneyCampaign campaign,
    JourneyProgress progress,
    JourneyLevelResult result,
    List<JourneyLevel> levels,
  ) {
    if (!result.won ||
        progress.campaignId != campaign.id ||
        !progress.records.containsKey(result.attemptId) ||
        levels.isEmpty) {
      return false;
    }
    final versions = {for (final level in levels) level.id: level.version};
    if (versions[result.levelId] != result.levelVersion) return false;
    final completed = <EntityId>{};
    for (final record in progress.records.values) {
      if (!record.won || versions[record.levelId] != record.levelVersion) {
        continue;
      }
      if (record.levelId == result.levelId &&
          record.attemptId != result.attemptId) {
        return false;
      }
      completed.add(record.levelId);
    }
    return completed.length == versions.length;
  }

  static JourneyMilestoneArtData summarize({
    required JourneyProgress progress,
    required List<JourneyLevel> levels,
    required bool region,
    required String name,
    String? asset,
    int planned = 0,
  }) {
    // Use one actual winning attempt per level (fewest moves, then time).
    // Stars are the saved best stars; attempts and replays are not summed twice.
    final byId = {for (final level in levels) level.id: level};
    final best = <EntityId, JourneyLevelResult>{};
    final bestStars = <EntityId, int>{};
    for (final record in progress.records.values) {
      if (!record.won || byId[record.levelId]?.version != record.levelVersion) {
        continue;
      }
      final award = record.stars;
      final policy = byId[record.levelId]!.stars;
      if (award != null &&
          (policy == null || award.policyVersion == policy.version) &&
          award.count > (bestStars[record.levelId] ?? 0)) {
        bestStars[record.levelId] = award.count;
      }
      final previous = best[record.levelId];
      if (previous == null ||
          record.moves < previous.moves ||
          (record.moves == previous.moves &&
              record.activeMilliseconds != null &&
              (previous.activeMilliseconds == null ||
                  record.activeMilliseconds! < previous.activeMilliseconds!))) {
        best[record.levelId] = record;
      }
    }
    var goals = 0, ships = 0, moves = 0, time = 0;
    var timeKnown = best.isNotEmpty;
    for (final record in best.values) {
      goals += record.completedGoals;
      ships += record.mechanicStats['departedShips'] ?? 0;
      moves += record.moves;
      if (record.activeMilliseconds == null) {
        timeKnown = false;
      } else {
        time += record.activeMilliseconds!;
      }
    }
    return JourneyMilestoneArtData(
      region: region,
      name: name,
      completed: best.length,
      total: levels.length,
      stars: bestStars.values.fold(0, (n, stars) => n + stars),
      maximumStars:
          levels.where((level) => level.stars != null).length *
          JourneyStarAward.maximum,
      goals: goals,
      ships: ships,
      moves: moves,
      milliseconds: timeKnown ? time : null,
      asset: asset,
      planned: planned,
    );
  }
}

/// ART-17–20: one responsive result stage, with a chapter result followed by
/// newly completed campaign-port and geographic-region summaries, if any.
class JourneyResultArt extends StatefulWidget {
  const JourneyResultArt({
    required this.controller,
    required this.levelName,
    required this.onExit,
    super.key,
  });
  final JourneyController controller;
  final String levelName;
  final VoidCallback onExit;

  @override
  State<JourneyResultArt> createState() => _JourneyResultArtState();
}

class _JourneyResultArtState extends State<JourneyResultArt> {
  int _page = 0;
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String _time(int? ms) {
    if (ms == null) return '—';
    final seconds = ms ~/ 1000;
    final hours = seconds ~/ 3600;
    final minutes = (seconds ~/ 60 % 60).toString().padLeft(2, '0');
    final remainder = (seconds % 60).toString().padLeft(2, '0');
    return '${hours > 0 ? '$hours:' : ''}$minutes:$remainder';
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller, p = PrototypeL10n(context), tr = p.tr;
    String local(String turkish, String english) => tr ? turkish : english;
    final attempt = c.launch.attempt;
    final level = attempt.level;
    final result = attempt.finish(c.harbor.state);
    final saved = c.saveStatus == JourneySaveStatus.saved && c.validOwner;
    final failed = c.saveStatus == JourneySaveStatus.failed;
    final locationId = journeyLevelLocations[level.id.value];
    JourneyRegion? region;
    JourneyLocation? location;
    if (locationId != null) {
      for (final candidate in journeyRegions) {
        for (final entry in candidate.locations) {
          if (entry.id == locationId) {
            region = candidate;
            location = entry;
            break;
          }
        }
        if (location != null) break;
      }
    }
    final pages = <JourneyMilestoneArtData>[];
    if (saved && result.won) {
      final progress = c.progress;
      final port = c.campaign.ports
          .where((port) => port.id == level.portId)
          .firstOrNull;
      final portLevels = c.campaign
          .levelsInPort(level.portId)
          .where((entry) => entry.status != JourneyContentStatus.unavailable)
          .toList();
      if (port != null &&
          JourneyMilestoneArtData.newlyComplete(
            c.campaign,
            progress,
            result,
            portLevels,
          )) {
        pages.add(
          JourneyMilestoneArtData.summarize(
            progress: progress,
            levels: portLevels,
            region: false,
            name: p.t(port.nameKey),
            asset: location?.sceneAsset,
          ),
        );
      }
      if (region != null) {
        final data = JourneyRegionProgress(region, c.campaign, progress);
        final levels = data.levels
            .where((entry) => entry.status != JourneyContentStatus.unavailable)
            .toList();
        if (JourneyMilestoneArtData.newlyComplete(
          c.campaign,
          progress,
          result,
          levels,
        )) {
          pages.add(
            JourneyMilestoneArtData.summarize(
              progress: progress,
              levels: levels,
              region: true,
              name: region.title.resolve(tr),
              asset: region.coverAsset,
              planned: data.planned,
            ),
          );
        }
      }
    }
    final page = _page > pages.length ? pages.length : _page;
    final milestone = page == 0 ? null : pages[page - 1];
    final lost = !result.won;
    final accent = lost ? _red : _navy;
    final title = milestone == null
        ? (lost
              ? local('BÖLÜM TAMAMLANAMADI', 'LEVEL FAILED')
              : local('BÖLÜM TAMAMLANDI!', 'LEVEL COMPLETED!'))
        : milestone.region
        ? local('BÖLGE ROTASI TAMAMLANDI!', 'REGION ROUTE COMPLETED!')
        : local('LİMAN TAMAMLANDI!', 'PORT COMPLETED!');
    final summary = milestone == null
        ? local('Sefer özeti', 'Voyage summary')
        : milestone.region
        ? local('Bölge özeti', 'Region summary')
        : local('Liman özeti', 'Port summary');
    final metrics = <(IconData, String, String)>[
      if (milestone != null)
        (
          Icons.flag_rounded,
          local('Tamamlanan bölüm', 'Completed levels'),
          '${milestone.completed} / ${milestone.total}',
        ),
      (
        Icons.inventory_2_rounded,
        local('Yük hedefleri', 'Cargo goals'),
        milestone == null
            ? '${result.completedGoals} / ${result.initialGoals}'
            : '${milestone.goals}',
      ),
      (
        Icons.directions_boat_rounded,
        local('Ayrılan gemiler', 'Departed ships'),
        '${milestone?.ships ?? result.mechanicStats['departedShips'] ?? 0}',
      ),
      (
        Icons.swap_horiz_rounded,
        local('Yapılan hamle', 'Moves used'),
        '${milestone?.moves ?? result.moves}',
      ),
      (
        Icons.timer_outlined,
        local('Süre', 'Time'),
        _time(
          milestone == null
              ? result.activeMilliseconds
              : milestone.milliseconds,
        ),
      ),
    ];
    final nextMilestone = page < pages.length;
    final next = c.next;
    void replay() {
      if (c.validOwner &&
          c.saveStatus == JourneySaveStatus.saved &&
          c.harbor.state.sessionId == attempt.sessionId &&
          c.harbor.state.isTerminal) {
        c.restart();
      }
    }

    final canContinue = saved && (nextMilestone || next != null);
    void forward() {
      if (!c.validOwner ||
          c.saveStatus != JourneySaveStatus.saved ||
          c.harbor.state.sessionId != attempt.sessionId)
        return;
      if (nextMilestone) {
        setState(() => _page = page + 1);
        if (_scroll.hasClients) _scroll.jumpTo(0);
      } else if (c.next != null) {
        c.advance();
      }
    }

    final reason = p.t(
      c.harbor.outcome.reason == GameOutcomeReason.timeLimitReached
          ? 'journeyTimeExpired'
          : c.harbor.outcome.reason == GameOutcomeReason.moveLimitReached
          ? 'limit'
          : 'noMoves',
    );
    final settlement = saved ? c.settlement : null;
    return ColoredBox(
      color: _deep,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final width = harborStageWidth(bounds);
          return Center(
            child: SizedBox(
              width: width,
              height: bounds.maxHeight,
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const FinalArtBackdrop(),
                    HarborResultLayout(
                      controller: _scroll,
                      scrollKey: const ValueKey('journey-result-scroll'),
                      content: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Center(child: HarborPageLogo(height: 38)),
                          const SizedBox(height: 4),
                          _TitlePlaque(
                            title: title,
                            accent: accent,
                            icon: lost
                                ? Icons.warning_amber_rounded
                                : milestone?.region == true
                                ? Icons.public_rounded
                                : milestone != null
                                ? Icons.anchor_rounded
                                : Icons.emoji_events_rounded,
                          ),
                          if (milestone == null && result.stars != null) ...[
                            const SizedBox(height: 6),
                            Center(
                              child: result.stars!.count > 0
                                  ? HarborRatingStars(
                                      key: const ValueKey('journey-stars'),
                                      stars: result.stars!.count,
                                      size: 34,
                                    )
                                  : Text(
                                      local('Yıldızlar: 0/3', 'Stars: 0/3'),
                                      key: const ValueKey('journey-stars'),
                                      style: const TextStyle(
                                        color: _cream,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ],
                          if (milestone != null &&
                              milestone.maximumStars > 0) ...[
                            const SizedBox(height: 6),
                            Text(
                              '★  ${milestone.stars} / ${milestone.maximumStars}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: _gold,
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          _Paper(
                            child: Row(
                              children: [
                                if ((milestone == null
                                        ? location?.sceneAsset
                                        : milestone.asset)
                                    case final asset?) ...[
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(9),
                                    child: Image.asset(
                                      asset,
                                      width: 64,
                                      height: 48,
                                      fit: BoxFit.cover,
                                      cacheWidth: 240,
                                      filterQuality: FilterQuality.low,
                                      excludeFromSemantics: true,
                                      errorBuilder: (_, error, stack) =>
                                          const SizedBox(
                                            width: 64,
                                            height: 48,
                                            child: Icon(
                                              Icons.anchor_rounded,
                                              color: _navy,
                                            ),
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                ] else ...[
                                  const Icon(
                                    Icons.anchor_rounded,
                                    color: _navy,
                                    size: 30,
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        milestone?.name ??
                                            location?.name.resolve(tr) ??
                                            widget.levelName,
                                        key: const ValueKey(
                                          'journey-result-location',
                                        ),
                                        style: const TextStyle(
                                          color: _ink,
                                          fontSize: 19,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      Text(
                                        milestone == null
                                            ? '${local('Bölüm', 'Level')} ${level.order + 1}'
                                            : milestone.region
                                            ? local(
                                                'Mevcut oynanabilir rota',
                                                'Currently playable route',
                                              )
                                            : local(
                                                'Kampanya limanı',
                                                'Campaign port',
                                              ),
                                        style: const TextStyle(
                                          color: _ink,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (lost) ...[
                            const SizedBox(height: 8),
                            _Paper(
                              child: Text(
                                reason,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: _red,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          _Paper(
                            heading: summary,
                            child: Column(
                              children: [
                                HarborResultMetricGrid(metrics: metrics),
                                if (milestone != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    local(
                                      'Her bölümün en az hamleli kayıtlı galibiyeti; yıldızlar en iyi sonuçlardan.',
                                      'One saved lowest-move win per level; stars use best results.',
                                    ),
                                    style: const TextStyle(
                                      color: _ink,
                                      fontSize: 11,
                                    ),
                                  ),
                                  if (milestone.region && milestone.planned > 0)
                                    Text(
                                      local(
                                        '${milestone.planned} konum henüz planlanıyor.',
                                        '${milestone.planned} locations are still planned.',
                                      ),
                                      style: const TextStyle(
                                        color: _ink,
                                        fontSize: 11,
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          _Paper(
                            heading: local(
                              'Kazanılan ödüller',
                              'Rewards earned',
                            ),
                            child: Column(
                              children: [
                                if (milestone == null &&
                                    settlement != null) ...[
                                  _RewardStrip(settlement: settlement, tr: tr),
                                ] else
                                  Text(
                                    milestone != null
                                        ? local(
                                            'Bölüm ödülleri önceki ekranda gösterildi.',
                                            'Level rewards were shown on the previous screen.',
                                          )
                                        : local(
                                            'Henüz doğrulanmış ödül yok.',
                                            'No confirmed reward yet.',
                                          ),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: _ink,
                                      fontSize: 13,
                                    ),
                                  ),
                                if (milestone == null)
                                  Text(
                                    p.t(switch (c.saveStatus) {
                                      JourneySaveStatus.saving =>
                                        'journeySaving',
                                      JourneySaveStatus.failed =>
                                        'journeySaveFailed',
                                      JourneySaveStatus.saved => 'journeySaved',
                                      _ => 'journeySaving',
                                    }),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: failed ? _red : _ink,
                                      fontSize: 12,
                                    ),
                                  ),
                                if (failed)
                                  TextButton(
                                    key: const ValueKey('journey-retry-save'),
                                    onPressed: c.retrySave,
                                    child: Text(p.t('journeyRetry')),
                                  ),
                              ],
                            ),
                          ),
                          if (saved && c.campaign.complete(c.progress))
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                p.t('journeyFinished'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: _cream,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                      actions: LayoutBuilder(
                        builder: (context, actions) {
                          final exitButton = FinalArtButton(
                            actionKey: const ValueKey('dense-menu'),
                            icon: Icons.map_rounded,
                            label: p.t('journeyLevels'),
                            onPressed: c.saveStatus == JourneySaveStatus.saving
                                ? null
                                : widget.onExit,
                          );
                          final primary = canContinue
                              ? FinalArtButton(
                                  actionKey: ValueKey(
                                    next != null
                                        ? 'journey-next'
                                        : 'journey-milestone-next',
                                  ),
                                  primary: true,
                                  icon: Icons.arrow_forward_rounded,
                                  onPressed: forward,
                                  label: nextMilestone
                                      ? (pages[page].region
                                            ? local(
                                                'Bölge sonucu',
                                                'Region result',
                                              )
                                            : local(
                                                'Liman sonucu',
                                                'Port result',
                                              ))
                                      : p.t('journeyNext'),
                                )
                              : lost
                              ? FinalArtButton(
                                  actionKey: const ValueKey('dense-restart'),
                                  label: p.t('restart'),
                                  icon: Icons.restart_alt_rounded,
                                  onPressed: saved ? replay : null,
                                )
                              : null;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (primary == null)
                                exitButton
                              else if (actions.maxWidth < 330 ||
                                  MediaQuery.textScalerOf(context).scale(14) >
                                      18) ...[
                                primary,
                                const SizedBox(height: 8),
                                exitButton,
                              ] else
                                Row(
                                  children: [
                                    Expanded(child: exitButton),
                                    const SizedBox(width: 8),
                                    Expanded(child: primary),
                                  ],
                                ),
                              // Keep the existing replay action available on a saved win.
                              if (!lost && milestone == null) ...[
                                const SizedBox(height: 6),
                                FinalArtButton(
                                  actionKey: const ValueKey('dense-restart'),
                                  label: p.t('restart'),
                                  icon: Icons.restart_alt_rounded,
                                  onPressed: saved ? replay : null,
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TitlePlaque extends StatelessWidget {
  const _TitlePlaque({
    required this.title,
    required this.accent,
    required this.icon,
  });
  final String title;
  final Color accent;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (icon == Icons.emoji_events_rounded)
        const HarborCompletionEmblem()
      else
        Padding(
          padding: const EdgeInsets.all(12),
          child: Icon(icon, color: _gold, size: 64),
        ),
      const SizedBox(height: 3),
      FinalArtHeading(
        text: title,
        textKey: const ValueKey('dense-result'),
        large: true,
      ),
    ],
  );
}

class _Paper extends StatelessWidget {
  const _Paper({this.heading, required this.child});
  final String? heading;
  final Widget child;
  @override
  Widget build(BuildContext context) => FinalArtFrame(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (heading != null) ...[
          FinalArtHeading(text: heading!),
          const SizedBox(height: 9),
        ],
        DefaultTextStyle.merge(
          style: const TextStyle(color: _ink),
          child: child,
        ),
      ],
    ),
  );
}

/// Rewards come only from the persisted settlement.
class _RewardStrip extends StatelessWidget {
  const _RewardStrip({required this.settlement, required this.tr});
  final PlayerSettlement settlement;
  final bool tr;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = settlement;
    return HarborCelebration(
      child: Column(
        children: [
          Semantics(
            label: l.progressRewardTotals(s.xpAward.amount, s.currency),
            key: const ValueKey('player-result-reward'),
            child: ExcludeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _RewardBadge(
                      icon: Icons.toll_rounded,
                      label: tr ? 'Liman parası' : 'Harbor credits',
                      value: '+${s.currency}',
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _RewardBadge(
                      icon: Icons.star_rounded,
                      label: tr ? 'Deneyim (XP)' : 'Experience (XP)',
                      value: '+${s.xpAward.amount}',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${l.progressLevel}: ${s.xpAward.after.level}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: _ink),
          ),
          if (s.after.rewards.values.any((reward) => !reward.claimed))
            Text(
              '${tr ? 'Toplam bekleyen ödül' : 'Total pending rewards'}: ${s.after.rewards.values.where((reward) => !reward.claimed).length}',
              textAlign: TextAlign.center,
            ),
          if (s.newAchievements.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 5,
                runSpacing: 4,
                children: [
                  for (final id in s.newAchievements)
                    HarborAchievementTag(
                      label: l.progressAchievementName('achievement_$id'),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _RewardBadge extends StatelessWidget {
  const _RewardBadge({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) =>
      FinalArtRewardTile(icon: icon, label: label, value: value);
}
