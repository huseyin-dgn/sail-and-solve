import 'xp.dart';

enum TutorialTopic {
  introduction,
  futureMove,
  consequence,
  linkedCargo,
  cargoBalance,
  cargoTransformation,
}

enum TutorialStatus { notStarted, inProgress, skipped, completed }

/// Content keys for the future visual layer, independent of campaign IDs.
final class TutorialDefinition {
  const TutorialDefinition(this.topic, this.steps);
  final TutorialTopic topic;
  final List<String> steps;
  static const catalog = [
    TutorialDefinition(TutorialTopic.introduction, [
      'selectCargo',
      'shipCargo',
      'helpers',
    ]),
    TutorialDefinition(TutorialTopic.futureMove, ['schedule', 'resolve']),
    TutorialDefinition(TutorialTopic.consequence, ['inspect', 'resolve']),
    TutorialDefinition(TutorialTopic.linkedCargo, [
      'inspectGroup',
      'transferGroup',
    ]),
    TutorialDefinition(TutorialTopic.cargoBalance, [
      'inspectBalance',
      'balanceShip',
    ]),
    TutorialDefinition(TutorialTopic.cargoTransformation, [
      'inspectRule',
      'transform',
    ]),
  ];
  static TutorialDefinition forTopic(TutorialTopic topic) =>
      catalog.firstWhere((d) => d.topic == topic);
}

final class TutorialProgress {
  const TutorialProgress({
    this.step = 0,
    this.status = TutorialStatus.notStarted,
    this.completedOnce = false,
  });
  final int step;
  final TutorialStatus status;
  final bool completedOnce;
  TutorialProgress start({bool replay = false}) => TutorialProgress(
    step: replay ? 0 : step,
    status: TutorialStatus.inProgress,
    completedOnce: completedOnce,
  );
  TutorialProgress skip() => TutorialProgress(
    step: step,
    status: TutorialStatus.skipped,
    completedOnce: completedOnce,
  );
  TutorialProgress advance(TutorialDefinition definition) {
    if (status != TutorialStatus.inProgress)
      throw StateError('Tutorial is not active');
    final complete = step + 1 >= definition.steps.length;
    return TutorialProgress(
      step: complete ? step : step + 1,
      status: complete ? TutorialStatus.completed : TutorialStatus.inProgress,
      completedOnce: completedOnce || complete,
    );
  }

  Map<String, Object?> toJson() => {
    'step': step,
    'status': status.name,
    'completed': completedOnce,
  };
  factory TutorialProgress.fromJson(
    Object? raw,
    TutorialDefinition definition,
  ) {
    if (raw == null) return const TutorialProgress();
    if (raw is! Map || raw['completed'] is! bool)
      throw ArgumentError('Invalid tutorial progress');
    final step = progressionNumber(raw['step'], definition.steps.length - 1);
    final status = TutorialStatus.values.byName(raw['status'] as String);
    if (status == TutorialStatus.completed &&
        (raw['completed'] != true || step != definition.steps.length - 1)) {
      throw ArgumentError('Invalid tutorial completion');
    }
    return TutorialProgress(
      step: step,
      status: status,
      completedOnce: raw['completed'] as bool,
    );
  }
}

final class TutorialProfile {
  TutorialProfile(
    this.owner, {
    Map<TutorialTopic, TutorialProgress> progress = const {},
  }) : progress = Map.unmodifiable(progress) {
    progressionId(owner);
  }
  final String owner;
  final Map<TutorialTopic, TutorialProgress> progress;
  TutorialProgress forTopic(TutorialTopic topic) =>
      progress[topic] ?? const TutorialProgress();
  TutorialProfile update(TutorialTopic topic, TutorialProgress value) =>
      TutorialProfile(owner, progress: {...progress, topic: value});
  Map<String, Object?> toJson() => {
    'schema': 1,
    'owner': owner,
    'progress': {
      for (final e in progress.entries) e.key.name: e.value.toJson(),
    },
  };
  factory TutorialProfile.fromJson(Object? raw, String owner) {
    if (raw == null) return TutorialProfile(owner);
    if (raw is! Map ||
        raw['schema'] != 1 ||
        raw['owner'] != owner ||
        raw['progress'] is! Map) {
      throw ArgumentError('Invalid tutorial owner/schema');
    }
    return TutorialProfile(
      owner,
      progress: {
        for (final e in (raw['progress'] as Map).entries)
          TutorialTopic.values.byName(
            e.key as String,
          ): TutorialProgress.fromJson(
            e.value,
            TutorialDefinition.forTopic(
              TutorialTopic.values.byName(e.key as String),
            ),
          ),
      },
    );
  }
}
