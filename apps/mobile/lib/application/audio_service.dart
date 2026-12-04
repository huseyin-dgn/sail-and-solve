import 'dart:async';

import 'package:game_core/game_core.dart';

import 'local_app_data.dart';

enum AudioCue {
  button,
  select,
  deselect,
  invalidSelection,
  blocked,
  validTarget,
  invalidTarget,
  lift,
  move,
  shipPlacement,
  storagePlacement,
  storageRetrieval,
  shipRetrieval,
  undo,
  shipComplete,
  shipDepart,
  shipArrive,
  wave,
  train,
  futureStart,
  futureComplete,
  futureCancel,
  consequence,
  linked,
  balance,
  invalidBalance,
  merge,
  split,
  convert,
  win,
  lose,
  stars,
  levelUp,
  achievement,
  reward,
  record,
  daily,
}

enum MusicProfile { opening, menu, journey, gameplay, intense, endless, result }

enum HapticCue { light, medium, heavy, success, warning }

abstract interface class AudioBackend {
  bool get supported;
  bool get hapticsSupported;
  Future<void> effect(String asset, double volume);
  Future<void> music(String? asset, double volume);
  Future<void> musicVolume(double volume);
  Future<void> pause();
  Future<void> stopEffects();
  Future<void> resume();
  Future<void> haptic(HapticCue cue);
  Future<void> dispose();
}

