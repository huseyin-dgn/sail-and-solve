part of 'player_progression.dart';

/// Accepts actual authorized attempts/journals, never UI-supplied XP, stars,
/// score, eligibility flags or currency amounts.
final class PlayerProgressionEngine {
  const PlayerProgressionEngine(this.policy);
  final ProgressionPolicy policy;
  PlayerProgression purchase(
    PlayerProgression before,
    String serviceId,
    String transactionId,
  ) {
    policy.validate(before);
    final service = policy.services[serviceId];
    if (service == null || !service.enabled)
      throw StateError('Service unavailable');
    if (before.processedResults.contains(transactionId)) return before;
    final d = _ProgressionDraft(before, policy)..remember(transactionId);
    final entitlement = d.rights[service.kind] ?? 0;
    if (entitlement > 0) {
      d.rights[service.kind] = entitlement - 1;
    } else if (service.price > 0) {
      d.wallet = d.wallet.post(
        id: transactionId,
        source: serviceId,
        amount: service.price,
        credit: false,
        version: policy.economyVersion,
      );
    }
    return d.finish(transactionId).after;
  }

  PlayerSettlement journey(
    PlayerProgression before,
    JourneyAttempt attempt,
    GameState terminal,
    JourneyProgress previous,
  ) {
    policy.validate(before);
    final result = attempt.finish(terminal),
        id = 'journey/${attempt.sessionId.value}';
    if (before.processedResults.contains(id))
      return _ProgressionDraft(before, policy).finish(id, duplicate: true);
    final d = _ProgressionDraft(before, policy)..remember(id);
    final metrics = {...playerSessionMetrics(terminal)};
    metrics[PlayerMetric.journeyWins] = result.won ? 1 : 0;
    metrics[PlayerMetric.journeyLosses] = result.won ? 0 : 1;
    if (result.won) {
      final c = attempt.campaign, level = attempt.level;
      final first = !c.completed(previous, level);
      final oldStars = previous.bestStars(level), stars = result.stars?.count;
      final key = '${c.id.value}/${level.id.value}/${level.version}';
      metrics[PlayerMetric.uniqueLevels] = first ? 1 : 0;
      if (first) {
        d.source(RewardSource.firstCompletion, key);
      } else {
        for (var i = 1; i <= policy.replayLimit; i++) {
          final replayId = d.claimKey(RewardSource.replay, '$key/$i');
          if (!d.rewards.containsKey(replayId)) {
            d.source(RewardSource.replay, '$key/$i');
            break;
          }
        }
      }
      if (stars != null && (first || oldStars != null)) {
        final improvement = stars > (oldStars ?? 0)
            ? stars - (oldStars ?? 0)
            : 0;
        metrics[PlayerMetric.stars] = improvement;
        metrics[PlayerMetric.threeStars] = stars == 3 && (oldStars ?? 0) < 3
            ? 1
            : 0;
        for (var n = (oldStars ?? 0) + 1; n <= stars; n++) {
          d.source(RewardSource.starImprovement, '$key/$n');
        }
      }
      metrics[PlayerMetric.unassistedWins] =
          terminal.runtime.helperUses == 0 &&
              terminal.runtime.undoUsed == 0 &&
              terminal.runtime.checkpointsUsed == 0
          ? 1
          : 0;
      final next = previous.record(c, result);
      final portLevels = c.levels
          .where((l) => l.portId == level.portId)
          .toList();
      bool complete(JourneyProgress p) =>
          portLevels.isNotEmpty &&
          portLevels.every(
            (l) =>
                l.status != JourneyContentStatus.unavailable &&
                l.solutionVerified &&
                c.completed(p, l),
          );
      if (complete(next) && !complete(previous)) {
        metrics[PlayerMetric.ports] = 1;
        d.source(RewardSource.port, '${c.id.value}/${level.portId.value}');
      }
    }
    d.journeyStatistics = d.journeyStatistics.record(
      metrics,
      won: result.won,
      lost: !result.won,
    );
    d.addMetrics(metrics);
    d.chain(metrics);
    return d.finish(id);
  }

