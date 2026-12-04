import 'dart:convert';

import 'package:game_core/game_core.dart';

import 'game_content.dart';
import 'recipe.dart';

/// Development values remain explicitly versioned; level identity/version is
/// independent of pack version, so adding content never resets completion.
final class ContentPack {
  ContentPack({
    required this.id,
    required this.version,
    required this.economyVersion,
    ProgressionPolicy? economy,
    this.starBudget = const ContentStarBudget(),
    required Iterable<ContentEntry> entries,
  }) : developmentEconomy = economy ?? ProgressionPolicy.development(),
       entries = List.unmodifiable(entries) {
    if (id.isEmpty ||
        version <= 0 ||
        economyVersion <= 0 ||
        this.entries.isEmpty ||
        developmentEconomy.economyVersion != economyVersion ||
        this.entries.map((e) => e.level.configuration.id).toSet().length !=
            this.entries.length) {
      throw ArgumentError('Invalid content pack identity');
    }
    final registry = VerifiedContentRegistry();
    for (final entry in this.entries) {
      registry.register(entry.level);
    }
  }
  final String id;
  final int version, economyVersion;
  final List<ContentEntry> entries;
  final ProgressionPolicy developmentEconomy;
  final ContentStarBudget starBudget;
  List<List<String>> get repeatedTopologyFamilies {
    final families = <String, List<String>>{};
    for (final e in entries) {
      final s = jsonDecode(e.level.structuralFingerprint) as Map;
      final key = jsonEncode([
        s['mechanic'],
        e.level.difficulty['cargo'],
        s['edges'],
        s['shipCapacities'],
      ]);
      families.putIfAbsent(key, () => []).add(e.key);
    }
    return families.values.where((f) => f.length > 1).toList();
  }

  Map<String, Object?> economyReport() {
    final p = developmentEconomy;
    final first =
        p.rewards[p.sourceRewards[RewardSource.firstCompletion]]?.bundle;
    final stars =
        p.rewards[p.sourceRewards[RewardSource.starImprovement]]?.bundle;
    final port = p.rewards[p.sourceRewards[RewardSource.port]]?.bundle;
    final xp =
        entries.length * ((first?.xp ?? 0) + 3 * (stars?.xp ?? 0)) +
        (port?.xp ?? 0);
    final money =
        entries.length * ((first?.currency ?? 0) + 3 * (stars?.currency ?? 0)) +
        (port?.currency ?? 0);
    return {
      'status': 'development arithmetic, no human behavior model',
      'economyVersion': economyVersion,
      'firstPortLevels': entries.length,
      'firstPortBaseXp': xp,
      'firstPortBaseCredits': money,
      'levelBeforeChainedBonuses': p.curve.view(xp).level,
      'excludes':
          'achievement and player-level reward chains; login and missions',
      'replayLimit': p.replayLimit,
      'firstCompletion': first?.toJson(),
      'starImprovement': stars?.toJson(),
      'portReward': port?.toJson(),
      'services': [
        for (final s in p.services.values)
          {
            'id': s.id,
            'price': s.price,
            'shareOfBaseEarnings': money == 0 ? null : s.price / money,
          },
      ],
      'endless': {
        'scoreId': p.score.id,
        'scoreVersion': p.score.version,
        'xpPerGoal': p.endlessXpPerGoal,
        'creditsPerWave': p.endlessCurrencyPerWave,
      },
    };
  }

