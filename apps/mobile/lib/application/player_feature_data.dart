part of 'app_session.dart';

/// Presentation receipt only: acknowledging it cannot award XP or money.
final class PlayerLevelNotice {
  const PlayerLevelNotice(
    this.id,
    this.beforeXp,
    this.afterXp,
    this.beforeLevel,
    this.afterLevel,
    this.currency,
  );
  final String id;
  final int beforeXp, afterXp, beforeLevel, afterLevel, currency;
  int get xpDelta => afterXp - beforeXp;
  Map<String, Object?> toJson() => {
    'id': id,
    'beforeXp': beforeXp,
    'afterXp': afterXp,
    'beforeLevel': beforeLevel,
    'afterLevel': afterLevel,
    'currency': currency,
  };
  factory PlayerLevelNotice.fromJson(Object? raw) {
    if (raw is! Map) throw ArgumentError('Invalid level notice');
    final before = progressionNumber(raw['beforeXp']),
        after = progressionNumber(raw['afterXp']);
    final beforeLevel = progressionNumber(raw['beforeLevel'], 4096),
        afterLevel = progressionNumber(raw['afterLevel'], 4096);
    if (after < before || beforeLevel < 1 || afterLevel <= beforeLevel)
      throw ArgumentError('Invalid level transition');
    return PlayerLevelNotice(
      progressionId(raw['id']),
      before,
      after,
      beforeLevel,
      afterLevel,
      progressionNumber(raw['currency']),
    );
  }
}

extension PlayerFeatureData on AppSession {
  Map<String, Object?> _featureProfiles(LocalAppData data) {
    final raw = data.extraFields['playerFeatures'];
    if (raw == null) return {};
    if (raw is! Map) throw StateError('Unreadable player features');
    return Map<String, Object?>.from(raw);
  }

  Map<String, Object?> _features(LocalAppData data, String owner) {
    final raw = _featureProfiles(data)[owner];
    if (raw == null) return {'schema': 1};
    if (raw is! Map || raw['schema'] != 1)
      throw StateError('Unreadable player features');
    return Map<String, Object?>.from(raw);
  }

  LocalAppData _withFeatures(
    LocalAppData data,
    String owner,
    Map<String, Object?> features,
  ) => data.copyWith(
    extraFields: {
      ...data.extraFields,
      'playerFeatures': {..._featureProfiles(data), owner: features},
    },
  );
  TutorialProfile get tutorials {
    final owner = journeyOwnerKey;
    if (owner == null) throw StateError('No tutorial owner');
    return TutorialProfile.fromJson(
      _features(_data, owner)['tutorials'],
      owner,
    );
  }

  Future<void> _changeTutorial(
    TutorialTopic topic,
    TutorialProgress Function(TutorialProgress) change,
  ) {
    final owner = journeyOwnerKey, epoch = _identityEpoch;
    return _update((data) {
      if (owner == null || owner != journeyOwnerKey || epoch != _identityEpoch)
        throw StateError('Tutorial owner changed');
      final features = _features(data, owner);
      final profile = TutorialProfile.fromJson(features['tutorials'], owner);
      final next = profile.update(topic, change(profile.forTopic(topic)));
      return _withFeatures(data, owner, {
        ...features,
        'tutorials': {
          if (features['tutorials'] is Map)
            ...Map<String, Object?>.from(features['tutorials'] as Map),
          ...next.toJson(),
        },
      });
    });
  }

  Future<void> startTutorial(TutorialTopic topic, {bool replay = false}) =>
      _changeTutorial(topic, (p) => p.start(replay: replay));
  Future<void> advanceTutorial(TutorialTopic topic) => _changeTutorial(
    topic,
    (p) => p.advance(TutorialDefinition.forTopic(topic)),
  );
  Future<void> skipTutorial(TutorialTopic topic) =>
      _changeTutorial(topic, (p) => p.skip());

  /// Interactive steps extend the existing owner-scoped tutorial document.
  /// Legacy readers ignore this member; legacy writes preserve it above.
  Map<String, TutorialProgress> get contextualTutorials {
    final owner = journeyOwnerKey;
    if (owner == null) throw StateError('No tutorial owner');
    final raw = _features(_data, owner)['tutorials'];
    if (raw == null) return const {};
    TutorialProfile.fromJson(raw, owner); // Validate the existing document.
    final extension = (raw as Map)['contextual'];
    if (extension == null) return const {};
    if (extension is! Map ||
        extension['schema'] != 1 ||
        extension['progress'] is! Map) {
      throw StateError('Unreadable contextual tutorials');
    }
    return {
      for (final e in (extension['progress'] as Map).entries)
        if (RegExp(r'^T(0[1-9]|10)$').hasMatch(e.key.toString()))
          e.key.toString(): TutorialProgress.fromJson(
            e.value,
            const TutorialDefinition(TutorialTopic.introduction, ['observe']),
          ),
    };
  }

