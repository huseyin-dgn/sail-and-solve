import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_advanced_endless_test.dart' as advanced;
import 'physical_advanced_live_renewal_test.dart' as live;
import 'physical_balance_endless_test.dart' as helpers;

int expectedCount(int seed, int ordinal) {
  final stage = ordinal < 3 ? ordinal : 3;
  if (stage == 0) return 8;
  final mask = (seed + ordinal) % 16;
  var count = 8 + stage + stage + 1;
  for (var bit = 0; bit <= stage; bit++) {
    if ((mask & (1 << bit)) == 0) count++;
  }
  return count;
}

int expectedArchive(int seed, int waves) => List.generate(
  waves,
  (ordinal) => expectedCount(seed, ordinal),
).fold<int>(0, (a, b) => a + b);

void verifyState(GameState state, int seed) {
  final r = state.runtime;
  expect(r.archive.goals, expectedArchive(seed, r.archive.waves));
  expect(r.archive.shipped, r.archive.goals);
  expect(r.archive.ships, r.archive.waves * 3);
  expect(r.archive.waves + r.waveRoots.length, r.sequence + 1);
  expect(r.waveRoots.length, lessThanOrEqualTo(2));
  for (var i = 0; i < r.waveRoots.length; i++) {
    expect(r.waveRoots[i].length, expectedCount(seed, r.archive.waves + i));
  }
  expect(
    state.transfer.yard.physicalIndex!.geometry.placements.length,
    state.configuration.initialCargoIds.length,
  );
  expect(state.configuration.initialCargoIds.length, lessThanOrEqualTo(38));
  expect(state.transfer.fleet.loadingPoints, hasLength(3));
  expect(state.transfer.fleet.queue.ships.length, lessThanOrEqualTo(3));
  expect(
    state.transfer.transformation!.lineage.archivedRecords,
    r.archive.waves * 3,
  );
  expect(
    state.futureMoves.nextSequence,
    r.archive.waves + state.futureMoves.operations.length,
  );
}

