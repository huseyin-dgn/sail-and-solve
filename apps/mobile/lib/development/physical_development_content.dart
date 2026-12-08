import 'package:game_core/game_core.dart';

import 'arena_layout.dart';
import 'dense_arena_levels.dart';

/// Explicit development content, isolated from the existing player campaign
/// and production save selection. Generation happens once at session launch.
abstract final class PhysicalDevelopmentContent {
  static DenseArenaLevel level(GameConfiguration configuration) =>
      DenseArenaLevel(
        ArenaExample.hard,
        configuration,
        ArenaLayout.fromPhysical(configuration),
        const [],
      );

  static DenseArenaLevel journey({
    int seed = 17,
    bool holding = true,
    bool manualBalance = false,
    bool mysteryCargo = false,
  }) => level(
    PhysicalAllMechanicsDevelopment.journey(
      seed: seed,
      holding: holding,
      manualBalance: manualBalance,
      mysteryCargo: mysteryCargo,
    ).configuration,
  );

  /// Distinct campaign ID per authored seed/route. The verified level remains
  /// immutable and no existing campaign progress or unlock order is changed.
  static JourneyCampaign journeyCampaign({
    int seed = 17,
    bool holding = true,
    bool manualBalance = false,
    bool mysteryCargo = false,
  }) {
    final wave = PhysicalAllMechanicsDevelopment.journey(
      seed: seed,
      holding: holding,
      manualBalance: manualBalance,
      mysteryCargo: mysteryCargo,
    );
    final c = wave.configuration;
    final port = EntityId('physical-review-port');
    final group = EntityId('physical-review-group');
    return JourneyCampaign(
      id: EntityId(
        'physical-review-v1-$seed-${holding ? "holding" : "direct"}${manualBalance ? "-manual-balance" : ""}${mysteryCargo ? "-mystery-v1" : ""}',
      ),
      version: 1,
      startLevelId: c.id,
      status: JourneyContentStatus.development,
      versionPolicy: JourneyVersionPolicy.exactLevelVersion,
      ports: [JourneyPort(id: port, order: 0, nameKey: 'journeyPortMechanics')],
      groups: [
        JourneyGroup(
          id: group,
          portId: port,
          order: 0,
          nameKey: 'journeyPortMechanics',
        ),
      ],
      levels: [
        JourneyLevel(
          id: c.id,
          version: 1,
          order: 0,
          portId: port,
          groupId: group,
          nameKey: 'journeyLevel7',
          difficulty: Difficulty.medium,
          status: JourneyContentStatus.development,
          unlockAfter: null,
          mechanics: JourneyMechanic.values,
          buildConfiguration: () => c,
          solutionVerified: wave.physicalCertificate != null,
        ),
      ],
    );
  }

  static DenseArenaLevel mysteryFlow() =>
      level(PhysicalFlowMysteryDevelopment.journey().configuration);

  /// Finite generated advanced content; existing campaign/save routing stays
  /// unchanged. No unverified candidate is published.
  static DenseArenaLevel advancedDynamicJourney({
    int seed = 17,
    int stage = 0,
    int layoutVariant = 0,
    PhysicalAdvancedGenerationFamily family =
        PhysicalAdvancedGenerationFamily.allSix,
    bool manualBalance = false,
    bool holding = true,
    bool separateStorage = false,
    bool bidirectional = false,
  }) {
    final wave = const PhysicalAdvancedProceduralGenerator().generate(
      PhysicalAdvancedGenerationRecipe(
        seed: seed,
        stage: stage,
        layoutVariant: layoutVariant,
        family: family,
        manualBalance: manualBalance,
        holding: holding,
        separateStorage: separateStorage,
        bidirectional: bidirectional,
      ),
    );
    if (wave == null)
      throw ArgumentError('No certified advanced procedural level');
    return level(wave.configuration);
  }

  static GameConfiguration advancedDynamicEndless({
    int seed = 17,
    bool holding = true,
    bool manualBalance = true,
    bool rollingRenewal = true,
    int checkpointInterval = 128,
  }) => PhysicalAdvancedDynamicEndlessDevelopment.configuration(
    seed: seed,
    holding: holding,
    manualBalance: manualBalance,
    rollingRenewal: rollingRenewal,
    checkpointInterval: checkpointInterval,
  );

