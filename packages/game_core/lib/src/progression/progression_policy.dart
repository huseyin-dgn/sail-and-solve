part of 'player_progression.dart';

/// All numbers here are explicitly development fixtures, not production prices.
final class ProgressionPolicy {
  ProgressionPolicy({
    required this.id,
    required this.version,
    required this.curve,
    required this.catalog,
    required Map<String, RewardDefinition> rewards,
    required Map<RewardSource, String> sourceRewards,
    required this.score,
    this.economyVersion = 1,
    this.startingCurrency = 0,
    this.maximumBalance = progressionMaximum,
    this.historyLimit = 20,
    this.resultReceiptLimit = 4096,
    this.chainLimit = 512,
    this.replayLimit = 0,
    this.endlessXpPerGoal = 0,
    this.endlessCurrencyPerWave = 0,
    this.maximumEndlessXp = 1000,
    this.maximumEndlessCurrency = 100,
    Map<String, EconomyService> services = const {},
  }) : rewards = Map.unmodifiable(rewards),
       sourceRewards = Map.unmodifiable(sourceRewards),
       services = Map.unmodifiable(services) {
    progressionId(id);
    progressionNumber(version);
    progressionNumber(economyVersion);
    for (final n in [
      startingCurrency,
      maximumBalance,
      endlessXpPerGoal,
      endlessCurrencyPerWave,
      maximumEndlessXp,
      maximumEndlessCurrency,
    ]) {
      progressionNumber(n);
    }
    if (version < 1 ||
        economyVersion < 1 ||
        startingCurrency > maximumBalance ||
        historyLimit < 1 ||
        historyLimit > 100 ||
        resultReceiptLimit < 1 ||
        resultReceiptLimit > 4096 ||
        chainLimit < 1 ||
        chainLimit > 4096 ||
        replayLimit < 0 ||
        replayLimit > 10 ||
        this.rewards.length > 512 ||
        this.services.length > 32 ||
        this.rewards.entries.any((e) => e.key != e.value.id) ||
        this.services.entries.any((e) => e.key != e.value.id) ||
        this.sourceRewards.values.any((id) => !this.rewards.containsKey(id)) ||
        catalog.definitions.any(
          (d) => d.rewardId != null && !this.rewards.containsKey(d.rewardId),
        )) {
      throw ArgumentError('Invalid progression policy');
    }
  }
  final String id;
  final int version,
      economyVersion,
      startingCurrency,
      maximumBalance,
      historyLimit,
      resultReceiptLimit,
      chainLimit,
      replayLimit,
      endlessXpPerGoal,
      endlessCurrencyPerWave,
      maximumEndlessXp,
      maximumEndlessCurrency;
  final XpCurve curve;
  final AchievementCatalog catalog;
  final Map<String, RewardDefinition> rewards;
  final Map<RewardSource, String> sourceRewards;
  final Map<String, EconomyService> services;
  final EndlessScorePolicy score;
  late final String signature = _signature();
  String _signature() {
    Object? ordered(Object? value) {
      if (value is Map) {
        final keys = value.keys.cast<String>().toList()..sort();
        return {for (final key in keys) key: ordered(value[key])};
      }
      if (value is List) return value.map(ordered).toList();
      return value;
    }

    final data = {
      'id': id,
      'version': version,
      'xpId': curve.id,
      'xpVersion': curve.version,
      'thresholds': curve.thresholds,
      'cap': curve.capAtMaximum,
      'economy': economyVersion,
      'initial': startingCurrency,
      'balanceMaximum': maximumBalance,
      'history': historyLimit,
      'receipts': resultReceiptLimit,
      'chain': chainLimit,
      'replay': replayLimit,
      'endless': [
        endlessXpPerGoal,
        endlessCurrencyPerWave,
        maximumEndlessXp,
        maximumEndlessCurrency,
      ],
      'achievements': [
        for (final a in catalog.definitions)
          [
            a.id,
            a.version,
            a.category.name,
            a.metric.name,
            a.target,
            a.scope.name,
            a.hidden,
            a.enabled,
            a.dependencies,
            a.rewardId,
          ],
      ],
      'rewards': {
        for (final r in rewards.entries)
          r.key: [r.value.mode.name, r.value.bundle.toJson()],
      },
      'sources': {for (final r in sourceRewards.entries) r.key.name: r.value},
      'score': [
        score.id,
        score.version,
        {for (final w in score.weights.entries) w.key.name: w.value},
        {for (final w in score.penalties.entries) w.key.name: w.value},
        score.stagePercent,
      ],
      'services': {
        for (final s in services.entries)
          s.key: [
            s.value.price,
            s.value.kind.name,
            (s.value.modes.map((m) => m.name).toList()..sort()),
            s.value.purchaseLimit,
            s.value.enabled,
          ],
      },
    };
    final encoded = jsonEncode(ordered(data));
    if (encoded.length > 128000)
      throw ArgumentError('Progression policy size limit');
    return encoded;
  }