void main() {
  test('finite delay policy changes only selected groups and preserves old identities', () {
    const generator = PhysicalAdvancedProceduralGenerator();
    final old = generator.generate(
      PhysicalAdvancedGenerationRecipe(seed: 17, stage: 1, manualBalance: true),
    )!;
    final ids = <EntityId>{old.configuration.id};
    for (final delay in [1, 3, 4]) {
      final recipe = PhysicalAdvancedGenerationRecipe(
        seed: 17,
        stage: 1,
        manualBalance: true,
        linkedDelayTurns: delay,
      );
      final wave = generator.generate(recipe)!;
      final c = wave.configuration;
      expect(ids.add(c.id), isTrue);
      expect(c.initialCargoIds, old.configuration.initialCargoIds);
      final group = c.linkedCargo!.groups.single;
      expect(c.linkedCargo!.delayFor(group, c.futureMove), delay);
      expect(c.futureMove!.delays.values, everyElement(delay));
      expect(
        wave.physicalCertificate!.verify(physicalEndlessProofState(c)),
        isTrue,
      );
    }
    expect(
      () => PhysicalAdvancedGenerationRecipe(
        seed: 17,
        stage: 0,
        linkedDelayTurns: 0,
      ),
      throwsArgumentError,
    );
    expect(
      () => PhysicalAdvancedGenerationRecipe(
        seed: 17,
        stage: 0,
        family: PhysicalAdvancedGenerationFamily.areasOnly,
        linkedDelayTurns: 4,
      ),
      throwsArgumentError,
    );
  });

  test('varied wave masks span a complete cycle with versioned identities and reproducible proofs', () {
    const seed = 17;
    final old = PhysicalAdvancedDynamicEndlessDevelopment.configuration(
      seed: seed,
    );
    final c = PhysicalAdvancedDynamicEndlessDevelopment.configuration(
      seed: seed,
      variedWaves: true,
    );
    expect(c.id, isNot(old.id));
    expect(c.endless!.id, isNot(old.endless!.id));
    final p = c.endless!.provider as PhysicalAdvancedEndlessProvider;
    expect(p.variedWaves, isTrue);
    final counts = <int>{};
    final sizes = <int>[];
    for (var ordinal = 3; ordinal < 19; ordinal++) {
      final wave = p.waveFor(seed: seed, sequence: ordinal - 1)!;
      final n = wave.configuration.initialCargoIds.length;
      counts.add(n);
      sizes.add(n);
      expect(n, expectedCount(seed, ordinal));
      expect(
        wave.physicalCertificate!.verify(
          physicalEndlessProofState(wave.configuration),
        ),
        isTrue,
      );
      expect(
        wave.configuration.initialCargoIds.every(
          (id) => id.value.startsWith('endless/$seed/${ordinal - 1}/'),
        ),
        isTrue,
      );
    }
    expect(counts, {15, 16, 17, 18, 19});
    expect(sizes.fold<int>(0, (a, b) => a + b), 272);
    final repeat = p.waveFor(seed: seed, sequence: 18)!;
    expect(repeat.configuration.initialCargoIds.length, sizes.first);
    final legacy = EndlessJournal(
      initialConfiguration: old,
      sessionId: EntityId('legacy-varied-test'),
    );
    expect(
      () => EndlessJournal.restore(
        legacy.snapshot('owner'),
        configuration: c,
        owner: 'owner',
        resumedSessionId: EntityId('wrong-varied'),
      ),
      throwsA(isA<EndlessSnapshotException>()),
    );
  }, timeout: const Timeout(Duration(minutes: 5)));

  // Exercise a full dense packing cycle AND its arithmetic prefix on the real
  // settled engine. Existing rolling tests cover early/paired admission;
  // the separate rolling test below verifies it with varying wave sizes.
  test('varied settled endurance crosses full cycle with bounded snapshots', () {
    const seed = 17;
    final c = PhysicalAdvancedDynamicEndlessDevelopment.configuration(
      seed: seed,
      variedWaves: true,
      rollingRenewal: false,
      manualBalance: false,
    );
    var journal = EndlessJournal(
      initialConfiguration: c,
      sessionId: EntityId('varied-settled'),
    );
    const planner = PhysicalAdvancedRenewalPlanner();
    final watch = Stopwatch()..start();
    var maxBytes = 0, commands = 0;
    for (var ordinal = 0; ordinal < 20; ordinal++) {
      final (initial, cert) = planner.certifyRetained(journal.state)!;
      expect(cert.verify(initial), isTrue);
      for (final step in cert.steps) {
        advanced.apply(
          journal,
          live.rebase(step['command'] as Map, journal.state),
        );
        commands++;
      }
      expect(journal.state.runtime.archive.waves, ordinal + 1);
      verifyState(journal.state, seed);
      if (ordinal % 4 == 3 || ordinal == 19) {
        journal.compact();
        final raw = jsonEncode(journal.snapshot('owner'));
        final bytes = utf8.encode(raw).length;
        if (bytes > maxBytes) maxBytes = bytes;
        expect(bytes, lessThan(1024 * 1024));
        if (ordinal == 19) {
          final bad = jsonDecode(raw);
          final archive =
              bad['checkpoint']['state']['endless']['archive'] as Map;
          archive['goals'] = (archive['goals'] as int) + 1;
          archive['shipped'] = archive['goals'];
          expect(
            () => EndlessJournal.restore(
              bad,
              configuration: c,
              owner: 'owner',
              resumedSessionId: EntityId('varied-corrupt'),
            ),
            throwsA(isA<EndlessSnapshotException>()),
          );
        }
        journal = helpers.restore(
          journal,
          jsonDecode(raw),
          resumedSessionId: 'varied-settled-$ordinal',
        );
        verifyState(journal.state, seed);
      }
    }
    watch.stop();
    // Measurement only: do not assert wall-clock thresholds on CI hardware.
    // ignore: avoid_print
    print(
      'varied settled: waves=20 commands=$commands elapsedMs=${watch.elapsedMilliseconds} maxSnapshotBytes=$maxBytes',
    );
  }, timeout: const Timeout(Duration(minutes: 8)));

  test('manual varied rolling archives prefixes and restores actual geometry', () {
    const seed = 17;
    final c = PhysicalAdvancedDynamicEndlessDevelopment.configuration(
      seed: seed,
      variedWaves: true,
    );
    var j = EndlessJournal(
      initialConfiguration: c,
      sessionId: EntityId('varied-rolling'),
    );
    const planner = PhysicalAdvancedRenewalPlanner();
    var prefixes = 0, maxBytes = 0, commands = 0;
    final watch = Stopwatch()..start();
    for (var pass = 0; pass < 60 && j.state.runtime.archive.waves < 8; pass++) {
      final before = j.state;
      final (initial, cert) = planner.certifyRetained(before)!;
      expect(cert.verify(initial), isTrue);
      var boundary = false;
      for (final step in cert.steps) {
        final prior = j.state;
        final result = advanced.apply(
          j,
          live.rebase(step['command'] as Map, prior),
        );
        commands++;
        verifyState(j.state, seed);
        expect(
          result.events.any((e) => e.kind == GameEventKind.futureMoveFailed),
          isFalse,
        );
        final retired =
            j.state.runtime.archive.waves - prior.runtime.archive.waves;
        if (retired == 1 && prior.runtime.waveRoots.length == 2) prefixes++;
        if (retired != 0 ||
            j.state.runtime.sequence != prior.runtime.sequence) {
          boundary = true;
          break;
        }
      }
      expect(boundary, isTrue);
      if (pass % 4 == 3 || j.state.runtime.archive.waves >= 8) {
        final layout = j.state.transfer.yard.physicalLayoutData;
        j.compact();
        final raw = jsonEncode(j.snapshot('owner'));
        final bytes = utf8.encode(raw).length;
        if (bytes > maxBytes) maxBytes = bytes;
        expect(bytes, lessThan(1024 * 1024));
        j = helpers.restore(
          j,
          jsonDecode(raw),
          resumedSessionId: 'varied-rolling-$pass',
        );
        expect(j.state.transfer.yard.physicalLayoutData, layout);
        verifyState(j.state, seed);
      }
    }
    expect(j.state.runtime.archive.waves, greaterThanOrEqualTo(8));
    expect(prefixes, greaterThan(0));
    watch.stop();
    // ignore: avoid_print
    print(
      'varied rolling: waves=${j.state.runtime.archive.waves} commands=$commands elapsedMs=${watch.elapsedMilliseconds} maxSnapshotBytes=$maxBytes',
    );
  }, timeout: const Timeout(Duration(minutes: 8)));
}