  Map<String, Object?> report() => {
    'id': id,
    'version': version,
    'economyVersion': economyVersion,
    'accepted': entries.length,
    'uniqueStructures': entries
        .map((e) => e.level.structuralFingerprint)
        .toSet()
        .length,
    'duplicates': [
      for (final e in entries)
        if (entries.any(
          (x) =>
              !identical(x, e) &&
              x.level.structuralFingerprint == e.level.structuralFingerprint,
        ))
          e.key,
    ],
    'economy': economyReport(),
    'repeatedTopologyFamilies': repeatedTopologyFamilies,
    'teachingSequence': teachingSequence,
    'levels': [
      for (final e in entries)
        {
          'id': e.level.configuration.id.value,
          'profile': e.profile,
          'tutorial': e.tutorialKeys,
          'steps': e.tutorialSteps,
          'nameKey': 'betaLevel',
          'portKey': 'betaPort',
          'contentVersion': 1,
          'assistance': e.level.configuration.assistance == null
              ? 'disabled'
              : 'configured',
          'rewardReferences': {
            for (final r in developmentEconomy.sourceRewards.entries)
              r.key.name: r.value,
          },
          ...e.difficultyReport,
        },
    ],
  };
  static const teachingSequence = [
    'sendCargo',
    'multipleShips',
    'cargoSizes',
    'blockers',
    'multipleBlockers',
    'storage',
    'fifo',
    'future',
    'consequence',
    'linked',
    'balance',
    'transformation',
    'combined',
  ];
  JourneyCampaign campaign() {
    final port = EntityId('$id/port'), group = EntityId('$id/group');
    return JourneyCampaign(
      id: EntityId(id),
      version: version,
      startLevelId: entries.first.level.configuration.id,
      ports: [JourneyPort(id: port, order: 0, nameKey: 'betaPort')],
      groups: [
        JourneyGroup(id: group, portId: port, order: 0, nameKey: 'betaPort'),
      ],
      status: JourneyContentStatus.development,
      versionPolicy: JourneyVersionPolicy.exactLevelVersion,
      levels: [
        for (var i = 0; i < entries.length; i++)
          entries[i].journey(
            port,
            group,
            i,
            i == 0 ? null : entries[i - 1].level.configuration.id,
            budget: starBudget,
          ),
      ],
    );
  }
}

final class ContentStarBudget {
  const ContentStarBudget({
    this.version = 1,
    this.twoMoveMargin = 8,
    this.threeMoveMargin = 4,
  }) : assert(version > 0),
       assert(threeMoveMargin >= 0),
       assert(twoMoveMargin >= threeMoveMargin);
  final int version, twoMoveMargin, threeMoveMargin;
}

