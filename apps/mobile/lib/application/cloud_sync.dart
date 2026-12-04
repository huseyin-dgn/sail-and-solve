import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:flutter/foundation.dart';

import 'app_session.dart';

abstract interface class CloudProvider {
  Future<CloudEnvelope?> fetch();
  Future<Map<String, Object?>> upload({
    required int parent,
    required String operation,
    required String payload,
    required String checksum,
  });
}

final class SyncFailure implements Exception {
  const SyncFailure(this.phase);
  final SyncPhase phase;
}

/// Durable pending op is written before network. Gameplay always saves locally
/// first. Only settlement/lifecycle/manual triggers call sync; no move polling.
final class CloudSync extends ChangeNotifier {
  CloudSync({
    required this.app,
    required this.provider,
    required this.owner,
    required this.authorized,
    this.authEpoch,
  }) {
    app.addListener(_localChanged);
    lastSynced = DateTime.tryParse(_meta['lastSynced'] as String? ?? '');
    if (_meta['pending'] != null) phase = SyncPhase.dirty;
  }
  final AppSession app;
  final CloudProvider provider;
  final String owner;
  final bool Function() authorized;
  final int Function()? authEpoch;
  SyncPhase phase = SyncPhase.idle;
  CloudEnvelope? conflict;
  DateTime? lastSynced;
  bool _busy = false, _disposed = false;
  Timer? _retry;
  Timer? _coalesce;
  String? _observed;
  int _attempt = 0;
  String get _key => '$owner/${app.profile!.id}';
  Map<String, Object?> get _meta => Map<String, Object?>.from(
    (app.onlineLocal['sync'] as Map?)?[_key] as Map? ?? {},
  );
  void _localChanged() {
    if (_disposed || _busy || !authorized() || app.boundAccount != owner)
      return;
    final checksum = contentChecksum(
      CloudEnvelope.encodeSnapshot(owner, app.personalSnapshot()),
    );
    if (checksum == _observed || checksum == _meta['checksum']) return;
    _observed = checksum;
    phase = SyncPhase.dirty;
    notifyListeners();
    _coalesce?.cancel();
    _coalesce = Timer(const Duration(seconds: 2), () => sync());
  }

