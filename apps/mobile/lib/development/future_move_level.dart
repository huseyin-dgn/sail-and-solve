import 'package:game_core/game_core.dart';

import 'dense_arena_levels.dart';

/// GC-10 development fixture only. Reuses the authored medium arena and its
/// multi-blockers; none of the three PRO-02 levels or production chapters change.
abstract final class FutureMoveDevelopmentLevel {
  static DenseArenaLevel build() {
    final base = DenseArenaExamples.build(ArenaExample.medium);
    final original = base.configuration;
    final configuration = GameConfiguration(
      arenaProfile: base.configuration.arenaProfile,
      id: EntityId('development-future-move'),
      mode: original.mode,
      initialTransfer: original.initialTransfer,
      matchingCatalog: original.matching.catalog,
      moveLimit: 100,
      undoLimit: original.undoLimit,
      groups: original.groups,
      futureMove: FutureMoveConfiguration(
        enabled: true,
        delays: {
          DenseArenaExamples.cargoId(ArenaExample.medium, 0, 0): 3,
          DenseArenaExamples.cargoId(ArenaExample.medium, 0, 3): 1,
          DenseArenaExamples.cargoId(ArenaExample.medium, 1, 0): 4,
        },
        maxPending: 3,
        cancellationLimit: 2,
        // Explicit fixture policy, not a production cancellation decision.
        cancellationConsumesMove: true,
      ),
    );
    return DenseArenaLevel(
      base.example,
      configuration,
      base.layout,
      base.walkthrough,
    );
  }
}