/// One application-owned coordinator. No domain command awaits audio.
/// A fixed backend pool bounds actual players; event identity is O(1).
final class GameAudioService {
  GameAudioService(this.backend);
  final AudioBackend backend;
  AppPreferences preferences = const AppPreferences();
  Object? lastError;
  bool _unlocked = false,
      _background = false,
      _paused = false,
      _disposed = false;
  int _epoch = 0, _inFlight = 0;
  String? _lastEvent, _track;
  Future<void> _musicTail = Future.value();
  MusicProfile profile = MusicProfile.menu;
  final Stopwatch _time = Stopwatch()..start();
  int _lastHaptic = -1000;
  bool get supported => backend.supported;
  bool get hapticsSupported => backend.hapticsSupported;
  bool get waitingForGesture => !_unlocked;
  bool get muted => preferences.masterMute;
  bool get _audible =>
      !_disposed && _unlocked && !_background && !_paused && !muted;
  static String asset(AudioCue cue) =>
      'audio/${switch (cue) {
        AudioCue.button || AudioCue.deselect => 'click',
        AudioCue.select || AudioCue.validTarget || AudioCue.lift => 'select',
        AudioCue.invalidSelection || AudioCue.blocked || AudioCue.invalidTarget || AudioCue.invalidBalance => 'invalid',
        AudioCue.shipPlacement || AudioCue.storagePlacement || AudioCue.storageRetrieval || AudioCue.shipRetrieval => 'metal',
        AudioCue.move => 'move',
        AudioCue.undo => 'undo',
        AudioCue.shipComplete => 'complete',
        AudioCue.shipDepart || AudioCue.shipArrive => 'horn',
        AudioCue.wave || AudioCue.train || AudioCue.futureStart || AudioCue.futureComplete || AudioCue.futureCancel || AudioCue.consequence || AudioCue.linked || AudioCue.balance || AudioCue.merge || AudioCue.split || AudioCue.convert => 'mechanic',
        AudioCue.win => 'win',
        AudioCue.lose => 'lose',
        AudioCue.achievement || AudioCue.levelUp || AudioCue.record || AudioCue.stars => 'achievement',
        AudioCue.reward || AudioCue.daily => 'reward',
      }}.wav';
  Future<void> _safe(Future<void> Function() action) async {
    if (_disposed) return;
    try {
      await action();
    } catch (e) {
      lastError = e;
    }
  }

  void unlock() {
    if (_disposed) return;
    _unlocked = true;
    _syncMusic();
  }

  void configure(AppPreferences value) {
    preferences = value;
    _epoch++;
    _syncMusic();
    if (value.masterMute || !value.effects)
      unawaited(_safe(backend.stopEffects));
  }

  void play(AudioCue cue, {HapticCue? haptic}) {
    if (!_audible) return;
    if (haptic != null &&
        preferences.vibration &&
        backend.hapticsSupported &&
        _time.elapsedMilliseconds - _lastHaptic >= 90) {
      _lastHaptic = _time.elapsedMilliseconds;
      unawaited(_safe(() => backend.haptic(haptic)));
    }
    if (!preferences.effects || _inFlight >= 4) return;
    _inFlight++;
    unawaited(
      _safe(
        () => backend.effect(asset(cue), preferences.effectsVolume.clamp(0, 1)),
      ).whenComplete(() => _inFlight--),
    );
  }

  void music(MusicProfile next) {
    profile = next;
    _epoch++;
    _syncMusic();
  }

  void _syncMusic() {
    if (_disposed || !_unlocked || _background || _paused) return;
    final epoch = _epoch;
    final target = (!_audible || !preferences.music)
        ? null
        : (profile == MusicProfile.gameplay ||
                  profile == MusicProfile.intense ||
                  profile == MusicProfile.endless
              ? 'audio/sailing.wav'
              : 'audio/harbor.wav');
    _musicTail = _musicTail.then(
      (_) => _safe(() async {
        if (epoch != _epoch) return;
        if (target != _track) {
          await backend.music(target, preferences.musicVolume.clamp(0, 1));
          _track = target;
        } else if (target != null) {
          await backend.musicVolume(preferences.musicVolume.clamp(0, 1));
        }
      }),
    );
  }

  void background(bool value) {
    _background = value;
    _epoch++;
    if (value) {
      unawaited(_safe(backend.stopEffects));
      _musicTail = _musicTail.then((_) => _safe(backend.pause));
    } else if (_audible) {
      _musicTail = _musicTail.then((_) => _safe(backend.resume));
    }
    _syncMusic();
  }

  void pause(bool value) {
    _paused = value;
    _epoch++;
    if (value) {
      unawaited(_safe(backend.stopEffects));
      _musicTail = _musicTail.then((_) => _safe(backend.pause));
    } else if (_audible) {
      _musicTail = _musicTail.then((_) => _safe(backend.resume));
    }
    _syncMusic();
  }

  void endSession() {
    _epoch++;
    _lastEvent = null;
    _paused = false;
    unawaited(_safe(backend.stopEffects));
    music(MusicProfile.menu);
  }

  void result(GameState before, GameCommandResult result) {
    if (!result.isApplied) {
      play(AudioCue.invalidTarget, haptic: HapticCue.warning);
      return;
    }
    final key =
        '${before.sessionId.value}/${before.version}/${result.state.version}';
    if (key == _lastEvent) return;
    _lastEvent = key;
    final cues = <AudioCue>{};
    for (final event in result.events) {
      if (event.kind == GameEventKind.shipDeparted)
        cues.add(AudioCue.shipComplete);
      final cue = switch (event.kind) {
        GameEventKind.cargoMoved =>
          result.transfer?.after?.kind == CargoLocationKind.storage
              ? AudioCue.storagePlacement
              : result.transfer?.before?.kind == CargoLocationKind.storage
              ? AudioCue.storageRetrieval
              : result.transfer?.before?.kind == CargoLocationKind.activeShip
              ? AudioCue.shipRetrieval
              : AudioCue.shipPlacement,
        GameEventKind.shipDeparted => AudioCue.shipDepart,
        GameEventKind.shipArrived => AudioCue.shipArrive,
        GameEventKind.wagonActivated => AudioCue.train,
        GameEventKind.endlessRefilled => AudioCue.wave,
        GameEventKind.futureMoveScheduled => AudioCue.futureStart,
        GameEventKind.futureMoveCompleted => AudioCue.futureComplete,
        GameEventKind.futureMoveCancelled => AudioCue.futureCancel,
        GameEventKind.undoCompleted ||
        GameEventKind.checkpointRestored => AudioCue.undo,
        GameEventKind.gameWon => AudioCue.win,
        GameEventKind.gameLost => AudioCue.lose,
        GameEventKind.cargoTransformed => switch (result
            .state
            .configuration
            .transformation
            ?.recipes
            .where((r) => r.id == result.transformation?.record.recipeId)
            .firstOrNull
            ?.kind) {
          TransformationKind.merge => AudioCue.merge,
          TransformationKind.split => AudioCue.split,
          _ => AudioCue.convert,
        },
        GameEventKind.mechanicUsed => switch (event.subjectId?.value) {
          'linkedCargo' => AudioCue.linked,
          'consequence' => AudioCue.consequence,
          'cargoBalance' => AudioCue.balance,
          _ => null,
        },
        _ => null,
      };
      if (cue != null) cues.add(cue);
    }
    if (result.events.any((e) => e.kind == GameEventKind.paused)) pause(true);
    if (result.events.any((e) => e.kind == GameEventKind.resumed)) pause(false);
    if (result.state.isTerminal) music(MusicProfile.result);
    // Terminal and mechanic cues take precedence over repeated cargo chatter.
    final ordered = cues.toList()..sort((a, b) => b.index.compareTo(a.index));
    for (final cue in ordered.take(4)) {
      play(cue, haptic: HapticCue.light);
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _epoch++;
    await _musicTail;
    try {
      await backend.dispose();
    } catch (e) {
      lastError = e;
    }
  }
}
