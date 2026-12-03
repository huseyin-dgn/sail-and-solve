import 'package:game_core/game_core.dart';

import 'cargo_balance_level.dart';
import 'consequence_level.dart';
import 'dense_arena_levels.dart';
import 'future_move_level.dart';
import 'linked_cargo_level.dart';
import 'transformation_level.dart';

/// Technical development content, never a production campaign/difficulty curve.
abstract final class JourneyDevelopmentCampaign {
  static DenseArenaLevel? _current;
  static final JourneyCampaign catalog = _build();
  static EntityId id(String value) => EntityId(value);
  static DenseArenaLevel level(EntityId key) {
    if (_current?.configuration.id == key) return _current!;
    var value = switch (key.value) {
      'dense-simple' => DenseArenaExamples.build(ArenaExample.simple),
      'dense-medium' => DenseArenaExamples.build(ArenaExample.medium),
      'development-future-move' => FutureMoveDevelopmentLevel.build(),
      'development-consequence' => ConsequenceDevelopmentLevel.build(),
      'development-linked-cargo' => LinkedCargoDevelopmentLevel.build(),
      'development-cargo-balance' => CargoBalanceDevelopmentLevel.build(),
      'development-transformation' => TransformationDevelopmentLevel.build(),
      'development-transformation-combined' =>
        TransformationDevelopmentLevel.build(combined: true),
      _ => throw ArgumentError('Unknown development level'),
    };
    if (key.value == 'dense-simple') {
      final c = value.configuration;
      final timed = GameConfiguration(
        id: c.id,
        arenaProfile: c.arenaProfile,
        mode: c.mode,
        initialTransfer: c.initialTransfer,
        matchingCatalog: c.matching.catalog,
        groups: c.groups,
        moveLimit: c.moveLimit,
        undoLimit: c.undoLimit,
        // Explicit development allowances; production economy is undecided.
        assistance: AssistancePolicy(
          modes: {GameMode.journey},
          rewindPolicy: AssistanceRewindPolicy.preserveSpentAndBarrierOnGrant,
          includeUndo: true,
          includeCheckpoint: true,
          grants: {
            AssistanceKind.hint: AssistanceGrant(
              uses: 3,
              amount: 0,
              maximum: 0,
            ),
            AssistanceKind.storageCapacity: AssistanceGrant(
              uses: 1,
              amount: 1,
              maximum: 4,
            ),
            AssistanceKind.retrieval: AssistanceGrant(
              uses: 1,
              amount: 1,
              maximum: 4,
            ),
            AssistanceKind.time: AssistanceGrant(
              uses: 1,
              amount: 30000,
              maximum: 330000,
            ),
          },
        ),
        checkpointPolicy: CheckpointPolicy(
          restoreLimit: 2,
          authorize: (_, _, moves) => moves,
        ),
        timePolicy: GameTimePolicy(
          limitMilliseconds: 300000,
          animationTime: GameAnimationTime.exclude,
          backgroundTime: GameBackgroundTime.pause,
          deadlineRule: GameDeadlineRule.inclusiveCommands,
          expiryRule: GameExpiryRule.freezePendingAndLose,
          rewind: GameTimeRewind.preserveElapsed,
        ),
      );
      value = DenseArenaLevel(
        value.example,
        timed,
        value.layout,
        value.walkthrough,
      );
    }
    _current = value;
    return value;
  }

  static JourneyCampaign _build() {
    final ids = [
      'dense-simple',
      'dense-medium',
      'development-future-move',
      'development-consequence',
      'development-linked-cargo',
      'development-cargo-balance',
      'development-transformation',
      'development-transformation-combined',
    ];
    return JourneyCampaign(
      id: id('journey-development'),
      version: 1,
      startLevelId: id(ids.first),
      status: JourneyContentStatus.development,
      versionPolicy: JourneyVersionPolicy.exactLevelVersion,
      ports: [
        JourneyPort(
          id: id('port-foundations'),
          order: 0,
          nameKey: 'journeyPortFoundations',
        ),
        JourneyPort(
          id: id('port-mechanics'),
          order: 1,
          nameKey: 'journeyPortMechanics',
        ),
      ],
      groups: [
        JourneyGroup(
          id: id('group-foundations'),
          portId: id('port-foundations'),
          order: 0,
          nameKey: 'journeyPortFoundations',
        ),
        JourneyGroup(
          id: id('group-mechanics'),
          portId: id('port-mechanics'),
          order: 1,
          nameKey: 'journeyPortMechanics',
        ),
      ],
      levels: [
        for (var i = 0; i < ids.length; i++)
          JourneyLevel(
            id: id(ids[i]),
            version: 1,
            order: i,
            portId: id(i < 2 ? 'port-foundations' : 'port-mechanics'),
            groupId: id(i < 2 ? 'group-foundations' : 'group-mechanics'),
            nameKey: 'journeyLevel$i',
            difficulty: i < 2 ? Difficulty.easy : Difficulty.medium,
            status: JourneyContentStatus.development,
            unlockAfter: i == 0 ? null : id(ids[i - 1]),
            solutionVerified: true,
            // Development evidence thresholds only; not a production policy.
            stars: JourneyStarPolicy(
              version: 1,
              two: JourneyStarRequirement(
                maxMoves: i == 0
                    ? 16
                    : i == 1
                    ? 30
                    : 100,
              ),
              three: JourneyStarRequirement(
                maxMoves: i == 0
                    ? 12
                    : i == 1
                    ? 24
                    : 80,
                maxUndo: 0,
                maxAssistance: 0,
              ),
            ),
            mechanics: i < 2
                ? {}
                : i == 2
                ? {JourneyMechanic.futureMove}
                : i == 3
                ? {JourneyMechanic.consequence, JourneyMechanic.futureMove}
                : i == 4
                ? {JourneyMechanic.linkedCargo, JourneyMechanic.futureMove}
                : i == 5
                ? {JourneyMechanic.balance}
                : i == 6
                ? {JourneyMechanic.transformation}
                : JourneyMechanic.values,
            buildConfiguration: () => level(id(ids[i])).configuration,
          ),
      ],
    );
  }
}