final class ContentEntry {
  ContentEntry(
    this.key,
    this.profile,
    this.level, {
    this.tutorialKeys = const [],
  });
  factory ContentEntry.fromJson(Map<String, Object?> data) {
    if (data['status'] != 'verified') throw ArgumentError('Unverified content');
    final encoded = data['level'] as Map;
    if (encoded['schema'] != 1 ||
        encoded['generator'] != 1 ||
        encoded['contentVersion'] != 1) {
      throw ArgumentError('Unsupported content version');
    }
    final level = const ProceduralLevelGenerator().materialize(
      generationRecipe(Map<String, Object?>.from(data['recipe'] as Map)),
      encoded['attempt'] as int,
      SolutionCertificate.fromJson(
        Map<String, Object?>.from(encoded['certificate'] as Map),
      ),
      Map<String, Object?>.from(encoded['difficulty'] as Map),
      encoded['structure'] as String,
    );
    final key = data['key'] as String, profile = data['profile'] as String;
    final lessons = key == 'basic'
        ? ['tutorialSendCargo']
        : key == 'sizes'
        ? ['tutorialCargoSizes']
        : key == 'storage-fifo'
        ? ['tutorialStorage', 'tutorialFifo']
        : profile == 'tactical'
        ? ['tutorialMultipleShips']
        : switch (profile) {
            'future' => ['tutorialFuture'],
            'consequence' => ['tutorialConsequence'],
            'linked' => ['tutorialLinked'],
            'balance' => ['tutorialBalance'],
            'transformation' => ['tutorialTransformation'],
            'linkedFuture' => ['tutorialCombined'],
            _ =>
              (level.difficulty['graphDepth'] as int) > 1
                  ? ['tutorialMultipleBlockers']
                  : ['tutorialBlockers'],
          };
    return ContentEntry(
      data['key'] as String,
      data['profile'] as String,
      level,
      tutorialKeys: List.unmodifiable(lessons),
    );
  }
  final String key, profile;
  final GeneratedLevel level;
  final List<String> tutorialKeys;
  Map<String, Object?> get difficultyReport => {
    ...level.difficulty,
    'maximumLayer': level.placements
        .map((p) => p.layer + 1)
        .reduce((a, b) => a > b ? a : b),
    'multipleBlockerCargo': level.configuration.initialTransfer.allCargo
        .where(
          (c) =>
              level.configuration.initialTransfer.yard
                  .blockingCargoIds(c.id)
                  .length >
              1,
        )
        .length,
    'verticalCargo': level.placements.where((p) => p.vertical).length,
    'horizontalCargo': level.placements.where((p) => !p.vertical).length,
    'shipAcceptanceConditions': level
        .configuration
        .initialTransfer
        .fleet
        .knownShips
        .fold<int>(0, (n, s) => n + s.acceptanceConditionIds.length),
    'certificateCosts': level.certificate.costs,
    'humanDifficultyValidated': false,
  };
  List<Map<String, Object?>> get tutorialSteps => [
    for (var i = 0; i < level.certificate.steps.length; i++)
      {
        'order': i,
        'explanationKey': tutorialKeys.isEmpty
            ? 'tutorialSendCargo'
            : tutorialKeys.first,
        'command': level.certificate.steps[i]['command'],
      },
  ];
  String get contentFingerprint => level.certificate.initialFingerprint;
  JourneyLevel journey(
    EntityId port,
    EntityId group,
    int order,
    EntityId? previous, {
    ContentStarBudget budget = const ContentStarBudget(),
  }) {
    final base = level.journeyLevel(
      portId: port,
      groupId: group,
      order: order,
      nameKey: 'betaLevel',
      stars: null,
    );
    final moves = level.certificate.costs['moves']!;
    return JourneyLevel(
      id: base.id,
      version: 1,
      order: order,
      portId: port,
      groupId: group,
      nameKey: base.nameKey,
      difficulty: base.difficulty,
      status: base.status,
      unlockAfter: previous,
      mechanics: base.mechanics,
      buildConfiguration: base.buildConfiguration,
      solutionVerified: true,
      stars: JourneyStarPolicy(
        version: budget.version,
        two: JourneyStarRequirement(maxMoves: moves + budget.twoMoveMargin),
        three: JourneyStarRequirement(
          maxMoves: moves + budget.threeMoveMargin,
          maxAssistance: 0,
        ),
      ),
    );
  }
}

/// Authored provider remains the default. These profiles describe bounded
/// generated-wave candidates; live admission still belongs to the existing
/// finite-horizon provider and its fallback.
final class EndlessWaveProfile {
  const EndlessWaveProfile(
    this.id,
    this.version,
    this.cargoCount,
    this.stage, {
    this.layers = 2,
    this.colors = 3,
    this.categories = 2,
    this.verticalPercent = 50,
    this.mechanic = GenerationMechanic.ordinary,
    this.maximumShipUnits,
  });
  final String id;
  final int version, cargoCount, stage;
  final int layers, colors, categories, verticalPercent;
  final GenerationMechanic mechanic;
  final int? maximumShipUnits;
  EndlessArchiveCompatibleProvider provider(
    EndlessArchiveCompatibleProvider fallback,
  ) => VerifiedGeneratedEndlessProvider(
    fallback: fallback,
    cargoCount: cargoCount,
    profileKey: '$id-v$version',
    layers: layers,
    colors: colors,
    categories: categories,
    verticalPercent: verticalPercent,
    mechanic: mechanic,
    maximumShipUnits: maximumShipUnits,
  );
  static const development = [
    EndlessWaveProfile('small', 1, 4, 0, colors: 2, categories: 1),
    EndlessWaveProfile('normal', 1, 6, 1, verticalPercent: 70),
    EndlessWaveProfile('dense', 1, 9, 2, layers: 3),
  ];
}
