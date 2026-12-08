import 'dart:convert';

import 'package:game_core/game_core.dart';

import 'physical_development_content.dart';
import 'physical_production_manifest.g.dart';

/// A measured constructive witness, not an optimal solution or player rating.
/// The score is a versioned technical difficulty heuristic only.
final class PhysicalProductionLevel {
  PhysicalProductionLevel(this.recipe, EndlessWave wave)
    : configuration = wave.configuration,
      moves = wave.physicalCertificate!.costs['moves']!,
      turns = wave.physicalCertificate!.costs['turns']!,
      waits = wave.physicalCertificate!.costs['waits']!,
      steps = wave.physicalCertificate!.steps.length,
      layers = wave.configuration.arenaProfile!.layerLimit,
      fingerprint = wave.physicalCertificate!.initialFingerprint;

  PhysicalProductionLevel._(
    this.recipe,
    this.configuration,
    this.moves,
    this.turns,
    this.waits,
    this.steps,
    this.fingerprint,
  ) : layers = configuration.arenaProfile!.layerLimit;

  final PhysicalAdvancedGenerationRecipe recipe;
  final GameConfiguration configuration;
  final int moves, turns, waits, steps, layers;
  final String fingerprint;

  static Map<String, Object?> recipeData(PhysicalAdvancedGenerationRecipe r) =>
      {
        'seed': r.seed,
        'stage': r.stage,
        'family': r.family.name,
        'manual': r.manualBalance,
        'holding': r.holding,
        'separate': r.separateStorage,
        'bidirectional': r.bidirectional,
        'packing': r.packingSeed,
        'delay': r.linkedDelayTurns,
        if (r.layoutVariant != 0) 'layout': r.layoutVariant,
        if (r.wagonFlow != 0) 'wagonFlow': r.wagonFlow,
      };

  Map<String, Object?> toCompiledRow() => {
    'recipe': recipeData(recipe),
    'id': configuration.id.value,
    'attempt': int.parse(
      configuration.id.value.split('/').last.split('-').first,
    ),
    'fingerprint': fingerprint,
    'moves': moves,
    'turns': turns,
    'waits': waits,
    'steps': steps,
  };

  factory PhysicalProductionLevel.fromCompiledRow(Map<String, Object?> row) {
    final data = Map<String, Object?>.from(row['recipe'] as Map);
    final recipe = PhysicalAdvancedGenerationRecipe(
      seed: data['seed'] as int,
      stage: data['stage'] as int,
      family: PhysicalAdvancedGenerationFamily.values.byName(
        data['family'] as String,
      ),
      manualBalance: data['manual'] as bool,
      holding: data['holding'] as bool,
      separateStorage: data['separate'] as bool,
      bidirectional: data['bidirectional'] as bool,
      packingSeed: data['packing'] as int?,
      linkedDelayTurns: data['delay'] as int,
      layoutVariant: (data['layout'] as int?) ?? 0,
      wagonFlow: (data['wagonFlow'] as int?) ?? 0,
    );
    final fingerprint = row['fingerprint'] as String;
    final config = const PhysicalAdvancedProceduralGenerator().reconstruct(
      recipe,
      attempt: row['attempt'] as int,
      expectedFingerprint: fingerprint,
    );
    final moves = row['moves'] as int,
        turns = row['turns'] as int,
        waits = row['waits'] as int,
        steps = row['steps'] as int;
    if (config.id.value != row['id'] ||
        config.initialCargoIds.length != recipe.cargoCount ||
        moves <= 0 ||
        turns <= 0 ||
        waits < 0 ||
        steps <= 0 ||
        steps > PhysicalAdvancedProceduralGenerator.maximumSteps ||
        waits > steps) {
      throw ArgumentError('Invalid compiled physical metadata');
    }
    return PhysicalProductionLevel._(
      recipe,
      config,
      moves,
      turns,
      waits,
      steps,
      fingerprint,
    );
  }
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
  static const legacyExtensionCount = 20;
  static const extensionCount = 24;
  static const levelCount = 4 + extensionCount;
  static const maximumSeedAttempts = 4;
  static bool get hasCompiledManifest =>
      physicalProductionManifestJson.isNotEmpty;
  static final _compiled = hasCompiledManifest
      ? readManifest(physicalProductionManifestJson)
      : null;
  static final List<PhysicalProductionLevel> extension =
      _compiled?.$2 ?? _generate();
  static final JourneyCampaign catalog = _build();

  static PhysicalAdvancedGenerationRecipe _foundationRecipe(int stage) =>
      PhysicalAdvancedGenerationRecipe(
        seed: 17,
        stage: stage,
        family: const [
          PhysicalAdvancedGenerationFamily.areasOnly,
          PhysicalAdvancedGenerationFamily.areasAndTransformation,
          PhysicalAdvancedGenerationFamily.allFive,
          PhysicalAdvancedGenerationFamily.allSix,
        ][stage],
        manualBalance: stage >= 2,
      );

