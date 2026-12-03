import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../development/arena_layout.dart';
import '../development/dense_arena_levels.dart';
import 'app_session.dart';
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
    lease = app.beginEndless();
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
  bool _disposed = false;
  int? _savedPauseVersion;
  Future<void>? pendingSave;
  bool get validOwner => app.ownsEndless(lease);
  void _ownerChanged() {
    if (_disposed || validOwner) return;
    harbor.invalidateOwner();
    notifyListeners();
  }

  void _changed() {
    if (_disposed) return;
    if (validOwner &&
        harbor.state.status == GameSessionStatus.paused &&
        _savedPauseVersion != harbor.state.version) {
      _savedPauseVersion = harbor.state.version;
      pendingSave = save();
    }
    notifyListeners();
  }

  Future<void> save() async {
    if (_disposed || !validOwner) return;
    saveStatus = EndlessSaveStatus.saving;
    saveError = null;
    notifyListeners();
    try {
      await app.saveEndless(lease, journal);
      if (!_disposed && validOwner) saveStatus = EndlessSaveStatus.saved;
    } catch (error) {
      if (!_disposed) {
        saveStatus = EndlessSaveStatus.failed;
        saveError = error;
      }
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> pauseAndSave() async {
    if (harbor.transition case final HarborTransition t)
      harbor.finishAnimation(t.serial);
    if (harbor.state.status == GameSessionStatus.active) harbor.pause();
    await (pendingSave ?? save());
  }

  GameConfiguration? _layoutConfiguration;
  DenseArenaLevel? _level;
  DenseArenaLevel get level {
    final c = harbor.state.configuration;
    if (identical(_layoutConfiguration, c)) return _level!;
    final placements = harbor.state.runtime.placements.isEmpty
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