  void validate(PlayerProgression p) {
    if (p.policySignature != signature ||
        p.policyId != id ||
        p.policyVersion != version ||
        p.xpPolicyId != curve.id ||
        p.xpPolicyVersion != curve.version ||
        p.wallet.policyVersion != economyVersion ||
        p.wallet.balance > maximumBalance ||
        p.highestLevel < curve.view(p.xp).level ||
        p.processedResults.length > resultReceiptLimit ||
        p.recent.length > historyLimit ||
        p.best.length > historyLimit) {
      throw StateError('Explicit progression policy migration required');
    }
    for (final e in p.rewards.entries) {
      if (e.key != e.value.claimId)
        throw ArgumentError('Reward identity mismatch');
    }
    for (final r in [
      ...p.recent,
      ...p.best,
      ...p.records.values.expand((m) => m.values),
    ]) {
      if (r.policyId == score.id &&
          r.policyVersion == score.version &&
          r.score != score.calculate(r.metrics)) {
        throw ArgumentError('Stored score does not match its policy');
      }
    }
    for (final bucket in p.records.entries) {
      if (bucket.value.values.any((r) => r.comparisonKey != bucket.key))
        throw ArgumentError('Record comparison policy mismatch');
    }
  }

  static ProgressionPolicy development() {
    AchievementDefinition ach(
      String id,
      PlayerMetric metric,
      int target,
      AchievementCategory category, {
      AchievementScope scope = AchievementScope.cumulative,
      bool hidden = false,
      List<String> dependencies = const [],
    }) => AchievementDefinition(
      id: id,
      version: 1,
      titleKey: 'achievement_$id',
      descriptionKey: 'achievement_${id}_description',
      category: category,
      metric: metric,
      target: target,
      scope: scope,
      hidden: hidden,
      dependencies: dependencies,
      rewardId: id == 'first' ? 'achievement-manual' : 'achievement',
    );
    return ProgressionPolicy(
      id: 'player-development',
      version: 1,
      curve: XpCurve.increasing(
        id: 'development-xp',
        version: 1,
        firstStep: 30,
        growth: 20,
        levels: 50,
      ),
      catalog: AchievementCatalog([
        ach('first', PlayerMetric.uniqueLevels, 1, AchievementCategory.journey),
        ach('three', PlayerMetric.threeStars, 1, AchievementCategory.stars),
        ach('port', PlayerMetric.ports, 1, AchievementCategory.ports),
        ach('cargo', PlayerMetric.obligations, 12, AchievementCategory.cargo),
        ach('ships', PlayerMetric.ships, 3, AchievementCategory.ships),
        ach(
          'waves',
          PlayerMetric.waves,
          2,
          AchievementCategory.endless,
          scope: AchievementScope.singleResult,
        ),
        ach('future', PlayerMetric.future, 1, AchievementCategory.future),
        ach(
          'consequence',
          PlayerMetric.consequence,
          1,
          AchievementCategory.consequence,
        ),
        ach('linked', PlayerMetric.linked, 1, AchievementCategory.linked),
        ach('balance', PlayerMetric.balance, 1, AchievementCategory.balance),
        ach(
          'transformation',
          PlayerMetric.transformation,
          1,
          AchievementCategory.transformation,
        ),
        ach(
          'unassisted',
          PlayerMetric.unassistedWins,
          1,
          AchievementCategory.unassisted,
          scope: AchievementScope.singleResult,
          hidden: true,
          dependencies: ['first'],
        ),
        ach(
          'level',
          PlayerMetric.playerLevel,
          2,
          AchievementCategory.playerLevel,
        ),
      ]),
      rewards: {
        'first': RewardDefinition('first', RewardBundle(xp: 40, currency: 30)),
        'star': RewardDefinition('star', RewardBundle(xp: 10, currency: 5)),
        'port': RewardDefinition('port', RewardBundle(xp: 25, currency: 20)),
        'level': RewardDefinition('level', RewardBundle(currency: 10)),
        'achievement': RewardDefinition(
          'achievement',
          RewardBundle(xp: 5, currency: 5),
        ),
        'achievement-manual': RewardDefinition(
          'achievement-manual',
          RewardBundle(xp: 5, currency: 5),
          mode: RewardClaimMode.manual,
        ),
        'endless': RewardDefinition('endless', RewardBundle()),
      },
      sourceRewards: {
        RewardSource.firstCompletion: 'first',
        RewardSource.starImprovement: 'star',
        RewardSource.port: 'port',
        RewardSource.playerLevel: 'level',
        RewardSource.endless: 'endless',
      },
      endlessXpPerGoal: 2,
      endlessCurrencyPerWave: 5,
      score: EndlessScorePolicy(
        id: 'development-score',
        version: 1,
        weights: {
          PlayerMetric.obligations: 10,
          PlayerMetric.ships: 25,
          PlayerMetric.waves: 100,
        },
      ),
      services: {
        'paid-hint': EconomyService(
          id: 'paid-hint',
          price: 5,
          kind: AssistanceKind.hint,
          modes: [GameMode.endless],
          purchaseLimit: 3,
          enabled: true,
        ),
      },
    );
  }
}
