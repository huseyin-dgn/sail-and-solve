// Separate local review entry point. Never routed from the production app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../application/harbor_session.dart';
import '../presentation/localization.dart';
import '../presentation/prototype/dense_harbor_screen.dart';
import '../presentation/theme/app_theme.dart';
import 'cargo_balance_level.dart';
import 'consequence_level.dart';
import 'dense_arena_levels.dart';
import 'future_move_level.dart';
import 'generated_arena_level.dart';
import 'linked_cargo_level.dart';
import 'spatial_arena_levels.dart';
import 'transformation_level.dart';

void main() {
  final name = Uri.base.queryParameters['scene'] ?? 'normal';
  final level = switch (name) {
    '30-cargo' => SpatialArenaExamples.build(SpatialArenaExample.normal),
    '48-narrow' => SpatialArenaExamples.build(SpatialArenaExample.narrow),
    '96-technical' => SpatialArenaExamples.build(SpatialArenaExample.dense),
    'future-pending' => FutureMoveDevelopmentLevel.build(),
    'linked' => LinkedCargoDevelopmentLevel.build(),
    'consequence' => ConsequenceDevelopmentLevel.build(),
    'balance' => CargoBalanceDevelopmentLevel.build(),
    'transformation' => TransformationDevelopmentLevel.build(),
    'won' || 'lost' => SpatialArenaExamples.tactical(),
    'generated30-verified' => _generated(30),
    'generated48-verified' => _generated(48),
    _ => DenseArenaExamples.build(ArenaExample.medium),
  };
  final session = HarborSession(
    configuration: level.configuration,
    autoTick: false,
  );
  void apply(GameCommandResult? result) {
    if (result?.isApplied != true) throw StateError('Review command failed');
    session.finishAnimation(session.transition!.serial);
  }

  if (name == 'future-pending') {
    final (cargo, ship) = level.walkthrough.first;
    apply(session.move(session.select(cargo)!, CargoDestination.ship(ship)));
  }
  if (name == 'won') {
    for (final (cargo, ship) in level.walkthrough) {
      apply(session.move(session.select(cargo)!, CargoDestination.ship(ship)));
    }
  }
  if (name == 'lost') {
    apply(
      session.move(
        session.select(EntityId('tactical-red-b'))!,
        CargoDestination.ship(EntityId('tactical-red')),
      ),
    );
  }
  runApp(
    MaterialApp(
      theme: AppTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: DenseHarborScreen(level: level, session: session),
    ),
  );
}

// Explicit bounded construction/proof happens once at developer startup,
// never in build(), a painter, an animation callback or the player app.
DenseArenaLevel _generated(int count) {
  final result = const ProceduralLevelGenerator().generate(
    GenerationConfiguration(
      seed: 2,
      cargoCount: count,
      layers: count == 30 ? 3 : 4,
      maxAttempts: 1,
      profile: ArenaProfile(
        size: GridSize(width: 620, height: 560),
        layerLimit: 8,
        difficultyKey: 'dense',
        allowFullyCoveredCargo: true,
      ),
      solverBudget: SolverBudget(
        strategy: SolverStrategy.greedy,
        maxExpanded: 2000,
        maxVisited: 10000,
        maxDepth: count * 4 + 10,
        maxBytes: 96000000,
      ),
    ),
  );
  if (result.status != GenerationStatus.verified)
    throw StateError('${result.status}');
  return verifiedGeneratedArena(result.level!);
}