  /// Explicit offline build step. Always run the current solver, even if a
  /// previous generated manifest is present. Never accept a stale witness.
  static String compileManifest() {
    const generator = PhysicalAdvancedProceduralGenerator();
    final base = <PhysicalProductionLevel>[];
    for (var i = 0; i < 4; i++) {
      final recipe = _foundationRecipe(i);
      final wave = generator.generate(recipe);
      if (wave == null || wave.physicalCertificate == null) {
        throw StateError('Uncertified foundation $i');
      }
      base.add(PhysicalProductionLevel(recipe, wave));
    }
    return jsonEncode({
      'schema': 1,
      'campaignVersion': 3,
      'base': base.map((e) => e.toCompiledRow()).toList(),
      'extension': _generate().map((e) => e.toCompiledRow()).toList(),
    });
  }

  /// Only embedded, version-controlled build output belongs here. It contains
  /// no imported user data. Fail closed on changed content or malformed rows.
  static (List<PhysicalProductionLevel>, List<PhysicalProductionLevel>)
  readManifest(String source) {
    final data = jsonDecode(source) as Map;
    if (data['schema'] != 1 || data['campaignVersion'] != 3) {
      throw ArgumentError('Unsupported physical campaign manifest');
    }
    List<PhysicalProductionLevel> read(Object? value, int count) {
      if (value is! List || value.length != count) {
        throw ArgumentError('Invalid compiled physical level count');
      }
      return List.unmodifiable(
        value.map(
          (e) => PhysicalProductionLevel.fromCompiledRow(
            Map<String, Object?>.from(e as Map),
          ),
        ),
      );
    }

    final base = read(data['base'], 4),
        ext = read(data['extension'], extensionCount);
    for (var i = 0; i < base.length; i++) {
      if (jsonEncode(PhysicalProductionLevel.recipeData(base[i].recipe)) !=
          jsonEncode(
            PhysicalProductionLevel.recipeData(_foundationRecipe(i)),
          )) {
        throw ArgumentError('Invalid compiled foundation recipe');
      }
    }
    if ([...base, ...ext].map((e) => e.configuration.id).toSet().length !=
        levelCount) {
      throw ArgumentError('Duplicate compiled level');
    }
    for (var i = 1; i < ext.length; i++) {
      if (i == 6 || i == 13 || i == legacyExtensionCount) continue;
      if (ext[i - 1].score > ext[i].score)
        throw ArgumentError('Compiled level order');
    }
    return (base, ext);
  }

  static List<PhysicalProductionLevel> _generate() {
    const generator = PhysicalAdvancedProceduralGenerator();
    const practice = [
      PhysicalAdvancedGenerationFamily.areasOnly,
      PhysicalAdvancedGenerationFamily.transformationOnly,
      PhysicalAdvancedGenerationFamily.areasAndTransformation,
    ];
    final out = <PhysicalProductionLevel>[];
    for (var i = 0; i < legacyExtensionCount; i++) {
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
    // Append a separate harbor: never reorder the already shipped v2 prefix.
    final dense = <PhysicalProductionLevel>[];
    for (var i = 0; i < extensionCount - legacyExtensionCount; i++) {
      final recipe = PhysicalAdvancedGenerationRecipe(
        seed: 320 + 16 * i,
        stage: 3,
        manualBalance: true,
        layoutVariant: 1 + i % 2,
        wagonFlow: 1 + i ~/ 2,
        holding: i.isEven,
        linkedDelayTurns: 1 + i,
      );
      final wave = generator.generate(recipe);
      if (wave == null || wave.physicalCertificate == null) {
        throw StateError('Uncertified dense production slot $i');
      }
      dense.add(PhysicalProductionLevel(recipe, wave));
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
      ...(dense..sort(compare)),
    ]);
  }

  static JourneyCampaign _build() {
    final base = PhysicalDevelopmentContent.advancedDynamicCampaign(
      compiledConfigurations: _compiled?.$1
          .map((e) => e.configuration)
          .toList(),
    );
    final labels = [
      'journeyPhysicalPortPractice',
      'journeyPhysicalPortCombined',
      'journeyPhysicalPortExpert',
      'journeyPhysicalPortDense',
    ];
    final ports = [
      ...base.ports,
      for (var i = 0; i < labels.length; i++)
        JourneyPort(
          id: EntityId('physical-production-port-${i + 1}'),
          order: i + 1,
          nameKey: labels[i],
        ),
    ];
    final groups = [
      ...base.groups,
      for (var i = 0; i < labels.length; i++)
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
          : i < legacyExtensionCount
          ? 3
          : 4;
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
      version: base.version + 2,
      startLevelId: base.startLevelId,
      status: JourneyContentStatus.development,
      versionPolicy: base.versionPolicy,
      ports: ports,
      groups: groups,
      levels: levels,
    );
  }
}