  PlayerSettlement endless(PlayerProgression before, EndlessJournal journal) {
    policy.validate(before);
    final result = EndlessPlayerResult.fromJournal(
      journal,
      before.profileId,
      policy.score,
    );
    if (before.processedResults.contains(result.id))
      return _ProgressionDraft(
        before,
        policy,
      ).finish(result.id, duplicate: true, endless: result);
    final d = _ProgressionDraft(before, policy)..remember(result.id);
    final current = {...?before.records[result.comparisonKey]};
    if (current.isEmpty && before.records.length >= 32)
      throw StateError('Record policy bucket limit');
    for (final kind in PersonalRecordKind.values) {
      final old = current[kind];
      // Stable tie-break: the first successfully committed equal result wins.
      if (old == null || recordValue(result, kind) > recordValue(old, kind)) {
        current[kind] = result;
        d.newRecords.add(kind);
      }
    }
    d.records[result.comparisonKey] = current;
    d.recent.insert(0, result);
    if (d.recent.length > policy.historyLimit) d.recent.removeLast();
    d.best.add(result);
    d.best.sort(
      (a, b) => a.comparisonKey != b.comparisonKey
          ? a.comparisonKey.compareTo(b.comparisonKey)
          : a.score != b.score
          ? b.score.compareTo(a.score)
          : a.id.compareTo(b.id),
    );
    // Best entries are globally bounded. Persistent independent records survive pruning.
    if (d.best.length > policy.historyLimit) d.best.removeLast();
    final xp = progressionMultiply(
      result.metrics[PlayerMetric.obligations] ?? 0,
      policy.endlessXpPerGoal,
    );
    final money = progressionMultiply(
      result.metrics[PlayerMetric.waves] ?? 0,
      policy.endlessCurrencyPerWave,
    );
    d.source(
      RewardSource.endless,
      result.id,
      extra: RewardBundle(
        xp: xp > policy.maximumEndlessXp ? policy.maximumEndlessXp : xp,
        currency: money > policy.maximumEndlessCurrency
            ? policy.maximumEndlessCurrency
            : money,
      ),
    );
    if (d.newRecords.contains(PersonalRecordKind.score))
      d.source(RewardSource.personalRecord, result.id);
    d.endlessStatistics = d.endlessStatistics.record(
      result.metrics,
      lost: result.reason == EndlessEndReason.gameLoss,
    );
    d.addMetrics(result.metrics);
    d.chain(result.metrics);
    return d.finish(result.id, endless: result);
  }

  PlayerSettlement claim(PlayerProgression before, String claimId) {
    policy.validate(before);
    final r = before.rewards[claimId];
    if (r == null) throw StateError('Reward not eligible');
    final d = _ProgressionDraft(before, policy);
    if (r.claimed) return d.finish('claim/$claimId', duplicate: true);
    d.applyReward(r);
    d.chain(const {});
    return d.finish('claim/$claimId');
  }

  /// Explicit version migration preserves XP, money and already issued rewards;
  /// it grants no historical XP or newly reinterpreted level milestones.
  PlayerProgression migrate(PlayerProgression before, ProgressionPolicy old) {
    old.validate(before);
    final level = policy.curve.view(before.xp).level;
    final p = PlayerProgression(
      profileId: before.profileId,
      policyId: policy.id,
      policyVersion: policy.version,
      policySignature: policy.signature,
      xpPolicyId: policy.curve.id,
      xpPolicyVersion: policy.curve.version,
      xp: before.xp,
      highestLevel: before.highestLevel > level ? before.highestLevel : level,
      wallet: PlayerWallet(
        profileId: before.profileId,
        balance: before.wallet.balance,
        earned: before.wallet.earned,
        spent: before.wallet.spent,
        policyVersion: policy.economyVersion,
        receipts: before.wallet.receipts,
      ),
      journeyStatistics: before.journeyStatistics,
      endlessStatistics: before.endlessStatistics,
      statistics: before.statistics,
      achievements: before.achievements,
      rewards: before.rewards,
      processedResults: before.processedResults,
      rights: before.rights,
      recent: before.recent,
      best: before.best,
      records: before.records,
      sequence: before.sequence,
    );
    policy.validate(p);
    return p;
  }
}

final class _ProgressionDraft {
  _ProgressionDraft(this.before, this.policy)
    : journeyStatistics = before.journeyStatistics,
      endlessStatistics = before.endlessStatistics,
      xp = before.xp,
      wallet = before.wallet,
      statistics = {...before.statistics},
      achievements = {...before.achievements},
      rewards = {...before.rewards},
      processed = {...before.processedResults},
      rights = {...before.rights},
      recent = [...before.recent],
      best = [...before.best],
      records = {
        for (final e in before.records.entries) e.key: {...e.value},
      };
  final PlayerProgression before;
  final ProgressionPolicy policy;
  ModeStatistics journeyStatistics, endlessStatistics;
  int xp;
  PlayerWallet wallet;
  final Map<PlayerMetric, int> statistics;
  Map<String, AchievementProgress> achievements;
  final Map<String, PlayerReward> rewards;
  final Set<String> processed;
  final Map<AssistanceKind, int> rights;
  final List<EndlessPlayerResult> recent, best;
  final Map<String, Map<PersonalRecordKind, EndlessPlayerResult>> records;
  final List<String> newAchievements = [], newClaims = [];
  final Set<PersonalRecordKind> newRecords = {};
  int operations = 0;
  void remember(String id) {
    if (processed.length >= policy.resultReceiptLimit)
      throw StateError('Result receipt limit; explicit archival required');
    processed.add(progressionId(id));
  }

