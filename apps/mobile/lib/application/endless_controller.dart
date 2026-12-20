import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../development/arena_layout.dart';
import '../development/dense_arena_levels.dart';
import 'app_session.dart';
import 'audio_service.dart';
import 'harbor_session.dart';

enum EndlessSaveStatus { idle, saving, saved, failed }

/// One profile lease, journal and HarborSession. Rendering has no content RNG.
final class EndlessController extends ChangeNotifier {
  EndlessController({
    required this.app,
    required this.configuration,
    required EntityId sessionId,
    bool resume = false,
    GameClock? clock,
    bool autoTick = true,
  }) {
    lease = app.beginEndless(resume: resume);
    app.audio?.pause(false);
    app.audio?.music(MusicProfile.endless);
    journal = resume
        ? EndlessJournal.restore(
            app.endlessSnapshot,
            configuration: configuration,
            owner: lease.ownerKey,
            resumedSessionId: sessionId,
          )
        : EndlessJournal(
            initialConfiguration: configuration,
            sessionId: sessionId,
          );
    harbor = HarborSession(
      audio: app.audio,
      endlessJournal: journal,
      clock: clock,
      autoTick: autoTick,
    );
    harbor.addListener(_changed);
    app.addListener(_ownerChanged);
  }
  final AppSession app;
  final GameConfiguration configuration;
  late final EndlessOwnerLease lease;
  late final EndlessJournal journal;
  late final HarborSession harbor;
  EndlessSaveStatus saveStatus = EndlessSaveStatus.idle;
  Object? saveError;
  PlayerSettlement? settlement;
  bool purchasing = false;
  Future<void>? _purchaseOperation;
  Future<void> purchase(String serviceId) {
    if (purchasing) return Future.error(StateError('Purchase in progress'));
    purchasing = true;
    final operation = app.purchaseEndlessService(lease, harbor, serviceId);
    _purchaseOperation = operation;
    return operation.whenComplete(() {
      purchasing = false;
      _purchaseOperation = null;
      if (!_disposed) notifyListeners();
    });
  }

  Future<void> _awaitPurchase() async {
    try {
      await _purchaseOperation;
    } catch (_) {
      /* Previous snapshot remains valid. */
    }
  }

  Future<void> purchaseVerified({
    required String authOwner,
    required String entitlement,
    required bool Function() authorized,
    required Future<Map<String, Object?>> Function(Map<String, Object?>)
    consume,
  }) {
    if (purchasing) return Future.error(StateError('Purchase in progress'));
    purchasing = true;
    final operation = app.purchaseVerifiedHint(
      lease: lease,
      harbor: harbor,
      authOwner: authOwner,
      entitlement: entitlement,
      authorized: authorized,
      consume: consume,
    );
    _purchaseOperation = operation;
    return operation.whenComplete(() {
      purchasing = false;
      _purchaseOperation = null;
      if (!_disposed) notifyListeners();
    });
  }

  bool _disposed = false;
  int? _savedPauseVersion;
  int? _persistedVersion;
  Future<void>? pendingSave;
  bool get validOwner => app.ownsEndless(lease);

  /// A previous pause save is not evidence that the terminal state is saved.
  bool get currentVersionSaved =>
      !_disposed &&
      validOwner &&
      saveStatus == EndlessSaveStatus.saved &&
      _persistedVersion == harbor.state.version;

  void _ownerChanged() {
    if (_disposed || validOwner) return;
    harbor.invalidateOwner();
    notifyListeners();
  }

  void _changed() {
    if (_disposed) return;
    if (validOwner &&
        (harbor.state.status == GameSessionStatus.paused ||
            harbor.state.isTerminal ||
            harbor.state.runtime.ended) &&
        _savedPauseVersion != harbor.state.version) {
      _savedPauseVersion = harbor.state.version;
      pendingSave = save();
    }
    notifyListeners();
  }

  Future<void> save() async {
    await _awaitPurchase();
    if (_disposed || !validOwner) return;
    saveStatus = EndlessSaveStatus.saving;
    saveError = null;
    notifyListeners();
    try {
      final version = harbor.state.version;
      final result = await app.saveEndless(lease, journal);
      if (result != null) settlement = result;
      if (!_disposed && validOwner) {
        _persistedVersion = version;
        saveStatus = EndlessSaveStatus.saved;
      }
    } catch (error) {
      if (!_disposed) {
        saveStatus = EndlessSaveStatus.failed;
        saveError = error;
      }
    }
    if (!_disposed) notifyListeners();
  }

  Future<void>? _pauseOperation;
  Future<void> pauseAndSave() {
    final pending = _pauseOperation;
    if (pending != null) return pending;
    final operation = _pauseAndSave();
    _pauseOperation = operation;
    return operation.whenComplete(() => _pauseOperation = null);
  }

  Future<void> _pauseAndSave() async {
    await _awaitPurchase();
    if (_disposed || !validOwner) return;
    final previousSave = pendingSave;
    if (harbor.transition case final HarborTransition t)
      harbor.finishAnimation(t.serial);
    if (harbor.state.status == GameSessionStatus.active) harbor.pause();
    final pending = pendingSave;
    if (pending != null &&
        (!identical(pending, previousSave) ||
            saveStatus == EndlessSaveStatus.saving)) {
      await pending;
    } else if (!currentVersionSaved) {
      // A completed failed pause write is not an in-flight save to await.
      // Retrying exit must persist the current snapshot before navigation.
      await save();
    }
  }

  GameConfiguration? _layoutConfiguration;
  DenseArenaLevel? _level;
  DenseArenaLevel get level {
    final c = harbor.state.configuration;
    if (identical(_layoutConfiguration, c)) return _level!;
    if (c.initialTransfer.yard.physicalIndex != null) {
      final level = DenseArenaLevel(
        ArenaExample.hard,
        c,
        ArenaLayout.fromPhysical(c),
        const [],
      );
      _layoutConfiguration = c;
      return _level = level;
    }
    final placements =
        harbor.state.runtime.placements.isEmpty &&
            harbor.state.runtime.archive.isEmpty
        ? c.endless!.initialPlacements
        : harbor.state.runtime.placements;
    _layoutConfiguration = c;
    return _level = DenseArenaLevel(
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
