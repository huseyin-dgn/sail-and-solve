import '../modes/game_mode.dart';
import '../rules/game_engine.dart';
import '../rules/game_outcome.dart';
import 'entity_id.dart';
import 'journey_stars.dart';

enum JourneyMechanic {
  futureMove,
  consequence,
  linkedCargo,
  balance,
  transformation,
}

enum JourneyContentStatus { development, production, unavailable }

enum JourneyVersionPolicy { exactLevelVersion }

enum JourneyMapStatus { completed, playable, locked }

/// Read-only presentation contract; colors and graphics stay outside Core.
final class JourneyMapNode {
  const JourneyMapNode(
    this.level,
    this.status,
    this.page,
    this.position, [
    this.bestStars,
  ]);
  final JourneyLevel level;
  final JourneyMapStatus status;
  final int page, position;
  final int? bestStars;
  bool get starsKnown => bestStars != null;
  int get maximumStars => JourneyStarAward.maximum;
}

final class JourneyMapSnapshot {
  JourneyMapSnapshot(
    JourneyCampaign campaign,
    JourneyProgress progress, {
    int pageSize = 8,
  }) {
    if (pageSize <= 0) throw ArgumentError('Invalid Journey page size');
    campaign.validateProgress(progress);
    ports = campaign.ports;
    final positions = <EntityId, int>{};
    nodes = List.unmodifiable([
      for (final level in campaign.levels)
        JourneyMapNode(
          level,
          campaign.completed(progress, level)
              ? JourneyMapStatus.completed
              : campaign.unlocked(progress, level.id)
              ? JourneyMapStatus.playable
              : JourneyMapStatus.locked,
          (positions[level.portId] ?? 0) ~/ pageSize,
          (positions.update(level.portId, (n) => n + 1, ifAbsent: () => 1) -
                  1) %
              pageSize,
          progress.bestStars(level),
        ),
    ]);
    nextPlayable = nodes
        .where((n) => n.status == JourneyMapStatus.playable)
        .firstOrNull
        ?.level;
  }
  late final List<JourneyPort> ports;
  late final List<JourneyMapNode> nodes;
  late final JourneyLevel? nextPlayable;
}

final class JourneyPort {
  const JourneyPort({
    required this.id,
    required this.order,
    required this.nameKey,
  });
  final EntityId id;
  final int order;
  final String nameKey;
}

final class JourneyGroup {
  const JourneyGroup({
    required this.id,
    required this.portId,
    required this.order,
    required this.nameKey,
  });
  final EntityId id, portId;
  final int order;
  final String nameKey;
}

final class JourneyLevel {
  JourneyLevel({
    required this.id,
    required this.version,
    required this.order,
    required this.portId,
    required this.groupId,
    required this.nameKey,
    required this.difficulty,
    required this.status,
    required this.unlockAfter,
    required Iterable<JourneyMechanic> mechanics,
    required this.buildConfiguration,
    required this.solutionVerified,
    this.stars,
  }) : mechanics = Set.unmodifiable(mechanics) {
    if (version <= 0 || order < 0 || nameKey.isEmpty)
      throw ArgumentError('Invalid Journey level metadata');
  }
  final EntityId id, portId, groupId;
  final EntityId? unlockAfter;
  final int version, order;
  final String nameKey;
  final Difficulty difficulty;
  final JourneyContentStatus status;
  final bool solutionVerified;
  final JourneyStarPolicy? stars;
  final Set<JourneyMechanic> mechanics;
  final GameConfiguration Function() buildConfiguration;
}

