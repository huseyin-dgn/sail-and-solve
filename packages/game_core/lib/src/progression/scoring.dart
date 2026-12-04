import '../rules/game_engine.dart';
import '../rules/game_outcome.dart';
import 'achievements.dart';
import 'xp.dart';

enum EndlessEndReason { playerEnded, gameLoss }

Map<PlayerMetric, int> playerSessionMetrics(GameState s) {
  final o = s.outcome ?? const GameOutcomeEvaluator().evaluate(s);
  final e = s.configuration.endless == null ? null : EndlessStatistics(s),
      m = s.runtime.settledMechanics;
  final facts = <PlayerMetric, int>{
    PlayerMetric.physicalCargo: e?.physicalShipped ?? o.shippedCargoCount,
    PlayerMetric.obligations: e?.completedGoals ?? o.completedGoalCount,
    PlayerMetric.ships: e?.departedShips ?? o.departedShipCount,
    PlayerMetric.waves: e?.completedWaves ?? 0,
    PlayerMetric.stage: e?.stage ?? 0,
    PlayerMetric.activeMilliseconds: s.activeElapsedMilliseconds,
    PlayerMetric.moves: s.movesUsed,
    PlayerMetric.assistance: s.runtime.helperUses,
    PlayerMetric.undo: s.runtime.undoUsed,
    PlayerMetric.checkpoints: s.runtime.checkpointsUsed,
    PlayerMetric.storageUses: m['storageUses'] ?? 0,
    PlayerMetric.future: m['futureMove'] ?? 0,
    PlayerMetric.consequence: m['consequence'] ?? 0,
    PlayerMetric.linked: m['linkedCargo'] ?? 0,
    PlayerMetric.balance: m['balancedShips'] ?? 0,
    PlayerMetric.transformation: m['cargoTransformation'] ?? 0,
  };
  for (final n in facts.values) {
    progressionNumber(n);
  }
  return Map.unmodifiable(facts);
}

final class EndlessScorePolicy {
  EndlessScorePolicy({
    required this.id,
    required this.version,
    required Map<PlayerMetric, int> weights,
    Map<PlayerMetric, int> penalties = const {},
    this.stagePercent = 0,
  }) : weights = Map.unmodifiable(weights),
       penalties = Map.unmodifiable(penalties) {
    progressionId(id);
    progressionNumber(version);
    progressionNumber(stagePercent);
    if (version == 0) throw ArgumentError('Score policy version');
    for (final n in [...this.weights.values, ...this.penalties.values]) {
      progressionNumber(n);
    }
  }
  final String id;
  final int version, stagePercent;
  final Map<PlayerMetric, int> weights, penalties;
  int calculate(Map<PlayerMetric, int> facts) {
    for (final n in facts.values) {
      progressionNumber(n);
    }
    var positive = 0, negative = 0;
    for (final w in weights.entries) {
      positive = progressionAdd(
        positive,
        progressionMultiply(facts[w.key] ?? 0, w.value),
      );
    }
    for (final w in penalties.entries) {
      negative = progressionAdd(
        negative,
        progressionMultiply(facts[w.key] ?? 0, w.value),
      );
    }
    final multiplier = progressionAdd(
      100,
      progressionMultiply(facts[PlayerMetric.stage] ?? 0, stagePercent),
    );
    final scaled = progressionMultiply(positive, multiplier) ~/ 100;
    return scaled > negative ? scaled - negative : 0;
  }
}

final class EndlessPlayerResult {
  EndlessPlayerResult._(
    this.id,
    this.profileId,
    this.configurationId,
    this.contentVersion,
    this.providerId,
    this.providerVersion,
    this.seed,
    this.policyId,
    this.policyVersion,
    this.score,
    this.metrics,
    this.reason,
  );
  factory EndlessPlayerResult.fromJournal(
    EndlessJournal journal,
    String profile,
    EndlessScorePolicy policy,
  ) {
    final s = journal.state, c = journal.initialConfiguration.endless!;
    if (s.runtime.endlessIssue != null ||
        (!s.runtime.ended && s.status != GameSessionStatus.lost) ||
        (s.status == GameSessionStatus.lost &&
            s.outcome?.kind != GameOutcomeKind.lost))
      throw StateError('Invalid final Endless result');
    final metrics = playerSessionMetrics(s);
    return EndlessPlayerResult._(
      'endless/${journal.runId}',
      progressionId(profile),
      c.id,
      c.version,
      c.provider.id,
      c.provider.version,
      c.seed,
      policy.id,
      policy.version,
      policy.calculate(metrics),
      metrics,
      s.runtime.ended
          ? EndlessEndReason.playerEnded
          : EndlessEndReason.gameLoss,
    );
  }
  final String id, profileId, configurationId, providerId, policyId;
  final int contentVersion, providerVersion, seed, policyVersion, score;
  final Map<PlayerMetric, int> metrics;
  final EndlessEndReason reason;
  String get comparisonKey =>
      '$configurationId/$contentVersion/$providerId/$providerVersion/$policyId/$policyVersion';
  Map<String, Object?> toJson() => {
    'id': id,
    'profile': profileId,
    'configuration': configurationId,
    'contentVersion': contentVersion,
    'provider': providerId,
    'providerVersion': providerVersion,
    'seed': seed,
    'policy': policyId,
    'policyVersion': policyVersion,
    'score': score,
    'metrics': {for (final e in metrics.entries) e.key.name: e.value},
    'reason': reason.name,
  };
  factory EndlessPlayerResult.fromJson(Map m) => EndlessPlayerResult._(
    progressionId(m['id']),
    progressionId(m['profile']),
    progressionId(m['configuration']),
    progressionNumber(m['contentVersion']),
    progressionId(m['provider']),
    progressionNumber(m['providerVersion']),
    progressionNumber(m['seed']),
    progressionId(m['policy']),
    progressionNumber(m['policyVersion']),
    progressionNumber(m['score']),
    Map.unmodifiable({
      for (final e in (m['metrics'] as Map).entries)
        PlayerMetric.values.byName(e.key as String): progressionNumber(e.value),
    }),
    EndlessEndReason.values.byName(m['reason'] as String),
  );
}

enum PersonalRecordKind { score, waves, ships, obligations, stage, activeTime }

int recordValue(EndlessPlayerResult r, PersonalRecordKind kind) =>
    switch (kind) {
      PersonalRecordKind.score => r.score,
      PersonalRecordKind.waves => r.metrics[PlayerMetric.waves] ?? 0,
      PersonalRecordKind.ships => r.metrics[PlayerMetric.ships] ?? 0,
      PersonalRecordKind.obligations =>
        r.metrics[PlayerMetric.obligations] ?? 0,
      PersonalRecordKind.stage => r.metrics[PlayerMetric.stage] ?? 0,
      PersonalRecordKind.activeTime =>
        r.metrics[PlayerMetric.activeMilliseconds] ?? 0,
    };