  Future<void> recordContextualTutorial(String id, TutorialStatus status) {
    if (!RegExp(r'^T(0[1-9]|10)$').hasMatch(id)) throw ArgumentError.value(id);
    final owner = journeyOwnerKey, epoch = ownerEpoch;
    return _update((data) {
      if (owner == null || journeyOwnerKey != owner || ownerEpoch != epoch) {
        throw StateError('Tutorial owner changed');
      }
      final features = _features(data, owner);
      final legacy = TutorialProfile.fromJson(features['tutorials'], owner);
      final document = features['tutorials'] is Map
          ? Map<String, Object?>.from(features['tutorials'] as Map)
          : legacy.toJson();
      final current = contextualTutorials[id] ?? const TutorialProgress();
      final extension = document['contextual'] as Map?;
      final entries = extension?['progress'] as Map? ?? const {};
      final next = TutorialProgress(
        status: status,
        completedOnce:
            current.completedOnce || status == TutorialStatus.completed,
      );
      return _withFeatures(data, owner, {
        ...features,
        'tutorials': {
          ...document,
          'contextual': {
            'schema': 1,
            'progress': {...entries, id: next.toJson()},
          },
        },
      });
    });
  }

  List<TutorialTopic> get pendingTutorials => List.unmodifiable([
    if (!tutorials.forTopic(TutorialTopic.introduction).completedOnce &&
        tutorials.forTopic(TutorialTopic.introduction).status !=
            TutorialStatus.skipped)
      TutorialTopic.introduction,
    for (final entry in const {
      TutorialTopic.futureMove: PlayerMetric.future,
      TutorialTopic.consequence: PlayerMetric.consequence,
      TutorialTopic.linkedCargo: PlayerMetric.linked,
      TutorialTopic.cargoBalance: PlayerMetric.balance,
      TutorialTopic.cargoTransformation: PlayerMetric.transformation,
    }.entries)
      if ((playerProgression.statistics[entry.value] ?? 0) > 0 &&
          !tutorials.forTopic(entry.key).completedOnce &&
          tutorials.forTopic(entry.key).status != TutorialStatus.skipped)
        entry.key,
  ]);
  DailyLoginView get dailyLogin => DailyLoginView(
    dailyProgress,
    playerProgression,
    dailyPolicy,
    dailyClock.now(),
  );
  PlayerLevelNotice? get pendingLevelNotice {
    final owner = journeyOwnerKey;
    if (owner == null) return null;
    final raw = _features(_data, owner)['levelNotice'];
    return raw == null ? null : PlayerLevelNotice.fromJson(raw);
  }

  Future<void> acknowledgeLevelNotice(String id) {
    final owner = journeyOwnerKey, epoch = _identityEpoch;
    return _update((data) {
      if (owner == null || owner != journeyOwnerKey || epoch != _identityEpoch)
        throw StateError('Notice owner changed');
      final features = _features(data, owner), raw = features['levelNotice'];
      if (raw == null || PlayerLevelNotice.fromJson(raw).id != id) return data;
      return _withFeatures(data, owner, {...features, 'levelNotice': null});
    });
  }

  LocalAppData _trackLevelNotice(LocalAppData data, PlayerProgression next) {
    final raw = data.playerProfiles[next.profileId];
    if (raw is Map && raw['policySignature'] != next.policySignature)
      return data;
    final previous = raw == null
        ? PlayerProgression.initial(next.profileId, progressionPolicy)
        : (raw is Map ? _playerModels[raw] : null) ??
              PlayerProgression.fromJson(
                raw,
                next.profileId,
                progressionPolicy,
              );
    // Policy migration and replay never create a new presentation event.
    if (next.xp <= previous.xp && next.wallet.earned <= previous.wallet.earned)
      return data;
    final features = _features(data, next.profileId);
    final pending = features['levelNotice'] == null
        ? null
        : PlayerLevelNotice.fromJson(features['levelNotice']);
    if (pending == null && next.highestLevel <= previous.highestLevel)
      return data;
    final notice = PlayerLevelNotice(
      'level/${next.sequence}/${next.highestLevel}',
      pending?.beforeXp ?? previous.xp,
      next.xp,
      pending?.beforeLevel ?? progressionPolicy.curve.view(previous.xp).level,
      progressionPolicy.curve.view(next.xp).level,
      progressionAdd(
        pending?.currency ?? 0,
        next.wallet.earned - previous.wallet.earned,
      ),
    );
    return _withFeatures(data, next.profileId, {
      ...features,
      'levelNotice': notice.toJson(),
    });
  }
}
