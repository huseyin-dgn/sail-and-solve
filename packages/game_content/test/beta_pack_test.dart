import 'dart:convert';

import 'package:game_content/beta_data.dart';
import 'package:game_content/beta_pack.dart';
import 'package:game_content/content_pack.dart';
import 'package:game_content/recipe.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  final pack = loadBetaPack();
  test('39 structurally unique independently replayed beta candidates', () {
    expect(pack.entries.length, 39);
    expect(
      pack.entries.map((e) => e.level.structuralFingerprint).toSet().length,
      39,
    );
    for (final e in pack.entries) {
      var s = GameState.initial(
        configuration: e.level.configuration,
        sessionId: EntityId('generated-${e.level.seed}'),
      );
      s = const GameEngine()
          .execute(s, StartGame(sessionId: s.sessionId))
          .state;
      // Certificate fingerprints deliberately normalize session identity.
      expect(e.level.certificate.verify(s), isTrue, reason: e.key);
      for (final step in e.level.certificate.steps) {
        final r = const GameEngine().execute(
          s,
          decodeGameCommand({
            ...Map<String, Object?>.from(step['command'] as Map),
            'session': s.sessionId.value,
            'version': s.version,
          }, s),
        );
        expect(r.isApplied, isTrue);
        s = r.state;
      }
      expect(s.status, GameSessionStatus.won, reason: e.key);
    }
  });
  test('storage FIFO tutorial requires depot use before queued blue ship', () {
    final e = pack.entries.firstWhere((e) => e.key == 'storage-fifo');
    expect(e.level.certificate.costs['storage'], greaterThan(0));
    expect(e.level.configuration.initialTransfer.fleet.knownShips.length, 4);
  });
  test('large generated witnesses include 30,48,96,108, with five layers', () {
    for (final n in [30, 48, 96, 108]) {
      final e = pack.entries.firstWhere((e) => e.key == 'large$n');
      expect(e.level.difficulty['cargo'], n);
      expect(e.level.certificate.optimal, isFalse);
    }
    expect(
      pack.entries.last.level.placements
          .map((p) => p.layer)
          .reduce((a, b) => a > b ? a : b),
      4,
    );
  });
  test('tactical levels contain solver proven losing and winning branches', () {
    for (final e in pack.entries.where((e) => e.profile == 'tactical')) {
      final m = e.level.difficulty['criticalDecisions'] as Map;
      expect(m['winning'], greaterThan(0));
      expect(m['provenLosing'], greaterThan(0));
    }
  });
  test('all five mechanics and supported linked future combination', () {
    expect(
      pack.entries.map((e) => e.profile).toSet(),
      containsAll([
        'future',
        'consequence',
        'linked',
        'balance',
        'transformation',
        'linkedFuture',
      ]),
    );
  });
  test('same recipe deterministic without search', () {
    final m = Map<String, Object?>.from(
      (jsonDecode(betaPackJson) as List).first as Map,
    );
    final a = ContentEntry.fromJson(m), b = ContentEntry.fromJson(m);
    expect(a.contentFingerprint, b.contentFingerprint);
    expect(a.level.configuration.id, b.level.configuration.id);
  });
  test('unverified, mismatched fingerprint and future version rejected', () {
    final m = Map<String, Object?>.from(
      (jsonDecode(betaPackJson) as List).first as Map,
    );
    expect(
      () => ContentEntry.fromJson({...m, 'status': 'unknown'}),
      throwsArgumentError,
    );
    final l = Map<String, Object?>.from(m['level'] as Map);
    expect(
      () => ContentEntry.fromJson({
        ...m,
        'level': {...l, 'contentVersion': 99},
      }),
      throwsArgumentError,
    );
    expect(
      () => ContentEntry.fromJson({
        ...m,
        'recipe': {...(m['recipe'] as Map), 'seed': 999},
      }),
      throwsArgumentError,
    );
  });
  test('campaign preserves completion on pack extension/version update', () {
    final c = pack.campaign();
    var p = JourneyProgress(campaignId: c.id, campaignVersion: c.version);
    final attempt = c.begin(p, c.startLevelId, EntityId('beta-session'));
    var s = const GameEngine()
        .execute(
          GameState.initial(
            configuration: attempt.configuration,
            sessionId: attempt.sessionId,
          ),
          StartGame(sessionId: attempt.sessionId),
        )
        .state;
    for (final step in pack.entries.first.level.certificate.steps) {
      s = const GameEngine()
          .execute(
            s,
            decodeGameCommand({
              ...Map<String, Object?>.from(step['command'] as Map),
              'session': s.sessionId.value,
              'version': s.version,
            }, s),
          )
          .state;
    }
    p = p.record(c, attempt.finish(s));
    final updated = ContentPack(
      id: pack.id,
      version: 2,
      economyVersion: 1,
      entries: pack.entries,
    ).campaign();
    expect(updated.completed(p, updated.levels.first), isTrue);
    expect(updated.unlocked(p, updated.levels[1].id), isTrue);
  });
  test('versioned endless profiles keep authored fallback', () {
    expect(EndlessWaveProfile.development.map((e) => e.cargoCount), [4, 6, 9]);
    expect(generationRecipe({'seed': 1, 'cargo': 4}).mode, GameMode.journey);
  });
}