final class JourneyCampaign {
  JourneyCampaign({
    required this.id,
    required this.version,
    required this.startLevelId,
    required Iterable<JourneyPort> ports,
    required Iterable<JourneyGroup> groups,
    required Iterable<JourneyLevel> levels,
    required this.status,
    required this.versionPolicy,
  }) : ports = List.unmodifiable(
         ports.toList()..sort((a, b) => a.order.compareTo(b.order)),
       ),
       groups = List.unmodifiable(
         groups.toList()..sort((a, b) => a.order.compareTo(b.order)),
       ),
       levels = List.unmodifiable(
         levels.toList()..sort((a, b) => a.order.compareTo(b.order)),
       ) {
    void unique(Iterable<EntityId> ids) {
      if (ids.toSet().length != ids.length)
        throw ArgumentError('Duplicate Journey identity');
    }

    void orders(Iterable<int> values) {
      if (values.any((v) => v < 0) || values.toSet().length != values.length)
        throw ArgumentError('Invalid Journey order');
    }

    if (version <= 0 || this.levels.isEmpty)
      throw ArgumentError('Invalid campaign version/content');
    unique(this.ports.map((p) => p.id));
    unique(this.groups.map((g) => g.id));
    unique(this.levels.map((l) => l.id));
    orders(this.ports.map((p) => p.order));
    orders(this.groups.map((g) => g.order));
    orders(this.levels.map((l) => l.order));
    if (this.levels.first.status == JourneyContentStatus.unavailable ||
        this.levels.first.id != startLevelId ||
        this.ports.isEmpty ||
        this.groups.isEmpty)
      throw ArgumentError('Missing start/port/group');
    for (final group in this.groups) {
      if (!this.ports.any((p) => p.id == group.portId) || group.nameKey.isEmpty)
        throw ArgumentError('Invalid group');
    }
    var previousPort = -1, previousGroup = -1;
    for (var i = 0; i < this.levels.length; i++) {
      final level = this.levels[i];
      final port = this.ports.where((p) => p.id == level.portId).firstOrNull;
      final group = this.groups
          .where((g) => g.id == level.groupId && g.portId == level.portId)
          .firstOrNull;
      if (port == null ||
          group == null ||
          port.order < previousPort ||
          group.order < previousGroup ||
          level.unlockAfter != (i == 0 ? null : this.levels[i - 1].id))
        throw ArgumentError(
          'Unreachable, cyclic or nonsequential Journey level',
        );
      if (i > 0 &&
          this.levels[i - 1].status == JourneyContentStatus.unavailable &&
          level.status != JourneyContentStatus.unavailable)
        throw ArgumentError('Unreachable playable level');
      previousPort = port.order;
      previousGroup = group.order;
      if (status == JourneyContentStatus.production &&
          level.status == JourneyContentStatus.development)
        throw ArgumentError('Development content cannot be production');
      if (level.status != JourneyContentStatus.unavailable) {
        if (!level.solutionVerified)
          throw ArgumentError('Unverified playable level');
        final configuration = level.buildConfiguration();
        if (configuration.id != level.id ||
            configuration.mode != GameMode.journey ||
            configuration.initialTransfer.fleet.loadingPoints.length != 3 ||
            !_sameMechanics(level.mechanics, configuration))
          throw ArgumentError(
            'Invalid Journey configuration/reference/mechanics',
          );
      }
    }
    if (this.ports.any(
          (p) => p.nameKey.isEmpty || !this.levels.any((l) => l.portId == p.id),
        ) ||
        this.groups.any((g) => !this.levels.any((l) => l.groupId == g.id)))
      throw ArgumentError('Empty Journey port/group');
  }
  final EntityId id, startLevelId;
  final int version;
  final JourneyContentStatus status;
  final JourneyVersionPolicy versionPolicy;
  final List<JourneyPort> ports;
  final List<JourneyGroup> groups;
  final List<JourneyLevel> levels;
  JourneyLevel? level(EntityId id) =>
      levels.where((l) => l.id == id).firstOrNull;
  JourneyLevel? next(EntityId id) {
    final i = levels.indexWhere((l) => l.id == id);
    return i < 0 || i + 1 == levels.length ? null : levels[i + 1];
  }

  JourneyLevel? previous(EntityId id) {
    final i = levels.indexWhere((l) => l.id == id);
    return i <= 0 ? null : levels[i - 1];
  }

  List<JourneyLevel> levelsInPort(EntityId port) =>
      List.unmodifiable(levels.where((l) => l.portId == port));
  bool completed(JourneyProgress progress, JourneyLevel level) =>
      progress.records.values.any(
        (r) =>
            r.won && r.levelId == level.id && r.levelVersion == level.version,
      );
  void validateProgress(JourneyProgress progress) {
    if (progress.campaignId != id || progress.campaignVersion > version)
      throw const JourneyDataException('incompatibleCampaign');
  }

  bool unlocked(JourneyProgress progress, EntityId id) {
    validateProgress(progress);
    final entry = level(id);
    if (entry == null || entry.status == JourneyContentStatus.unavailable)
      return false;
    // A previously completed current-version level remains replayable after reorder.
    return completed(progress, entry) ||
        entry.unlockAfter == null ||
        completed(progress, level(entry.unlockAfter!)!);
  }

