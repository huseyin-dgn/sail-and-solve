import 'package:game_core/game_core.dart';

GenerationConfiguration generationRecipe(Map<String, Object?> value) {
  const keys = {
    'schema',
    'seed',
    'cargo',
    'maximumCargo',
    'profile',
    'layers',
    'mechanic',
    'tactical',
    'storageTutorial',
    'attempts',
    'moveLimit',
    'strategy',
    'maxVisited',
    'maxExpanded',
    'maxDepth',
    'maxBytes',
    'verticalPercent',
    'minimumFillRatio',
    'maximumFillRatio',
    'minimumGraphDepth',
    'maximumDirectBlockers',
    'minimumShipUnits',
    'maximumShipUnits',
    'storageCapacity',
    'retrievals',
    'shapes',
    'timeMilliseconds',
    'colors',
    'categories',
    'namespace',
  };
  if (value.keys.any((key) => !keys.contains(key)))
    throw ArgumentError('Unknown generation recipe field');
  if (value['schema'] != null && value['schema'] != 1)
    throw ArgumentError('Recipe schema');
  final kind = value['profile'] as String? ?? 'normal';
  if (!['normal', 'narrow', 'dense', 'irregular'].contains(kind))
    throw ArgumentError('Arena profile');
  final layers = value['layers'] as int? ?? (kind == 'dense' ? 4 : 2);
  final profile = ArenaProfile(
    size: GridSize(width: kind == 'narrow' ? 190 : 620, height: 560),
    layerLimit: 8,
    difficultyKey: kind,
    narrow: kind == 'narrow',
    allowFullyCoveredCargo: true,
    usableRegions: kind != 'irregular'
        ? null
        : [
            const ArenaRegion(column: 0, row: 0, width: 300, length: 560),
            const ArenaRegion(column: 300, row: 0, width: 320, length: 280),
          ],
  );
  return GenerationConfiguration(
    seed: value['seed'] as int? ?? 1,
    cargoCount: value['cargo'] as int? ?? 6,
    maximumCargoCount: value['maximumCargo'] as int?,
    profile: profile,
    layers: layers,
    colors: value['colors'] as int? ?? 3,
    categories: value['categories'] as int? ?? 2,
    identityNamespace: value['namespace'] as String?,
    verticalPercent: value['verticalPercent'] as int? ?? 50,
    minimumFillRatio: (value['minimumFillRatio'] as num?)?.toDouble() ?? 0,
    maximumFillRatio: (value['maximumFillRatio'] as num?)?.toDouble(),
    minimumGraphDepth: value['minimumGraphDepth'] as int? ?? 0,
    maximumDirectBlockers: value['maximumDirectBlockers'] as int?,
    minimumShipUnits: value['minimumShipUnits'] as int? ?? 1,
    maximumShipUnits: value['maximumShipUnits'] as int?,
    storageCapacity: value['storageCapacity'] as int? ?? 2,
    retrievals: value['retrievals'] as int? ?? 1,
    shapes: value['shapes'] == null
        ? null
        : (value['shapes'] as List)
              .map(
                (s) => GenerationShape(
                  size: CargoSize(
                    id: EntityId(s['id'] as String),
                    capacityUnits: s['units'] as int,
                    weight: s['weight'] as num,
                  ),
                  width: s['width'] as int,
                  length: s['length'] as int,
                  weight: s['frequency'] as int,
                ),
              )
              .toList(),
    timePolicy: value['timeMilliseconds'] == null
        ? null
        : GameTimePolicy(
            limitMilliseconds: value['timeMilliseconds'] as int,
            animationTime: GameAnimationTime.exclude,
            backgroundTime: GameBackgroundTime.pause,
            deadlineRule: GameDeadlineRule.inclusiveCommands,
            expiryRule: GameExpiryRule.freezePendingAndLose,
            rewind: GameTimeRewind.preserveElapsed,
          ),
    mechanic: GenerationMechanic.values.byName(
      value['mechanic'] as String? ?? 'ordinary',
    ),
    tactical: value['tactical'] as bool? ?? false,
    storageTutorial: value['storageTutorial'] as bool? ?? false,
    maxAttempts: value['attempts'] as int? ?? 3,
    moveLimit: value['moveLimit'] as int?,
    solverBudget: SolverBudget(
      strategy: SolverStrategy.values.byName(
        value['strategy'] as String? ?? 'greedy',
      ),
      maxVisited: value['maxVisited'] as int? ?? 10000,
      maxExpanded: value['maxExpanded'] as int? ?? 2000,
      maxDepth: value['maxDepth'] as int? ?? 500,
      maxBytes: value['maxBytes'] as int? ?? 64000000,
    ),
  );
}