  void addMetrics(Map<PlayerMetric, int> metrics) {
    for (final e in metrics.entries) {
      statistics[e.key] = e.key == PlayerMetric.stage
          ? ((statistics[e.key] ?? 0) > e.value ? statistics[e.key]! : e.value)
          : progressionAdd(statistics[e.key] ?? 0, e.value);
    }
  }

  String claimKey(RewardSource source, String id) =>
      '${before.profileId}/${source.name}/$id';
  void source(
    RewardSource source,
    String id, {
    String? definition,
    RewardBundle? extra,
  }) {
    final reward = policy.rewards[definition ?? policy.sourceRewards[source]];
    if (reward == null) return;
    final key = progressionId(claimKey(source, id));
    if (rewards.containsKey(key)) return;
    if (++operations > policy.chainLimit || rewards.length >= 4096)
      throw StateError('Reward chain/receipt limit');
    final b = reward.bundle;
    final bundle = extra == null
        ? b
        : RewardBundle(
            xp: progressionAdd(b.xp, extra.xp),
            currency: progressionAdd(b.currency, extra.currency),
            rights: b.rights,
            references: b.references,
          );
    final r = PlayerReward(
      key,
      reward.id,
      source,
      id,
      bundle,
      reward.mode,
      false,
      policy.version,
    );
    rewards[key] = r;
    newClaims.add(key);
    if (r.mode == RewardClaimMode.automatic) applyReward(r);
  }

  void applyReward(PlayerReward reward) {
    if (rewards[reward.claimId]?.claimed == true) return;
    xp = policy.curve
        .award(
          transactionId: reward.claimId,
          profileId: before.profileId,
          source: reward.sourceId,
          previous: xp,
          amount: reward.bundle.xp,
        )
        .after
        .total;
    if (reward.bundle.currency > 0)
      wallet = wallet.post(
        id: reward.claimId,
        source: reward.source.name,
        amount: reward.bundle.currency,
        credit: true,
        version: policy.economyVersion,
        maximum: policy.maximumBalance,
      );
    for (final e in reward.bundle.rights.entries) {
      rights[e.key] = progressionAdd(rights[e.key] ?? 0, e.value);
    }
    rewards[reward.claimId] = reward.claim();
  }

  void chain(Map<PlayerMetric, int> facts) {
    var highest = before.highestLevel;
    while (true) {
      final oldXp = xp, oldCount = rewards.length;
      final level = policy.curve.view(xp).level;
      for (var n = highest + 1; n <= level; n++) {
        source(RewardSource.playerLevel, '$n');
      }
      if (level > highest) highest = level;
      statistics[PlayerMetric.playerLevel] = level;
      final evaluated = policy.catalog.evaluate(
        previous: achievements,
        cumulative: statistics,
        result: {...facts, PlayerMetric.playerLevel: level},
        sequence: before.sequence + 1,
      );
      for (final def in policy.catalog.ordered) {
        if (evaluated[def.id]?.unlocked == true &&
            achievements[def.id]?.unlocked != true) {
          newAchievements.add(def.id);
          source(RewardSource.achievement, def.id, definition: def.rewardId);
        }
      }
      achievements = {...evaluated};
      if (oldXp == xp && oldCount == rewards.length) break;
      if (++operations > policy.chainLimit)
        throw StateError('Reward chain limit');
    }
  }

  PlayerSettlement finish(
    String id, {
    bool duplicate = false,
    EndlessPlayerResult? endless,
  }) {
    final award = policy.curve.award(
      transactionId: id,
      profileId: before.profileId,
      source: id,
      previous: before.xp,
      amount: xp - before.xp,
    );
    final level = policy.curve.view(xp).level;
    final next = duplicate
        ? before
        : PlayerProgression(
            profileId: before.profileId,
            policyId: policy.id,
            policyVersion: policy.version,
            policySignature: policy.signature,
            xpPolicyId: policy.curve.id,
            xpPolicyVersion: policy.curve.version,
            xp: xp,
            highestLevel: level > before.highestLevel
                ? level
                : before.highestLevel,
            wallet: wallet,
            journeyStatistics: journeyStatistics,
            endlessStatistics: endlessStatistics,
            statistics: statistics,
            achievements: achievements,
            rewards: rewards,
            processedResults: processed,
            rights: rights,
            recent: recent,
            best: best,
            records: records,
            sequence: progressionAdd(before.sequence, 1),
          );
    return PlayerSettlement(
      before,
      next,
      award,
      List.unmodifiable(newAchievements),
      List.unmodifiable(newClaims),
      Set.unmodifiable(newRecords),
      endlessResult: endless,
      duplicate: duplicate,
    );
  }
}