  /// Four independently certified levels and a distinct progression identity.
  /// Do not replace the existing beta/production campaign yet.
  static JourneyCampaign advancedDynamicCampaign({
    int seed = 17,
    bool holding = true,
    bool manualBalance = true,
    List<GameConfiguration>? compiledConfigurations,
  }) {
    if (compiledConfigurations != null && compiledConfigurations.length != 4) {
      throw ArgumentError('Invalid compiled foundation count');
    }
    const generator = PhysicalAdvancedProceduralGenerator();
    const families = [
      PhysicalAdvancedGenerationFamily.areasOnly,
      PhysicalAdvancedGenerationFamily.areasAndTransformation,
      PhysicalAdvancedGenerationFamily.allFive,
      PhysicalAdvancedGenerationFamily.allSix,
    ];
    final configs = <GameConfiguration>[];
    final mechanics = <Set<JourneyMechanic>>[];
    for (var stage = 0; stage < families.length; stage++) {
      final recipe = PhysicalAdvancedGenerationRecipe(
        seed: seed,
        stage: stage,
        family: families[stage],
        holding: holding,
        manualBalance: manualBalance && stage >= 2,
      );
      if (compiledConfigurations == null) {
        final wave = generator.generate(recipe);
        if (wave == null || wave.physicalCertificate == null)
          throw ArgumentError('No certified campaign level $stage');
        configs.add(wave.configuration);
      } else {
        // The release manifest loader has already reconstructed and checked
        // the exact offline-certified recipe/fingerprint. JourneyCampaign
        // still validates each configuration's identity and actual mechanics.
        configs.add(compiledConfigurations[stage]);
      }
      mechanics.add({
        if (recipe.areas) JourneyMechanic.consequence,
        if (recipe.transformations) JourneyMechanic.transformation,
        if (recipe.combined) ...[
          JourneyMechanic.futureMove,
          JourneyMechanic.linkedCargo,
          JourneyMechanic.balance,
        ],
      });
    }
    final port = EntityId('advanced-dynamic-port-v1');
    final group = EntityId('advanced-dynamic-group-v1');
    return JourneyCampaign(
      id: EntityId(
        'advanced-dynamic-campaign-v1-$seed-${holding ? "holding" : "direct"}-${manualBalance ? "manual" : "cycle"}',
      ),
      version: 1,
      startLevelId: configs.first.id,
      status: JourneyContentStatus.development,
      versionPolicy: JourneyVersionPolicy.exactLevelVersion,
      ports: [JourneyPort(id: port, order: 0, nameKey: 'journeyPortMechanics')],
      groups: [
        JourneyGroup(
          id: group,
          portId: port,
          order: 0,
          nameKey: 'journeyGroupMechanics',
        ),
      ],
      levels: [
        for (var i = 0; i < configs.length; i++)
          JourneyLevel(
            id: configs[i].id,
            version: 1,
            order: i,
            portId: port,
            groupId: group,
            nameKey: 'journeyLevel${i + 1}',
            difficulty: [
              Difficulty.easy,
              Difficulty.medium,
              Difficulty.hard,
              Difficulty.expert,
            ][i],
            status: JourneyContentStatus.development,
            unlockAfter: i == 0 ? null : configs[i - 1].id,
            mechanics: mechanics[i],
            buildConfiguration: () => configs[i],
            solutionVerified: true,
          ),
      ],
    );
  }

  /// Four existing certified procedural stages, independently reviewable as
  /// finite levels. Failure is explicit; never publish unverified content.
  static DenseArenaLevel dynamicJourney({int seed = 17, int stage = 0}) {
    if (stage < 0 || stage > 3) throw ArgumentError('Unknown physical stage');
    final wave = const ProceduralPhysicalEndlessProvider().waveFor(
      seed: seed,
      sequence: stage == 0 ? -1 : stage,
      stage: stage,
    );
    if (wave == null) throw ArgumentError('No certified procedural stage');
    return level(wave.configuration);
  }

  static GameConfiguration dynamicEndless({int seed = 17}) =>
      PhysicalEndlessDevelopment.configuration(
        seed: seed,
        partialRenewal: true,
      );

  static GameConfiguration endless({
    int seed = 17,
    bool holding = true,
    bool manualBalance = false,
    bool liveRenewal = false,
    bool earlyRenewal = false,
    bool mysteryCargo = false,
    bool rollingRenewal = false,
    int checkpointInterval = 128,
  }) => PhysicalAllMechanicsDevelopment.endless(
    seed: seed,
    holding: holding,
    manualBalance: manualBalance,
    liveRenewal: liveRenewal,
    earlyRenewal: earlyRenewal,
    mysteryCargo: mysteryCargo,
    rollingRenewal: rollingRenewal,
    checkpointInterval: checkpointInterval,
  );
}
