import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_advanced_endless_test.dart' as advanced;
import 'physical_advanced_live_renewal_test.dart' as live;
import 'physical_balance_endless_test.dart' as helpers;

int stageOf(int ordinal) => ordinal < 3 ? ordinal : 3;
int rootsOf(int seed, int ordinal) {
  final stage = stageOf(ordinal);
  if (stage == 0) return 8;
  final depth = stage + 1;
  return 8 +
      stage +
      depth +
      [
        for (var i = 0; i < depth; i++)
          if ((seed ~/ (1 << i)).isEven) i,
      ].length;
}

int archivedRoots(int seed, int waves) =>
    List.generate(waves, (i) => rootsOf(seed, i)).fold(0, (a, b) => a + b);

void check(GameState s, int seed) {
  final r = s.runtime;
  expect(r.archive.goals, archivedRoots(seed, r.archive.waves));
  expect(r.archive.shipped, r.archive.goals);
  expect(r.archive.ships, r.archive.waves * 3);
  expect(r.waveRoots.length, lessThanOrEqualTo(2));
  expect(r.archive.waves + r.waveRoots.length, r.sequence + 1);
  for (var i = 0; i < r.waveRoots.length; i++) {
    final ordinal = r.archive.waves + i;
    expect(r.waveRoots[i], hasLength(rootsOf(seed, ordinal)));
  }
  final g = s.transfer.yard.physicalIndex!.geometry;
  expect(g.placements.length, s.configuration.initialCargoIds.length);
  expect(g.placements.length, lessThanOrEqualTo(38));
  expect(g.profile.layerLimit, 5);
  expect(s.transfer.fleet.loadingPoints, hasLength(3));
  expect(s.transfer.fleet.queue.ships.length, lessThanOrEqualTo(3));
  expect(
    s.transfer.transformation!.lineage.archivedRecords,
    r.archive.waves * 3,
  );
  expect(
    s.futureMoves.nextSequence,
    r.archive.waves + s.futureMoves.operations.length,
  );
}