  Future<void> _save(Map<String, Object?> value, String local, int epoch) =>
      app.updateOnlineLocal(
        (meta) => {
          ...meta,
          'sync': {...(meta['sync'] as Map? ?? {}), _key: value},
        },
        localOwner: local,
        epoch: epoch,
      );
  Future<void> sync({bool chooseLocal = false}) async {
    if (_disposed || _busy) return;
    if (!authorized() || app.boundAccount != owner) {
      phase = SyncPhase.expired;
      notifyListeners();
      return;
    }
    _busy = true;
    _retry?.cancel();
    _coalesce?.cancel();
    phase = SyncPhase.syncing;
    notifyListeners();
    final local = app.journeyOwnerKey!,
        epoch = app.ownerEpoch,
        authGeneration = authEpoch?.call();
    bool valid() =>
        !_disposed &&
        authorized() &&
        app.boundAccount == owner &&
        local == app.journeyOwnerKey &&
        epoch == app.ownerEpoch &&
        authGeneration == authEpoch?.call();
    try {
      var meta = _meta;
      final current = CloudEnvelope.encodeSnapshot(
        owner,
        app.personalSnapshot(),
      );
      if (utf8.encode(current).length > cloudMaximumBytes)
        throw const SyncFailure(SyncPhase.oversized);
      if (meta['pending'] == null) {
        if (meta['checksum'] == contentChecksum(current) && !chooseLocal) {
          phase = SyncPhase.synced;
          return;
        }
        final remote = await provider.fetch();
        if (!valid()) return;
        final parent = meta['revision'] as int? ?? 0;
        if (remote != null && remote.revision != parent && !chooseLocal) {
          conflict = remote;
          phase = SyncPhase.conflict;
          return;
        }
        meta = {
          ...meta,
          'pending': {
            'id': operationUuid(),
            'payload': current,
            'checksum': contentChecksum(current),
            'parent': chooseLocal
                ? (conflict?.revision ?? remote?.revision ?? 0)
                : parent,
          },
        };
        await _save(meta, local, epoch);
        if (!valid()) return;
      }
      final pending = Map<String, Object?>.from(meta['pending'] as Map);
      if (chooseLocal && conflict != null) {
        // Resolving a conflict creates a new operation against that observed
        // server revision. A later concurrent update still fails CAS.
        meta = {
          ...meta,
          'pending': {
            'id': operationUuid(),
            'payload': current,
            'checksum': contentChecksum(current),
            'parent': conflict!.revision,
          },
        };
        await _save(meta, local, epoch);
        pending
          ..clear()
          ..addAll(meta['pending'] as Map<String, Object?>);
      }
      final result = await provider.upload(
        parent: pending['parent'] as int,
        operation: pending['id'] as String,
        payload: pending['payload'] as String,
        checksum: pending['checksum'] as String,
      );
      if (!valid()) return;
      if (result['owner'] != owner ||
          result['checksum'] != pending['checksum'] ||
          result['revision'] is! int) {
        throw const SyncFailure(SyncPhase.corrupt);
      }
      lastSynced = DateTime.parse(result['serverTime'] as String);
      await _save(
        {
          'revision': result['revision'],
          'checksum': pending['checksum'],
          'lastSynced': lastSynced!.toUtc().toIso8601String(),
        },
        local,
        epoch,
      );
      if (!valid()) return;
      _attempt = 0;
      conflict = null;
      phase =
          contentChecksum(
                CloudEnvelope.encodeSnapshot(owner, app.personalSnapshot()),
              ) ==
              pending['checksum']
          ? SyncPhase.synced
          : SyncPhase.dirty;
      if (phase == SyncPhase.dirty)
        _coalesce = Timer(const Duration(seconds: 2), () => sync());
    } on SyncFailure catch (e) {
      if (!valid()) return;
      phase = e.phase;
      if (phase == SyncPhase.conflict) {
        try {
          conflict = await provider.fetch();
        } catch (_) {
          phase = SyncPhase.offline;
        }
      }
      if ([
            SyncPhase.offline,
            SyncPhase.rateLimited,
            SyncPhase.serverUnavailable,
          ].contains(phase) &&
          _attempt < 4) {
        final seconds = (1 << ++_attempt) + Random().nextInt(3);
        _retry = Timer(Duration(seconds: seconds), () => sync());
      }
    } catch (_) {
      if (valid()) phase = SyncPhase.failure;
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> restore({required bool confirmed}) async {
    if (_busy) throw StateError('Sync in progress');
    final previous = phase;
    _busy = true;
    _retry?.cancel();
    _coalesce?.cancel();
    phase = SyncPhase.syncing;
    if (!_disposed) notifyListeners();
    try {
      final beforeOwner = app.journeyOwnerKey,
          beforeEpoch = app.ownerEpoch,
          authGeneration = authEpoch?.call();
      final remote = conflict ?? await provider.fetch();
      if (remote == null ||
          !authorized() ||
          remote.owner != owner ||
          beforeOwner != app.journeyOwnerKey ||
          beforeEpoch != app.ownerEpoch ||
          authGeneration != authEpoch?.call())
        throw StateError('No owner-bound cloud backup');
      await app.restorePrivateSnapshot(
        remote,
        confirmed: confirmed,
        authOwner: owner,
        epoch: beforeEpoch,
      );
      lastSynced = remote.serverTime;
      conflict = null;
      phase =
          contentChecksum(
                CloudEnvelope.encodeSnapshot(owner, app.personalSnapshot()),
              ) ==
              remote.checksum
          ? SyncPhase.synced
          : SyncPhase.dirty;
    } catch (_) {
      phase = previous;
      rethrow;
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    app.removeListener(_localChanged);
    _retry?.cancel();
    _coalesce?.cancel();
    super.dispose();
  }
}
