import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'endless_engine_test.dart' as endless;
import 'game_engine_test.dart' as f;
import 'physical_arena_test.dart' as g;

GameConfiguration batch(String ns, {int count = 3, int x = 10}) {
  final placements = [
    for (var i = 0; i < count; i++)
      g.box('${ns}cargo-$i', x, 10, 10, 10, layer: i),
  ];
  final yard = TrainYard(
    physicalIndex: PhysicalObstructionIndex(g.validate(placements)),
    trains: [
      Train.initial(
        id: f.id('${ns}train'),
        wagons: [
          Wagon(
            id: f.id('${ns}wagon'),
            cargo: placements.map((p) => f.cargo(p.cargoId.value)),
            access: placements.map(
              (p) => WagonCargoAccess(cargoId: p.cargoId, layer: p.layer),
            ),
          ),
        ],
      ),
    ],
  );
  return GameConfiguration(
    id: f.id('${ns}batch'),
    mode: GameMode.journey,
    arenaProfile: g.profile,
    initialTransfer: f.transfer(
      trains: yard,
      a: f.ship('${ns}ship', units: count),
    ),
    matchingCatalog: f.catalog(),
    groups: f.independent,
  );
}

SolutionCertificate proof(GameConfiguration c) {
  final result = const PuzzleSolver().solve(physicalEndlessProofState(c));
  expect(result.status, SolverStatus.solved);
  return result.certificate!;
}

/// Test provider only: search in a test fixture, never a production UI provider.
final class FixtureProvider implements PhysicalEndlessContentProvider {
  const FixtureProvider({this.failure = ''});
  final String failure;
  @override
  String get id => 'physical-fixture-$failure';
  @override
  int get version => 1;
  @override
  EndlessWave? provide(EndlessRequest request) {
    if (failure == 'unavailable') return null;
    if (failure == 'throw') throw StateError('Fixture failed');
    final ns = failure == 'namespace' ? 'wrong/' : request.namespace;
    final c = batch(ns, count: request.stage == 0 ? 3 : 4);
    return EndlessWave(
      configuration: c,
      placements: const [],
      physicalCertificate: failure == 'missing'
          ? null
          : proof(
              failure == 'geometry'
                  ? batch(ns, count: request.stage == 0 ? 3 : 4, x: 20)
                  : c,
            ),
    );
  }
}

GameConfiguration configuration({
  PhysicalEndlessContentProvider provider = const FixtureProvider(),
  bool includeProof = true,
  EndlessRefillMeasure measure = EndlessRefillMeasure.clearedWave,
  EndlessArchivePolicy archive = EndlessArchivePolicy.settledPrefixWaves,
  int? interval = 5,
}) {
  final first = batch('initial/');
  return GameConfiguration(
    id: first.id,
    mode: GameMode.endless,
    arenaProfile: first.arenaProfile,
    initialTransfer: first.initialTransfer,
    matchingCatalog: first.matching.catalog,
    groups: first.groups,
    undoLimit: 2,
    endless: EndlessConfiguration(
      id: 'physical-test-endless',
      version: 1,
      seed: 17,
      provider: provider,
      measure: measure,
      refillThreshold: 0,
      refillAmount: 4,
      activeCargoLimit: 4,
      arenaCapacityUnits: 4,
      queueMinimum: 0,
      queueLimit: 3,
      stages: [
        EndlessStage(id: 'first', shipped: 0),
        EndlessStage(id: 'second', shipped: 3),
      ],
      initialPlacements: const [],
      historyPolicy: EndlessHistoryPolicy.barrierOnRefillAndResume,
      maxJournalEntries: 40,
      maxUndoHistory: 4,
      checkpointEvery: interval,
      archivePolicy: archive,
      initialPhysicalCertificate: includeProof ? proof(first) : null,
    ),
  );
}

EndlessJournal run(GameConfiguration c) =>
    EndlessJournal(initialConfiguration: c, sessionId: f.id('physical-run'));

void load(EndlessJournal r, int n) {
  for (var i = 0; i < n; i++) {
    final result = endless.shipOne(r);
    expect(result.isApplied, isTrue, reason: '${result.issue}');
  }
}