  bool complete(JourneyProgress progress) => levels.every(
    (l) =>
        l.status != JourneyContentStatus.unavailable && completed(progress, l),
  );
  JourneyAttempt begin(
    JourneyProgress progress,
    EntityId levelId,
    EntityId sessionId,
  ) {
    if (!unlocked(progress, levelId))
      throw StateError('Journey level locked/unavailable');
    final entry = level(levelId)!;
    final configuration = entry.buildConfiguration();
    if (configuration.mode != GameMode.journey ||
        configuration.initialTransfer.fleet.loadingPoints.length != 3 ||
        configuration.id != entry.id ||
        !_sameMechanics(entry.mechanics, configuration))
      throw StateError('Configuration changed after validation');
    return JourneyAttempt._(this, entry, sessionId, configuration);
  }
}

bool _sameMechanics(Set<JourneyMechanic> expected, GameConfiguration config) {
  final actual = {
    if (config.futureMove?.enabled == true) JourneyMechanic.futureMove,
    if (config.consequence?.enabled == true) JourneyMechanic.consequence,
    if (config.linkedCargo?.enabled == true) JourneyMechanic.linkedCargo,
    if (config.initialTransfer.hasCargoBalance) JourneyMechanic.balance,
    if (config.transformation?.enabled == true) JourneyMechanic.transformation,
  };
  return actual.length == expected.length && actual.containsAll(expected);
}

final class JourneyAttempt {
  const JourneyAttempt._(
    this.campaign,
    this.level,
    this.sessionId,
    this.configuration,
  );
  final JourneyCampaign campaign;
  final JourneyLevel level;
  final EntityId sessionId;
  final GameConfiguration configuration;
  JourneyLevelResult finish(GameState state) {
    final outcome =
        state.outcome ?? const GameOutcomeEvaluator().evaluate(state);
    if (!identical(state.configuration, configuration) ||
        state.sessionId != sessionId ||
        !state.isTerminal ||
        outcome.kind != GameOutcomeKind.won &&
            outcome.kind != GameOutcomeKind.lost)
      throw StateError('Not a genuine terminal Journey attempt');
    return JourneyLevelResult._(
      campaign.id,
      level.id,
      level.version,
      sessionId,
      outcome.kind == GameOutcomeKind.won,
      state.movesUsed,
      state.configuration.timePolicy == null
          ? null
          : state.activeElapsedMilliseconds,
      outcome.completedGoalCount,
      outcome.initialCargoCount,
      Map.unmodifiable({
        'departedShips': outcome.departedShipCount,
        'transformations':
            state.transfer.transformation?.lineage.records.length ?? 0,
        'futureTransfers': state.futureMoves.operations.length,
        'undo': state.runtime.undoUsed,
        'assistance': state.runtime.helperUses,
        'checkpoint': state.runtime.checkpointsUsed,
      }),
      level.stars?.evaluate(state),
    );
  }
}

final class JourneyDataException implements Exception {
  const JourneyDataException(this.code);
  final String code;
}

final class JourneyLevelResult {
  const JourneyLevelResult._(
    this.campaignId,
    this.levelId,
    this.levelVersion,
    this.attemptId,
    this.won,
    this.moves,
    this.activeMilliseconds,
    this.completedGoals,
    this.initialGoals,
    this.mechanicStats,
    this.stars,
  );
  final EntityId campaignId, levelId, attemptId;
  final int levelVersion, moves, completedGoals, initialGoals;
  final int? activeMilliseconds;
  final bool won;
  final Map<String, int> mechanicStats;
  final JourneyStarAward? stars;
  bool get starsKnown => stars != null;
  Map<String, Object?> toJson() => {
    'campaign': campaignId.value,
    'level': levelId.value,
    'version': levelVersion,
    'attempt': attemptId.value,
    'won': won,
    'moves': moves,
    'milliseconds': activeMilliseconds,
    'completedGoals': completedGoals,
    'initialGoals': initialGoals,
    'mechanics': mechanicStats,
    if (stars != null) 'stars': stars!.toJson(),
  };
  static JourneyLevelResult _decode(Map value) {
    int number(String key) {
      final n = value[key];
      if (n is! int || n < 0) throw const JourneyDataException('corruptResult');
      return n;
    }

    final version = number('version'),
        goals = number('initialGoals'),
        completed = number('completedGoals'),
        won = value['won'];
    final time = value['milliseconds'];
    if (version == 0 ||
        won is! bool ||
        completed > goals ||
        won && (goals == 0 || completed != goals) ||
        time != null && (time is! int || time < 0))
      throw const JourneyDataException('corruptResult');
    final stats = value['mechanics'];
    if (stats is! Map ||
        stats.entries.any(
          (e) => e.key is! String || e.value is! int || e.value < 0,
        ))
      throw const JourneyDataException('corruptResult');
    return JourneyLevelResult._(
      EntityId(value['campaign'] as String),
      EntityId(value['level'] as String),
      version,
      EntityId(value['attempt'] as String),
      won,
      number('moves'),
      time as int?,
      completed,
      goals,
      Map.unmodifiable(Map<String, int>.from(stats)),
      value['stars'] == null
          ? null
          : JourneyStarAward.decode(value['stars'] as Map, won: won),
    );
  }
}

