import 'package:game_core/game_core.dart';

import 'arena_layout.dart';
import 'dense_arena_levels.dart';

/// Offline/development adapter. No search is performed by the renderer.
/// Only a certificate replayed against the exact configuration is accepted.
DenseArenaLevel verifiedGeneratedArena(GeneratedLevel generated) {
  final initial = GameState.initial(
    configuration: generated.configuration,
    sessionId: EntityId('generated-${generated.seed}'),
  );
  final started = const GameEngine()
      .execute(initial, StartGame(sessionId: initial.sessionId))
      .state;
  if (!generated.certificate.verify(started)) {
    throw ArgumentError(
      'Generated arena requires an independently replayed proof',
    );
  }
  return DenseArenaLevel(
    ArenaExample.hard,
    generated.configuration,
    ArenaLayout(
      size: generated.configuration.arenaProfile!.size,
      configuration: generated.configuration,
      placements: [
        for (final p in generated.placements)
          ArenaPlacement(
            cargoId: p.cargoId,
            anchor: GridPosition(column: p.column, row: p.row),
            layer: p.layer,
            footprint: GridSize(width: p.width, height: p.length),
            visualHeight: p.height,
            rotation: p.vertical
                ? CargoRotation.degrees90
                : CargoRotation.degrees0,
            drawOrder: p.layer * 1000000 + p.row * 1000 + p.column,
          ),
      ],
    ),
    const [],
  );
}
