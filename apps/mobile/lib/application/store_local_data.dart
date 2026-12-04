part of 'app_session.dart';

extension VerifiedHintLocalData on AppSession {
  bool verifiedHintReady(String authOwner) {
    if (boundAccount != authOwner) return false;
    final record = (onlineLocal['sync'] as Map?)?['$authOwner/${profile?.id}'];
    return record is Map &&
        record['revision'] is int &&
        (record['revision'] as int) > 0;
  }

  Map<String, Object?>? pendingVerifiedHint(String authOwner) {
    final raw = (onlineLocal['hintPending'] as Map?)?[authOwner];
    return raw is Map ? Map<String, Object?>.from(raw) : null;
  }

  Future<void> purchaseVerifiedHint({
    required EndlessOwnerLease lease,
    required HarborSession harbor,
    required String authOwner,
    required String entitlement,
    required bool Function() authorized,
    required Future<Map<String, Object?>> Function(Map<String, Object?>)
    consume,
  }) async {
    final journal = harbor.endlessJournal;
    if (!verifiedHintReady(authOwner) ||
        journal == null ||
        !ownsEndless(lease) ||
        !authorized() ||
        !harbor.beginEconomy())
      throw StateError('Service unavailable');
    final before = harbor.state;
    Object? token;
    try {
      token = journal.beginTransaction();
      final pending = onlineLocal['hintPending'];
      if (pending is Map &&
          pending.values.any(
            (value) => value is Map && value['localOwner'] == lease.ownerKey,
          ))
        throw StateError('Recover pending hint first');
      final service = progressionPolicy.services['paid-hint'];
      if (service == null ||
          !service.enabled ||
          before.runtime.paidHints >= service.purchaseLimit)
        throw StateError('Service purchase limit');
      final staged = journal.fork();
      final applied = staged.execute(
        UseAssistance(
          sessionId: before.sessionId,
          expectedVersion: before.version,
          kind: AssistanceKind.hint,
          purchased: true,
          areaId: harbor.interactionAreaId,
        ),
        activeElapsedMilliseconds: harbor.economyElapsed,
      );
      if (!applied.isApplied) throw StateError('Service domain grant rejected');
      final request = <String, Object?>{
        'operation': operationUuid(),
        'entitlement': entitlement,
        'target': journal.runId,
        'revision': before.version,
        'fingerprint': contentChecksum(gameStateFingerprint(before)),
        'mode': 'personal-endless',
      };
      final snapshot = _playerEndlessSnapshot(lease, staged),
          epoch = ownerEpoch;
      if (utf8.encode(jsonEncode(snapshot)).length > 2097152) {
        throw StateError('Service snapshot limit');
      }
      await updateOnlineLocal(
        (m) => {
          ...m,
          'hintPending': {
            ...(m['hintPending'] as Map? ?? {}),
            authOwner: {
              'request': request,
              'snapshot': snapshot,
              'localOwner': lease.ownerKey,
            },
          },
        },
        localOwner: lease.ownerKey,
        epoch: epoch,
      );
      final receipt = await consume(request);
      if (receipt['state'] != 'committed' ||
          receipt['operation'] != request['operation'] ||
          receipt['entitlement'] != entitlement ||
          !authorized())
        throw StateError('Service authorization pending');
      await _update(
        (data) {
          if (!authorized() ||
              !ownsEndless(lease) ||
              !identical(harbor.state, before))
            throw StateError('Stale service owner');
          final m = onlineLocal,
              pending = Map<String, Object?>.from(m['hintPending'] as Map)
                ..remove(authOwner);
          return data.copyWith(
            endlessProfiles: {
              ...data.endlessProfiles,
              lease.ownerKey: snapshot,
            },
            extraFields: {
              ...data.extraFields,
              'online': {...m, 'hintPending': pending},
            },
          );
        },
        onCommitted: () {
          journal.adopt(staged, before, transaction: token);
          harbor.commitEconomy(applied);
        },
      );
    } finally {
      if (token != null) journal.endTransaction(token);
      harbor.endEconomy();
    }
  }

  /// Explicit recovery may restore the exact prepared personal run. It never
  /// clones an online entitlement or mutates wallet/XP. Cloud excludes metadata.
  Future<void> recoverVerifiedHint({
    required String authOwner,
    required bool confirmed,
    required bool Function() authorized,
    required Future<Map<String, Object?>> Function(Map<String, Object?>)
    consume,
  }) async {
    if (!confirmed ||
        !authorized() ||
        (boundAccount != null && boundAccount != authOwner))
      throw StateError('Confirmation required');
    final pending = pendingVerifiedHint(authOwner),
        local = journeyOwnerKey!,
        epoch = ownerEpoch;
    if (pending == null || pending['localOwner'] != local)
      throw StateError('Stale service owner');
    final snapshot = Map<String, Object?>.from(pending['snapshot'] as Map),
        request = Map<String, Object?>.from(pending['request'] as Map);
    EndlessJournal.restore(
      snapshot,
      configuration: EndlessDevelopment.configuration(
        assistance: EndlessDevelopment.assistance(
          paidHintLimit: progressionPolicy.services['paid-hint']!.purchaseLimit,
        ),
      ),
      owner: local,
      resumedSessionId: EntityId('service-recovery'),
    );
    final receipt = await consume(request);
    if (receipt['state'] != 'committed' ||
        receipt['operation'] != request['operation'] ||
        !authorized())
      throw StateError('Service authorization pending');
    await _update(
      (data) {
        if (!authorized() || local != journeyOwnerKey || epoch != ownerEpoch)
          throw StateError('Stale service owner');
        final backup = personalSnapshot(),
            m = onlineLocal,
            map = Map<String, Object?>.from(m['hintPending'] as Map)
              ..remove(authOwner);
        return data.copyWith(
          endlessProfiles: {...data.endlessProfiles, local: snapshot},
          extraFields: {
            ...data.extraFields,
            'online': {
              ...m,
              'hintPending': map,
              'recovery': [
                backup,
                ...List<Object?>.from(m['recovery'] as List? ?? []).take(1),
              ],
            },
          },
        );
      },
      onCommitted: () {
        _endlessGeneration++;
      },
    );
  }
}
