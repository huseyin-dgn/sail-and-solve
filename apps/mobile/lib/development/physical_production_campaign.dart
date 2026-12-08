import 'package:game_core/game_core.dart';

import 'physical_development_content.dart';

/// A measured constructive witness, not an optimal solution or player rating.
/// The score is a versioned technical difficulty heuristic only.
final class PhysicalProductionLevel {
  PhysicalProductionLevel(this.recipe, EndlessWave wave)
    : configuration = wave.configuration,
      moves = wave.physicalCertificate!.costs['moves']!,
      turns = wave.physicalCertificate!.costs['turns']!,
      waits = wave.physicalCertificate!.costs['waits']!,
      steps = wave.physicalCertificate!.steps.length,
      layers = wave.configuration.arenaProfile!.layerLimit;

  final PhysicalAdvancedGenerationRecipe recipe;
  final GameConfiguration configuration;
  final int moves, turns, waits, steps, layers;
  int get cargoCount => configuration.initialCargoIds.length;
  int get score =>
      moves +
      cargoCount +
      2 * (layers - 1) +
      waits +
      (recipe.manualBalance ? 4 : 0) +
      (recipe.mysteryCargo ? 2 : 0);
  Difficulty get difficulty => score < 24
      ? Difficulty.easy
      : score < 36
      ? Difficulty.medium
      : score < 48
      ? Difficulty.hard
      : Difficulty.expert;
  JourneyStarPolicy get stars => JourneyStarPolicy(
    version: 1,
    two: JourneyStarRequirement(maxMoves: moves + 4),
    three: JourneyStarRequirement(maxMoves: moves),
  );
}

/// Append-only expansion of the four-level candidate. The original four IDs,
/// version and configurations stay exact; v1 progress can unlock new entries.
/// Only configurations and small metrics are cached, not the proof transcripts.
abstract final class PhysicalProductionCampaign {
  static const extensionCount = 20;
  static const maximumSeedAttempts = 4;
  static final List<PhysicalProductionLevel> extension = _generate();
  static final JourneyCampaign catalog = _build();

  static List<PhysicalProductionLevel> _generate() {
    const generator = PhysicalAdvancedProceduralGenerator();
    const practice = [
      PhysicalAdvancedGenerationFamily.areasOnly,
      PhysicalAdvancedGenerationFamily.transformationOnly,
      PhysicalAdvancedGenerationFamily.areasAndTransformation,
    ];
    final out = <PhysicalProductionLevel>[];
    for (var i = 0; i < extensionCount; i++) {
      // Three groups: route/transformation practice, combined, dense expert.
      final family = i < 6
          ? practice[i % 3]
          : i < 13
          ? (i.isEven
                ? PhysicalAdvancedGenerationFamily.allSix
                : PhysicalAdvancedGenerationFamily.allFive)
          : PhysicalAdvancedGenerationFamily.allSix;
      final combined =
          family == PhysicalAdvancedGenerationFamily.allSix ||
          family == PhysicalAdvancedGenerationFamily.allFive;
      final areas =
          family != PhysicalAdvancedGenerationFamily.transformationOnly;
      final stage = i < 6
          ? 1 + i ~/ 3
          : i < 13
          ? 2
          : 3;
      PhysicalProductionLevel? certified;
      for (var attempt = 0; attempt < maximumSeedAttempts; attempt++) {
        final recipe = PhysicalAdvancedGenerationRecipe(
          seed: 64 + i * 8 + attempt,
          stage: stage,
          family: family,
          manualBalance: combined,
          holding: !areas || i.isEven,
          separateStorage: areas && i % 3 == 1,
          bidirectional: areas && i % 3 == 2,
          linkedDelayTurns: combined ? 1 + i % 4 : 2,
        );
        final wave = generator.generate(recipe);
        if (wave == null || wave.physicalCertificate == null) continue;
        certified = PhysicalProductionLevel(recipe, wave);
        break;
      }
      if (certified == null) {
        throw StateError('Uncertified production candidate slot $i');
      }
      out.add(certified);
    }
    // Keep practice before combined before expert, but order each section by
    // actual technical score, with deterministic identity tie breaking.
    int compare(PhysicalProductionLevel a, PhysicalProductionLevel b) {
      final score = a.score.compareTo(b.score);
      return score != 0
          ? score
          : a.configuration.id.value.compareTo(b.configuration.id.value);
    }

    return List.unmodifiable([
      ...(out.sublist(0, 6)..sort(compare)),
      ...(out.sublist(6, 13)..sort(compare)),
      ...(out.sublist(13)..sort(compare)),
    ]);
  }

  static JourneyCampaign _build() {
    final base = PhysicalDevelopmentContent.advancedDynamicCampaign();
    final labels = [
      'journeyPhysicalPortPractice',
      'journeyPhysicalPortCombined',
      'journeyPhysicalPortExpert',
    ];
    final ports = [
      ...base.ports,
      for (var i = 0; i < 3; i++)
        JourneyPort(
          id: EntityId('physical-production-port-${i + 1}'),
          order: i + 1,
          nameKey: labels[i],
        ),
    ];
    final groups = [
      ...base.groups,
      for (var i = 0; i < 3; i++)
        JourneyGroup(
          id: EntityId('physical-production-group-${i + 1}'),
          portId: ports[i + 1].id,
          order: i + 1,
          nameKey: labels[i],
        ),
    ];
    final levels = [...base.levels];
    for (var i = 0; i < extension.length; i++) {
      final entry = extension[i], c = entry.configuration, r = entry.recipe;
      final port = i < 6
          ? 1
          : i < 13
          ? 2
          : 3;
      levels.add(
        JourneyLevel(
          id: c.id,
          version: 1,
          order: levels.length,
          portId: ports[port].id,
          groupId: groups[port].id,
          nameKey: r.mysteryCargo
              ? 'journeyPhysicalAllSix'
              : r.combined || (r.areas && r.transformations)
              ? 'journeyPhysicalCombined'
              : r.transformations
              ? 'journeyPhysicalTransform'
              : 'journeyPhysicalRoute',
          difficulty: entry.difficulty,
          status: JourneyContentStatus.development,
          unlockAfter: levels.last.id,
          mechanics: {
            if (r.areas) JourneyMechanic.consequence,
            if (r.transformations) JourneyMechanic.transformation,
            if (r.combined) ...[
              JourneyMechanic.futureMove,
              JourneyMechanic.linkedCargo,
              JourneyMechanic.balance,
            ],
          },
          buildConfiguration: () => c,
          solutionVerified: true,
          stars: entry.stars,
        ),
      );
    }
    return JourneyCampaign(
      id: base.id,
      version: base.version + 1,
      startLevelId: base.startLevelId,
      status: JourneyContentStatus.development,
      versionPolicy: base.versionPolicy,
      ports: ports,
      groups: groups,
      levels: levels,
    );
  }
}