void main() {
  test('dynamic waves keep a stable catalog/profile, exact namespaces and increasing obligations', () {
    final legacy = PhysicalAllMechanicsDevelopment.endless(
      liveRenewal: true,
      earlyRenewal: true,
      rollingRenewal: true,
      mysteryCargo: true,
    );
    final c = PhysicalAdvancedDynamicEndlessDevelopment.configuration();
    expect(c.id, isNot(legacy.id));
    expect(c.endless!.provider.id, isNot(legacy.endless!.provider.id));
    expect(c.endless!.activeCargoLimit, 38);
    expect(c.endless!.arenaCapacityUnits, 40);
    expect(c.endless!.stages, hasLength(4));
    final p = c.endless!.provider as PhysicalAdvancedEndlessProvider;
    expect(p.proceduralWaves, isTrue);
    for (final seed in [16, 17]) {
      for (var ordinal = 0; ordinal <= 4; ordinal++) {
        final wave = p.waveFor(seed: seed, sequence: ordinal - 1)!;
        final config = wave.configuration;
        final t = config.initialTransfer;
        final g = t.yard.physicalIndex!.geometry;
        expect(config.initialCargoIds, hasLength(rootsOf(seed, ordinal)));
        expect(g.profile.layerLimit, 5);
        expect(g.profile.difficultyKey, c.arenaProfile!.difficultyKey);
        expect(
          g.placements.values
              .map((p) => p.layer)
              .reduce((a, b) => a > b ? a : b),
          ordinal == 0 ? 1 : stageOf(ordinal) + 1,
        );
        final namespace =
            'endless/$seed/${ordinal == 0 ? "initial" : ordinal - 1}/';
        expect(
          config.initialCargoIds.every((id) => id.value.startsWith(namespace)),
          isTrue,
        );
        expect(t.fleet.activeShips, hasLength(3));
        expect(
          wave.physicalCertificate!.verify(physicalEndlessProofState(config)),
          isTrue,
        );
        final duplicate = p.waveFor(seed: seed, sequence: ordinal - 1)!;
        expect(
          duplicate.configuration.initialTransfer.yard.physicalLayoutData,
          t.yard.physicalLayoutData,
        );
        expect(
          duplicate.physicalCertificate!.toJson(),
          wave.physicalCertificate!.toJson(),
        );
      }
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('settled dynamic waves cross all four stages and compact without fixed-count assumptions', () {
    const seed = 17;
    final c = PhysicalAdvancedDynamicEndlessDevelopment.configuration(
      seed: seed,
      rollingRenewal: false,
      manualBalance: false,
    );
    const planner = PhysicalAdvancedRenewalPlanner();
    var j = EndlessJournal(
      initialConfiguration: c,
      sessionId: EntityId('dynamic-settled'),
    );
    for (var ordinal = 0; ordinal < 5; ordinal++) {
      expect(j.state.runtime.stage, stageOf(ordinal));
      final (initial, certificate) = planner.certifyRetained(j.state)!;
      expect(certificate.verify(initial), isTrue);
      for (final step in certificate.steps) {
        advanced.apply(j, live.rebase(step['command'] as Map, j.state));
      }
      expect(j.state.runtime.archive.waves, ordinal + 1);
      expect(j.state.runtime.sequence, ordinal + 1);
      check(j.state, seed);
      j.compact();
      j = helpers.restore(
        j,
        jsonDecode(jsonEncode(j.snapshot('owner'))),
        resumedSessionId: 'dynamic-settled-$ordinal',
      );
      check(j.state, seed);
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  for (final manual in [false, true]) {
    test(
      'dynamic rolling keeps real reservations and reconstructs variable archives manual=$manual',
      () {
        const seed = 17;
        final c = PhysicalAdvancedDynamicEndlessDevelopment.configuration(
          seed: seed,
          manualBalance: manual,
        );
        var j = EndlessJournal(
          initialConfiguration: c,
          sessionId: EntityId('dynamic-rolling-$manual'),
        );
        const planner = PhysicalAdvancedRenewalPlanner();
        var admissions = 0, prefixes = 0;
        var checkedTamper = false, checkedReplay = false;
        for (
          var pass = 0;
          pass < 36 && j.state.runtime.archive.waves < 6;
          pass++
        ) {
          final before = j.state;
          final proposal = planner.certifyRetained(before);
          expect(
            proposal,
            isNotNull,
            reason: 'sequence ${before.runtime.sequence}',
          );
          final (initial, cert) = proposal!;
          expect(cert.verify(initial), isTrue);
          expect(j.state, same(before));
          var boundary = false;
          for (final step in cert.steps) {
            final prior = j.state;
            final result = advanced.apply(
              j,
              live.rebase(step['command'] as Map, prior),
            );
            final s = j.state;
            check(s, seed);
            expect(
              result.events.any(
                (e) => e.kind == GameEventKind.futureMoveFailed,
              ),
              isFalse,
            );
            final changedSequence =
                s.runtime.sequence != prior.runtime.sequence;
            final retired =
                s.runtime.archive.waves - prior.runtime.archive.waves;
            if (changedSequence && s.runtime.waveRoots.length == 2)
              admissions++;
            if (retired == 1 && prior.runtime.waveRoots.length == 2) {
              prefixes++;
              expect(
                s.configuration.initialCargoIds.containsAll(
                  prior.runtime.waveRoots.last,
                ),
                isTrue,
              );
              expect(
                s.configuration.initialCargoIds.intersection(
                  prior.runtime.waveRoots.first,
                ),
                isEmpty,
              );
            }
            if (changedSequence || retired != 0) {
              boundary = true;
              break;
            }
          }
          expect(boundary, isTrue);
          final s = j.state;
          if (!checkedReplay && s.runtime.waveRoots.length == 2) {
            final replay = helpers.restore(
              j,
              jsonDecode(jsonEncode(j.snapshot('owner'))),
              resumedSessionId: 'dynamic-replay-$manual',
            );
            expect(
              replay.state.transfer.yard.physicalLayoutData,
              s.transfer.yard.physicalLayoutData,
            );
            checkedReplay = true;
          }
          j.compact();
          final raw = jsonDecode(jsonEncode(j.snapshot('owner')));
          if (!checkedTamper && s.runtime.archive.waves > 1) {
            final bad = jsonDecode(jsonEncode(raw));
            final archive =
                bad['checkpoint']['state']['endless']['archive'] as Map;
            // A plausible fixed-eight archive cannot replace the generated prefix.
            archive['goals'] = s.runtime.archive.waves * 8;
            archive['shipped'] = archive['goals'];
            expect(
              () => EndlessJournal.restore(
                bad,
                configuration: c,
                owner: 'owner',
                resumedSessionId: EntityId('bad-dynamic-archive'),
              ),
              throwsA(isA<EndlessSnapshotException>()),
            );
            checkedTamper = true;
          }
          j = helpers.restore(
            j,
            raw,
            resumedSessionId: 'dynamic-$manual-$pass',
          );
          expect(
            j.state.transfer.yard.physicalLayoutData,
            s.transfer.yard.physicalLayoutData,
          );
          check(j.state, seed);
        }
        expect(j.state.runtime.archive.waves, greaterThanOrEqualTo(6));
        expect(j.state.runtime.stage, 3);
        expect(admissions, greaterThan(0));
        expect(prefixes, greaterThan(0));
        expect(checkedReplay && checkedTamper, isTrue);
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }
}
