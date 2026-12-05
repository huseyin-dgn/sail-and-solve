part of 'app_session.dart';

extension OnlineLocalData on AppSession {
  bool hasPendingAccountOperations(String owner) =>
      ['hintPending', 'storePending', 'iapPending', 'adPending'].any((key) {
        final value = onlineLocal[key];
        return value is Map && value[owner] != null;
      });
  int get ownerEpoch => _identityEpoch;
  Map<String, Object?> get onlineLocal {
    final raw = _data.extraFields['online'];
    if (raw == null) return const {'schema': 1};
    if (raw is! Map || raw['schema'] != 1)
      throw StateError('Invalid online metadata');
    return Map<String, Object?>.from(raw);
  }

  Future<void> updateOnlineLocal(
    Map<String, Object?> Function(Map<String, Object?>) change, {
    required String localOwner,
    required int epoch,
  }) => _update((data) {
    if (localOwner != journeyOwnerKey || epoch != _identityEpoch)
      throw StateError('Stale online owner');
    return data.copyWith(
      extraFields: {...data.extraFields, 'online': change(onlineLocal)},
    );
  });
  Future<void> bindAccount(String authId) {
    final owner = journeyOwnerKey, epoch = _identityEpoch, local = profile?.id;
    if (owner == null || local == null) throw StateError('No local owner');
    return updateOnlineLocal(
      (meta) {
        final hints = meta['hintPending'];
        if (hints is Map &&
            hints.entries.any(
              (entry) =>
                  entry.key != authId &&
                  entry.value is Map &&
                  {
                    'guest/$local',
                    'local/$local',
                  }.contains((entry.value as Map)['localOwner']),
            )) {
          throw StateError(
            'Recover the pending server hint before linking another account',
          );
        }
        final bindings = Map<String, Object?>.from(
          meta['bindings'] as Map? ?? {},
        );
        final old = bindings[local];
        if (old != null && old != authId)
          throw StateError('Local profile already bound');
        bindings[local] = authId;
        return {...meta, 'bindings': bindings};
      },
      localOwner: owner,
      epoch: epoch,
    );
  }

  String? get boundAccount =>
      (onlineLocal['bindings'] as Map?)?[profile?.id] as String?;

  /// Explicit backup before guest import/link. Includes existing identities and
  /// receipts verbatim; settings remain device scoped and are not copied.
  Map<String, Object?> personalSnapshot() {
    final owner = journeyOwnerKey;
    if (owner == null) throw StateError('No local owner');
    playerProgression;
    dailyProgress;
    return {
      'schema': 1,
      'localProfile': profile!.toJson(),
      'localOwner': owner,
      'journey': _data.journeyProfiles[owner],
      'player': _data.playerProfiles[owner],
      'daily': _data.dailyProfiles[owner],
      'endless': _data.endlessProfiles[owner],
    };
  }

  Future<void> backupBeforeOnline() {
    final owner = journeyOwnerKey!,
        epoch = _identityEpoch,
        snapshot = personalSnapshot();
    return updateOnlineLocal(
      (meta) => {
        ...meta,
        'recovery': [
          snapshot,
          ...List<Object?>.from(meta['recovery'] as List? ?? []).take(1),
        ],
      },
      localOwner: owner,
      epoch: epoch,
    );
  }

  Future<void> restorePrivateSnapshot(
    CloudEnvelope envelope, {
    required bool confirmed,
    required String authOwner,
    required int epoch,
  }) async {
    if (!confirmed || envelope.owner != authOwner)
      throw StateError('Explicit owner-bound restore required');
    final snapshot = envelope.snapshot;
    final nextProfile = PlayerProfile.fromJson(snapshot['localProfile']);
    final local = snapshot['localOwner'];
    if (nextProfile == null ||
        local is! String ||
        ![
          'guest/${nextProfile.id}',
          'local/${nextProfile.id}',
        ].contains(local) ||
        snapshot['schema'] != 1) {
      throw ArgumentError('Invalid backup profile');
    }
    final p = PlayerProgression.fromJson(
      snapshot['player'] ??
          PlayerProgression.initial(local, progressionPolicy).toJson(),
      local,
      progressionPolicy,
    );
    var daily = DailyProgress.fromJson(snapshot['daily'], local);
    if (daily.policyVersion > dailyPolicy.version)
      throw ArgumentError('Future daily policy');
    final journeys = Map<String, Object?>.from(
      snapshot['journey'] as Map? ?? {},
    );
    for (final raw in journeys.values) {
      JourneyProgress.fromJson(raw);
    }
    if (snapshot['endless'] != null) {
      EndlessJournal.restore(
        snapshot['endless'],
        configuration: EndlessDevelopment.configuration(
          assistance: EndlessDevelopment.assistance(
            paidHintLimit:
                progressionPolicy.services['paid-hint']?.purchaseLimit ?? 0,
          ),
        ),
        owner: local,
        resumedSessionId: EntityId('cloud-validate'),
      );
    }
    final oldOwner = journeyOwnerKey;
    return _update(
      (data) {
        if (epoch != _identityEpoch || oldOwner != journeyOwnerKey)
          throw StateError('Restore owner changed');
        final currentDaily = data.dailyProfiles[local] == null
            ? null
            : DailyProgress.fromJson(data.dailyProfiles[local], local);
        if (currentDaily != null && currentDaily.period > daily.period) {
          daily = daily.copy(period: currentDaily.period, missions: []);
        }
        final meta = onlineLocal;
        final oldBinding = (meta['bindings'] as Map?)?[nextProfile.id];
        if (oldBinding != null && oldBinding != authOwner)
          throw StateError('Backup bound to another account');
        final recovery = personalSnapshot();
        final restored = data.copyWith(
          profile: nextProfile,
          isGuest: local.startsWith('guest/'),
          journeyProfiles: {...data.journeyProfiles, local: journeys},
          playerProfiles: {...data.playerProfiles, local: p.toJson()},
          dailyProfiles: {...data.dailyProfiles, local: daily.toJson()},
          endlessProfiles: {
            ...data.endlessProfiles,
            local: snapshot['endless'],
          },
          extraFields: {
            ...data.extraFields,
            'online': {
              ...meta,
              'bindings': {
                ...(meta['bindings'] as Map? ?? {}),
                nextProfile.id: authOwner,
              },
              'sync': {
                ...(meta['sync'] as Map? ?? {}),
                '$authOwner/${nextProfile.id}': {
                  'revision': envelope.revision,
                  'checksum': envelope.checksum,
                  'lastSynced': envelope.serverTime.toUtc().toIso8601String(),
                },
              },
              'recovery': [
                recovery,
                ...List<Object?>.from(meta['recovery'] as List? ?? []).take(1),
              ],
            },
          },
        );
        return restored;
      },
      onCommitted: () {
        _identityEpoch++;
        _journeyGeneration++;
        _endlessGeneration++;
      },
    );
  }
}