void main() {
  test('initial physical wave does not refill early into vacant docks', () {
    final r = run(configuration());
    final initial = r.state.transfer.yard.physicalIndex;
    expect(r.state.runtime.sequence, 0);
    load(r, 2);
    expect(r.state.runtime.sequence, 0);
    expect(r.state.transfer.yard.physicalIndex, same(initial));
    expect(r.state.transfer.yard.activeCargoCount, 1);
    expect(r.state.runtime.endlessIssue, isNull);
  });

  test('settled wave atomically reuses coordinates and increases stage', () {
    final r = run(configuration());
    final prior = r.state.transfer.yard;
    load(r, 3);
    final s = r.state;
    expect(s.runtime.sequence, 1);
    expect(s.runtime.stage, 1);
    expect(s.runtime.archive.shipped, 3);
    expect(s.runtime.archive.waves, 1);
    expect(s.transfer.yard.activeCargoCount, 4);
    expect(s.transfer.yard.physicalIndex!.geometry.placements.length, 4);
    expect(s.transfer.yard.sourceOf(f.id('initial/cargo-0')), isNull);
    expect(prior.activeCargoCount, 3);
    expect(s.configuration.initialCargoIds.length, 4);
    expect(s.historyLength, 0);
    expect(
      s.transfer.fleet.loadingPoints.map((p) => p.id),
      r.initialConfiguration.initialTransfer.fleet.loadingPoints.map(
        (p) => p.id,
      ),
    );
    expect(EndlessStatistics(s).physicalShipped, 3);
  });

  test('many waves retain bounded physical layout and compacted journal', () {
    final c = configuration();
    final r = run(c);
    load(r, 43);
    expect(r.state.runtime.sequence, 11);
    expect(r.state.runtime.archive.shipped, 43);
    expect(EndlessStatistics(r.state).completedWaves, 11);
    expect(r.state.transfer.yard.physicalIndex!.geometry.placements.length, 4);
    expect(r.state.transfer.fleet.departedShips, isEmpty);
    expect(r.state.configuration.initialCargoIds.length, 4);
    expect(r.compactionCount, greaterThan(0));
    expect(r.lastCompactionError, isNull);
    expect(r.entryCount, lessThan(5));
    expect(r.state.runtime.endlessIssue, isNull);
  });

  test(
    'materialized save restores live geometry and continues deterministically',
    () {
      final c = configuration();
      final r = run(c);
      load(r, 4);
      r.compact();
      final snapshot = jsonDecode(jsonEncode(r.snapshot('owner')));
      final restored = EndlessJournal.restore(
        snapshot,
        configuration: c,
        owner: 'owner',
        resumedSessionId: f.id('resumed'),
      );
      expect(
        restored.state.transfer.yard.physicalLayoutData,
        r.state.transfer.yard.physicalLayoutData,
      );
      expect(restored.state.movesUsed, r.state.movesUsed);
      expect(
        restored.state.runtime.archive.toJson(),
        r.state.runtime.archive.toJson(),
      );
      load(r, 8);
      expect(restored.state.status, GameSessionStatus.paused);
      final resumed = restored.execute(
        ResumeGame(
          sessionId: restored.state.sessionId,
          expectedVersion: restored.state.version,
        ),
      );
      expect(resumed.isApplied, isTrue, reason: resumed.issue?.toString());
      expect(restored.state.status, GameSessionStatus.active);
      load(restored, 8);
      expect(
        restored.state.transfer.yard.physicalLayoutData,
        r.state.transfer.yard.physicalLayoutData,
      );
      expect(
        restored.state.runtime.archive.toJson(),
        r.state.runtime.archive.toJson(),
      );
      expect(restored.state.runtime.sequence, r.state.runtime.sequence);
    },
  );

  test('schema 1 journal replays physical refills before first compaction', () {
    final c = configuration(interval: 30);
    final r = run(c);
    load(r, 7);
    final snapshot = jsonDecode(jsonEncode(r.snapshot('owner')));
    expect(snapshot['schema'], 1);
    final restored = EndlessJournal.restore(
      snapshot,
      configuration: c,
      owner: 'owner',
      resumedSessionId: f.id('replay'),
    );
    expect(
      restored.state.transfer.yard.physicalLayoutData,
      r.state.transfer.yard.physicalLayoutData,
    );
    expect(
      restored.state.runtime.archive.toJson(),
      r.state.runtime.archive.toJson(),
    );
  });

  for (final failure in [
    'missing',
    'geometry',
    'namespace',
    'unavailable',
    'throw',
  ]) {
    test('invalid replacement $failure does not archive or partly commit', () {
      final r = run(
        configuration(
          provider: FixtureProvider(failure: failure),
          interval: 30,
        ),
      );
      final index = r.state.transfer.yard.physicalIndex;
      load(r, 3);
      final s = r.state;
      expect(s.runtime.sequence, 0);
      expect(s.runtime.archive.isEmpty, isTrue);
      expect(s.transfer.yard.physicalIndex, same(index));
      expect(s.transfer.yard.remainingCargoCount, 0);
      expect(s.transfer.fleet.departedShips.single.loadedCargo.length, 3);
      expect(
        s.runtime.endlessIssue,
        failure == 'unavailable'
            ? EndlessContentIssue.unavailable
            : failure == 'throw'
            ? EndlessContentIssue.providerFailed
            : EndlessContentIssue.invalidContent,
      );
      expect(s.isTerminal, isFalse);
    });
  }

  test(
    'unsupported initial physical policies reject rather than fall back',
    () {
      expect(() => configuration(includeProof: false), throwsArgumentError);
      expect(
        () => configuration(measure: EndlessRefillMeasure.cargoCount),
        throwsArgumentError,
      );
      expect(
        () => configuration(archive: EndlessArchivePolicy.retainDetails),
        throwsArgumentError,
      );
      expect(() => configuration(interval: null), throwsArgumentError);
    },
  );

  test('physical checkpoint cannot omit geometry or change its version', () {
    final c = configuration();
    final r = run(c);
    load(r, 1);
    r.compact();
    for (final remove in [true, false]) {
      final raw = jsonDecode(jsonEncode(r.snapshot('owner')));
      final state = raw['checkpoint']['state'] as Map;
      if (remove) {
        state.remove('physicalLayout');
      } else {
        state['physicalLayout']['geometryVersion'] = 999;
      }
      expect(
        () => EndlessJournal.restore(
          raw,
          configuration: c,
          owner: 'owner',
          resumedSessionId: f.id('corrupt'),
        ),
        throwsA(isA<EndlessSnapshotException>()),
      );
    }
  });
}
