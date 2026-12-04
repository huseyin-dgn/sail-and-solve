import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/ranked_policy.dart';
import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../development/arena_layout.dart';
import '../development/dense_arena_levels.dart';
import '../infrastructure/game_api_client.dart';
import 'app_session.dart';
import 'harbor_session.dart';

enum RankedPhase { playing, pending, verified, rejected, expired }

final class RankedController extends ChangeNotifier {
  RankedController({
    required this.app,
    required this.transport,
    required this.owner,
    required this.authorized,
    required this.issued,
  }) {
    if (issued['policy'] != RankedPolicy.id ||
        issued['contentVersion'] != 1 ||
        issued['scoreVersion'] != 1 ||
        !validUuid(issued['run'] as String? ?? ''))
      throw ArgumentError('Unsupported ranked policy');
    journal = RankedPolicy.journal(
      issued['run'] as String,
      issued['seed'] as int,
    );
    if (gameStateFingerprint(journal.state) != issued['initialFingerprint'])
      throw ArgumentError('Ranked initial mismatch');
    _local = app.journeyOwnerKey!;
    _epoch = app.ownerEpoch;
    harbor = HarborSession(
      endlessJournal: journal,
      audio: app.audio,
      autoTick: false,
    );
    harbor.addListener(_changed);
    app.addListener(_ownerChanged);
  }
  final AppSession app;
  final RankedTransport transport;
  final String owner;
  final bool Function() authorized;
  final Map<String, Object?> issued;
  late final EndlessJournal journal;
  late final HarborSession harbor;
  late final String _local;
  late final int _epoch;
  bool _disposed = false, _locked = false, _submitting = false;
  RankedPhase phase = RankedPhase.playing;
  Map<String, Object?>? receipt;
  String? error;
  bool get valid =>
      !_disposed &&
      authorized() &&
      _local == app.journeyOwnerKey &&
      _epoch == app.ownerEpoch;
  int get shipped => EndlessStatistics(harbor.state).physicalShipped;
  void _ownerChanged() {
    if (!valid) harbor.invalidateOwner();
  }

  void _changed() {
    if (_disposed) return;
    if (shipped >= RankedPolicy.goal &&
        !_locked &&
        !journal.state.runtime.ended &&
        harbor.state.status == GameSessionStatus.active) {
      _locked = true;
      if (harbor.transition != null)
        harbor.finishAnimation(harbor.transition!.serial);
      harbor.pause();
      _locked = false;
    }
    notifyListeners();
  }

  Future<void> submit() async {
    if (_submitting || !valid) return;
    _submitting = true;
    error = null;
    try {
      if (!journal.state.runtime.ended) {
        if (shipped != RankedPolicy.goal)
          throw StateError('Complete ranked goal first');
        final result = harbor.endEndless();
        if (result?.isApplied != true) throw StateError('End rejected');
      }
      if (journal.compactionCount != 0)
        throw StateError('Complete transcript required');
      final old = (app.onlineLocal['ranked'] as Map?)?[owner] as Map?;
      final payload = old?['run'] == issued['run']
          ? Map<String, Object?>.from(old!['body'] as Map)
          : <String, Object?>{
              'protocol': 1,
              'run': issued['run'],
              'operation': operationUuid(),
              'policy': RankedPolicy.id,
              'initialFingerprint': issued['initialFingerprint'],
              'commands': (journal.snapshot(_local)['commands'] as List)
                  .skip(1)
                  .map((e) => e['command'])
                  .toList(),
            };
      await app.updateOnlineLocal(
        (meta) => {
          ...meta,
          'ranked': {
            ...(meta['ranked'] as Map? ?? {}),
            owner: {
              'run': issued['run'],
              'expiresAt': issued['expiresAt'],
              'body': payload,
            },
          },
        },
        localOwner: _local,
        epoch: _epoch,
      );
      if (!valid) return;
      phase = RankedPhase.pending;
      notifyListeners();
      receipt = await transport.request(
        'POST',
        '/v1/runs/submit',
        body: payload,
      );
      if (!valid) return;
      phase = receipt!['verified'] == true
          ? RankedPhase.verified
          : receipt!['pending'] == true
          ? RankedPhase.pending
          : RankedPhase.rejected;
      if (phase != RankedPhase.pending) await clearRankedPending(app, owner);
    } on OnlineFailure catch (e) {
      error = e.code;
      phase = e.code == 'run_expired'
          ? RankedPhase.expired
          : RankedPhase.pending;
    } catch (_) {
      error = 'ranked_retry';
      phase = RankedPhase.pending;
    } finally {
      _submitting = false;
      if (!_disposed) notifyListeners();
    }
  }

  DenseArenaLevel get level {
    final c = harbor.state.configuration,
        placements = harbor.state.runtime.placements.isEmpty
            ? c.endless!.initialPlacements
            : harbor.state.runtime.placements;
    return DenseArenaLevel(
      ArenaExample.hard,
      c,
      ArenaLayout(
        size: c.arenaProfile!.size,
        configuration: c,
        placements: [
          for (final p in placements)
            ArenaPlacement(
              cargoId: p.cargoId,
              anchor: GridPosition(column: p.column, row: p.row),
              layer: p.layer,
              footprint: GridSize(width: p.width, height: p.length),
              visualHeight: p.height,
              rotation: p.vertical
                  ? CargoRotation.degrees90
                  : CargoRotation.degrees0,
              drawOrder: p.layer * 100000 + p.row * 100 + p.column,
            ),
        ],
      ),
      const [],
    );
  }

  @override
  void dispose() {
    _disposed = true;
    app.removeListener(_ownerChanged);
    harbor.removeListener(_changed);
    harbor.dispose();
    super.dispose();
  }
}

Future<void> clearRankedPending(AppSession app, String owner) {
  final local = app.journeyOwnerKey!, epoch = app.ownerEpoch;
  return app.updateOnlineLocal(
    (meta) {
      final ranked = Map<String, Object?>.from(meta['ranked'] as Map? ?? {})
        ..remove(owner);
      return {...meta, 'ranked': ranked};
    },
    localOwner: local,
    epoch: epoch,
  );
}
