import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../application/audio_service.dart';

/// Four reusable effect players and one music player. No per-event allocation.
final class AudioplayersBackend implements AudioBackend {
  final AudioPlayer _music = AudioPlayer();
  final List<AudioPlayer> _effects = List.generate(4, (_) => AudioPlayer());
  int _slot = 0;
  int _effectEpoch = 0;
  bool _disposed = false;
  String? _track;
  Future<void>? _cache;
  @override
  bool get supported =>
      kIsWeb ||
      [
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.windows,
        TargetPlatform.macOS,
        TargetPlatform.linux,
      ].contains(defaultTargetPlatform);
  @override
  bool get hapticsSupported =>
      !kIsWeb &&
      [
        TargetPlatform.android,
        TargetPlatform.iOS,
      ].contains(defaultTargetPlatform);
  Future<void> _preload() => _cache ??= AudioCache.instance
      .loadAll([
        for (final name in [
          'click',
          'select',
          'metal',
          'move',
          'invalid',
          'complete',
          'horn',
          'mechanic',
          'undo',
          'achievement',
          'reward',
          'win',
          'lose',
        ])
          'audio/$name.wav',
      ])
      .then<void>((_) {});
  @override
  Future<void> effect(String asset, double volume) async {
    if (_disposed) return;
    final epoch = _effectEpoch;
    final player = _effects[_slot++ % _effects.length];
    await _preload();
    if (_disposed || epoch != _effectEpoch) return;
    await player.stop();
    if (_disposed || epoch != _effectEpoch) return;
    await player.play(AssetSource(asset), volume: volume);
  }

  @override
  Future<void> music(String? asset, double volume) async {
    if (_disposed || asset == _track) return;
    if (_track != null) {
      for (var step = 3; step >= 0; step--) {
        if (_disposed) return;
        await _music.setVolume(volume * step / 4);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }
    await _music.stop();
    _track = asset;
    if (asset == null || _disposed) return;
    await _music.setReleaseMode(ReleaseMode.loop);
    await _music.play(AssetSource(asset), volume: 0);
    for (var step = 1; step <= 4; step++) {
      if (_disposed) return;
      await _music.setVolume(volume * step / 4);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  @override
  Future<void> musicVolume(double volume) => _music.setVolume(volume);
  @override
  Future<void> stopEffects() async {
    _effectEpoch++;
    for (final p in _effects) {
      await p.stop();
    }
  }

  @override
  Future<void> pause() async {
    await _music.pause();
    await stopEffects();
  }

  @override
  Future<void> resume() async {
    if (_track != null) await _music.resume();
  }

  @override
  Future<void> haptic(HapticCue cue) async {
    if (!hapticsSupported || _disposed) return;
    switch (cue) {
      case HapticCue.light:
        await HapticFeedback.selectionClick();
      case HapticCue.medium:
        await HapticFeedback.mediumImpact();
      case HapticCue.heavy || HapticCue.success:
        await HapticFeedback.heavyImpact();
      case HapticCue.warning:
        await HapticFeedback.lightImpact();
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _music.dispose();
    for (final p in _effects) {
      await p.dispose();
    }
    AudioCache.instance.clearAll();
  }
}