final class JourneyProgress {
  JourneyProgress({
    required this.campaignId,
    required this.campaignVersion,
    Map<EntityId, JourneyLevelResult> records = const {},
    Map<String, Object?> extras = const {},
  }) : records = Map.unmodifiable(records),
       extras = Map.unmodifiable(extras) {
    if (campaignVersion <= 0 ||
        this.records.entries.any(
          (e) => e.key != e.value.attemptId || e.value.campaignId != campaignId,
        ))
      throw const JourneyDataException('corruptProgress');
  }
  static const schemaVersion = 1;
  final EntityId campaignId;
  final int campaignVersion;
  final Map<EntityId, JourneyLevelResult> records;
  final Map<String, Object?> extras;
  JourneyProgress record(JourneyCampaign campaign, JourneyLevelResult result) {
    campaign.validateProgress(this);
    if (result.campaignId != campaignId)
      throw StateError('Result belongs to another campaign');
    if (records.containsKey(result.attemptId)) return this;
    final level = campaign.level(result.levelId);
    if (level == null ||
        level.version != result.levelVersion ||
        !campaign.unlocked(this, level.id))
      throw StateError('Result content mismatch');
    return JourneyProgress(
      campaignId: campaignId,
      campaignVersion: campaign.version,
      records: {...records, result.attemptId: result},
      extras: extras,
    );
  }

  int? bestStars(JourneyLevel level) {
    final values = records.values
        .where(
          (r) =>
              r.won &&
              r.levelId == level.id &&
              r.levelVersion == level.version &&
              r.stars != null &&
              (level.stars == null ||
                  r.stars!.policyVersion == level.stars!.version),
        )
        .map((r) => r.stars!.count);
    return values.isEmpty ? null : values.reduce((a, b) => a > b ? a : b);
  }

  int? bestMoves(JourneyLevel level) {
    final wins = records.values
        .where(
          (r) =>
              r.won && r.levelId == level.id && r.levelVersion == level.version,
        )
        .map((r) => r.moves);
    return wins.isEmpty ? null : wins.reduce((a, b) => a < b ? a : b);
  }

  int? bestTime(JourneyLevel level) {
    final times = records.values
        .where(
          (r) =>
              r.won && r.levelId == level.id && r.levelVersion == level.version,
        )
        .map((r) => r.activeMilliseconds)
        .whereType<int>();
    return times.isEmpty ? null : times.reduce((a, b) => a < b ? a : b);
  }

  Map<String, Object?> toJson() => {
    ...extras,
    'schema': schemaVersion,
    'campaign': campaignId.value,
    'campaignVersion': campaignVersion,
    'results': records.values.map((r) => r.toJson()).toList(),
  };
  factory JourneyProgress.fromJson(Object? value) {
    try {
      if (value is! Map) throw const JourneyDataException('corruptProgress');
      if (value['schema'] != schemaVersion)
        throw const JourneyDataException('unsupportedSchema');
      if (value['results'] is! List)
        throw const JourneyDataException('corruptProgress');
      final records = <EntityId, JourneyLevelResult>{};
      for (final raw in value['results'] as List) {
        if (raw is! Map) throw const JourneyDataException('corruptProgress');
        final record = JourneyLevelResult._decode(raw);
        if (records.containsKey(record.attemptId))
          throw const JourneyDataException('duplicateAttempt');
        records[record.attemptId] = record;
      }
      return JourneyProgress(
        campaignId: EntityId(value['campaign'] as String),
        campaignVersion: value['campaignVersion'] as int,
        records: records,
        extras: {
          for (final e in value.entries)
            if (e.key is String &&
                !{
                  'schema',
                  'campaign',
                  'campaignVersion',
                  'results',
                }.contains(e.key))
              e.key as String: e.value,
        },
      );
    } on JourneyDataException {
      rethrow;
    } catch (_) {
      throw const JourneyDataException('corruptProgress');
    }
  }
}
