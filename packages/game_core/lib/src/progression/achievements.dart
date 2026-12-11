import 'xp.dart';

enum PlayerMetric {
  journeyWins,
  journeyLosses,
  uniqueLevels,
  stars,
  threeStars,
  ports,
  physicalCargo,
  obligations,
  ships,
  waves,
  stage,
  activeMilliseconds,
  moves,
  assistance,
  undo,
  checkpoints,
  storageUses,
  future,
  consequence,
  linked,
  balance,
  transformation,
  unassistedWins,
  playerLevel,
}

enum AchievementScope { cumulative, singleResult }

enum AchievementCategory {
  journey,
  stars,
  ports,
  cargo,
  ships,
  endless,
  future,
  consequence,
  linked,
  balance,
  transformation,
  unassisted,
  playerLevel,
}

final class AchievementDefinition {
  AchievementDefinition({
    required this.id,
    required this.version,
    required this.titleKey,
    required this.descriptionKey,
    required this.category,
    required this.metric,
    required this.target,
    this.scope = AchievementScope.cumulative,
    this.hidden = false,
    this.enabled = true,
    Iterable<String> dependencies = const [],
    this.rewardId,
  }) : dependencies = List.unmodifiable(dependencies) {
    progressionId(id);
    progressionId(titleKey);
    progressionId(descriptionKey);
    progressionNumber(version);
    progressionNumber(target);
    if (target == 0 || version == 0) throw ArgumentError('Invalid achievement');
  }
  final String id, titleKey, descriptionKey;
  final int version, target;
  final AchievementCategory category;
  final PlayerMetric metric;
  final AchievementScope scope;
  final bool hidden, enabled;
  final List<String> dependencies;
  final String? rewardId;
}

final class AchievementProgress {
  const AchievementProgress(this.value, this.unlockedAt);
  final int value;
  final int? unlockedAt;
  bool get unlocked => unlockedAt != null;
  Map<String, Object?> toJson() => {'value': value, 'unlockedAt': unlockedAt};
  factory AchievementProgress.fromJson(Map value) => AchievementProgress(
    progressionNumber(value['value']),
    value['unlockedAt'] == null ? null : progressionNumber(value['unlockedAt']),
  );
}

final class AchievementCatalog {
  AchievementCatalog(Iterable<AchievementDefinition> entries)
    : definitions = List.unmodifiable(entries) {
    if (definitions.length > 512 ||
        definitions.map((d) => d.id).toSet().length != definitions.length) {
      throw ArgumentError('Duplicate/oversize achievement catalog');
    }
    final byId = {for (final d in definitions) d.id: d};
    final visiting = <String>{}, visited = <String>{};
    final sorted = <AchievementDefinition>[];
    void visit(String id) {
      if (visited.contains(id)) return;
      final d = byId[id];
      if (d == null || !visiting.add(id))
        throw ArgumentError('Achievement dependency cycle/missing reference');
      for (final dependency in d.dependencies) {
        visit(dependency);
      }
      visiting.remove(id);
      visited.add(id);
      sorted.add(d);
    }

    for (final d in definitions) {
      visit(d.id);
    }
    ordered = List.unmodifiable(sorted);
  }
  final List<AchievementDefinition> definitions;
  late final List<AchievementDefinition> ordered;
  Map<String, AchievementProgress> evaluate({
    required Map<String, AchievementProgress> previous,
    required Map<PlayerMetric, int> cumulative,
    required Map<PlayerMetric, int> result,
    required int sequence,
  }) {
    final next = {...previous};
    for (final d in ordered) {
      if (!d.enabled) continue;
      final old = next[d.id] ?? const AchievementProgress(0, null);
      final measured =
          (d.scope == AchievementScope.cumulative
              ? cumulative
              : result)[d.metric] ??
          0;
      progressionNumber(measured);
      final value = measured > old.value ? measured : old.value;
      final ready =
          value >= d.target &&
          d.dependencies.every((id) => next[id]?.unlocked == true);
      next[d.id] = AchievementProgress(
        value,
        old.unlockedAt ?? (ready ? sequence : null),
      );
    }
    return Map.unmodifiable(next);
  }
}

/// A hidden definition never exposes its title, condition, progress or reward.
enum AchievementStatus { locked, inProgress, completed, claimed }

final class AchievementView {
  AchievementView(
    AchievementDefinition definition,
    AchievementProgress progress, {
    required this.claimable,
    required this.claimed,
    this.dependenciesMet = true,
  }) : id = definition.id,
       hidden = definition.hidden && !progress.unlocked,
       titleKey = definition.hidden && !progress.unlocked
           ? null
           : definition.titleKey,
       descriptionKey = definition.hidden && !progress.unlocked
           ? null
           : definition.descriptionKey,
       value = definition.hidden && !progress.unlocked ? null : progress.value,
       target = definition.hidden && !progress.unlocked
           ? null
           : definition.target,
       unlocked = progress.unlocked;
  final String id;
  final String? titleKey, descriptionKey;
  final int? value, target;
  final bool hidden, unlocked, claimable, claimed, dependenciesMet;
  AchievementStatus get status => claimed
      ? AchievementStatus.claimed
      : unlocked
      ? AchievementStatus.completed
      : !dependenciesMet || hidden || (value ?? 0) == 0
      ? AchievementStatus.locked
      : AchievementStatus.inProgress;
}
