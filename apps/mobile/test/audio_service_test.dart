import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/audio_service.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/application/local_app_data.dart';
import 'package:mobile/development/journey_campaign.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

class FakeAudio implements AudioBackend {
  final List<String> effects = [], tracks = [], haptics = [];
  double volume = 0;
  int pauses = 0, resumes = 0, stops = 0, disposals = 0;
  bool fail = false;
  Completer<void>? gate;
  @override
  bool get supported => true;
  @override
  bool hapticsSupported = true;
  @override
  Future<void> effect(String asset, double volume) async {
    effects.add(asset);
    if (fail) throw StateError('Missing audio');
    await gate?.future;
  }

  @override
  Future<void> music(String? asset, double v) async {
    tracks.add('$asset');
    volume = v;
  }

  @override
  Future<void> musicVolume(double v) async {
    volume = v;
  }

  @override
  Future<void> pause() async {
    pauses++;
  }

  @override
  Future<void> stopEffects() async {
    stops++;
  }

  @override
  Future<void> resume() async {
    resumes++;
  }

  @override
  Future<void> haptic(HapticCue cue) async {
    haptics.add(cue.name);
  }

  @override
  Future<void> dispose() async {
    disposals++;
  }
}

Future<void> flush() async {
  for (var n = 0; n < 8; n++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test(
    'all original assets have valid nonempty WAV header and manifest license',
    () {
      final dir = Directory('assets/audio');
      final manifest = jsonDecode(
        File('${dir.path}/manifest.json').readAsStringSync(),
      ) as Map;
      var size = 0;
      for (final a in manifest['assets'] as List) {
        final bytes = File('${dir.path}/${a['path']}').readAsBytesSync();
        expect(String.fromCharCodes(bytes.take(4)), 'RIFF');
        expect(String.fromCharCodes(bytes.skip(8).take(4)), 'WAVE');
        expect(bytes.length, greaterThan(100));
        expect(a['license'], 'CC0-1.0');
        size += bytes.length;
      }
      expect(size, manifest['totalBytes']);
      expect(size, lessThan(1000000));
      for (final cue in AudioCue.values) {
        expect(
          File('assets/${GameAudioService.asset(cue)}').existsSync(),
          isTrue,
        );
      }
    },
  );
  test('autoplay gating, effect/music settings, volume clamp, master mute and safe errors', () async {
    final b = FakeAudio(), a = GameAudioService(b);
    addTearDown(a.dispose);
    a.play(AudioCue.select);
    await flush();
    expect(b.effects, isEmpty);
    expect(b.tracks, isEmpty);
    a.unlock();
    a.play(AudioCue.select, haptic: HapticCue.light);
    await flush();
    expect(b.effects.length, 1);
    expect(b.tracks.single, 'audio/harbor.wav');
    a.configure(const AppPreferences(effects: false, musicVolume: .2));
    a.play(AudioCue.move);
    await flush();
    expect(b.effects.length, 1);
    expect(b.volume, .2);
    a.configure(const AppPreferences(masterMute: true));
    a.play(AudioCue.win);
    await flush();
    expect(b.tracks.last, 'null');
    a.configure(const AppPreferences(music: false));
    await flush();
    expect(b.tracks.last, 'null');
    a.configure(const AppPreferences());
    b.fail = true;
    a.play(AudioCue.move);
    await flush();
    expect(a.lastError, isNotNull);
    expect(
      const AppPreferences(music: false)
          .copyWith(musicVolume: 2, effectsVolume: -1)
          .musicVolume,
      1,
    );
    expect(
      AppPreferences.fromJson({'music': false, 'effects': false}).music,
      isFalse,
    );
  });
  test(
    'fixed concurrency budget, haptic throttle, unsupported/no-op and disposal',
    () async {
      final b = FakeAudio()..gate = Completer<void>(), a = GameAudioService(b);
      a.unlock();
      for (var n = 0; n < 100; n++) {
        a.play(AudioCue.move, haptic: HapticCue.light);
      }
      await flush();
      expect(b.effects.length, 4);
      expect(b.haptics.length, 1);
      b.gate!.complete();
      await flush();
      a.configure(const AppPreferences(vibration: false));
      a.play(AudioCue.select, haptic: HapticCue.light);
      await flush();
      expect(b.haptics.length, 1);
      b.hapticsSupported = false;
      a.configure(const AppPreferences());
      a.play(AudioCue.select, haptic: HapticCue.success);
      await flush();
      expect(b.haptics.length, 1);
      await a.dispose();
      a.play(AudioCue.win);
      await a.dispose();
      expect(b.disposals, 1);
    },
  );
  test(
    'music continuity, transitions, pause resume, background and session reset',
    () async {
      final b = FakeAudio(), a = GameAudioService(b);
      addTearDown(a.dispose);
      a.unlock();
      await flush();
      a.music(MusicProfile.journey);
      a.music(MusicProfile.menu);
      await flush();
      expect(b.tracks.length, 1);
      a.music(MusicProfile.gameplay);
      await flush();
      expect(b.tracks.last, 'audio/sailing.wav');
      a.pause(true);
      await flush();
      a.play(AudioCue.move);
      expect(b.effects, isEmpty);
      a.pause(false);
      await flush();
      expect(b.resumes, 1);
      a.background(true);
      await flush();
      expect(b.pauses, 2);
      a.background(false);
      await flush();
      expect(b.resumes, 2);
      a.endSession();
      await flush();
      expect(b.tracks.last, 'audio/harbor.wav');
    },
  );
  test('genuine HarborSession engine events, invalid command, duplicate event identity', () async {
    final b = FakeAudio(), a = GameAudioService(b);
    addTearDown(a.dispose);
    a.unlock();
    final h = HarborSession(
      configuration: JourneyDevelopmentCampaign.level(proof.first)
          .configuration,
      audio: a,
      autoTick: false,
    );
    addTearDown(h.dispose);
    final entry = JourneyDevelopmentCampaign.level(proof.first)
        .walkthrough
        .first;
    final before = h.state, selection = h.select(entry.$1)!;
    final r = h.move(selection, CargoDestination.ship(entry.$2))!;
    await flush();
    expect(r.isApplied, isTrue);
    expect(b.effects, contains('audio/metal.wav'));
    final n = b.effects.length;
    a.result(before, r);
    await flush();
    expect(b.effects.length, n);
    h.finishAnimation(h.transition!.serial);
    h.move(selection, CargoDestination.ship(entry.$2));
    await flush();
    expect(b.effects.last, 'audio/invalid.wav');
  });
  test(
    'all five mechanics emit genuine engine audio and daily settlement facts',
    () async {
      final b = FakeAudio(), a = GameAudioService(b);
      a.unlock();
      addTearDown(a.dispose);
      final app = AppSession(
        store: TestStore(),
        audio: a,
        dailyPolicy: DailyPolicy(
          count: 12,
          catalog: [
            for (final m in [
              PlayerMetric.future,
              PlayerMetric.consequence,
              PlayerMetric.linked,
              PlayerMetric.balance,
              PlayerMetric.transformation,
            ])
              DailyTemplate(m.name, m, 1),
          ],
        ),
      );
      addTearDown(app.dispose);
      await app.load();
      await app.startGuest();
      await app.refreshDaily();
      final c = JourneyDevelopmentCampaign.catalog;
      for (final level in c.levels) {
        final j = JourneyController(
          app: app,
          campaign: c,
          levelId: level.id,
          autoTick: false,
        );
        proof.solve(j.harbor, JourneyDevelopmentCampaign.level(level.id));
        await j.pendingSave;
        expect(j.saveStatus, JourneySaveStatus.saved);
        j.dispose();
        await flush();
      }
      expect(b.effects, contains('audio/mechanic.wav'));
      expect(app.dailyProgress.missions.every((m) => m.complete), isTrue);
      for (final m in [
        PlayerMetric.future,
        PlayerMetric.consequence,
        PlayerMetric.linked,
        PlayerMetric.balance,
        PlayerMetric.transformation,
      ]) {
        expect(
          app.playerProgression.statistics[m],
          greaterThan(0),
          reason: m.name,
        );
      }
    },
  );
}
