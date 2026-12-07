import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'endless_engine_test.dart' as old;
import 'game_engine_test.dart' as f;
import 'physical_endless_test.dart' as e;

GameConfiguration batch(String ns, {bool threeShips = false}) {
  final first = e.batch(ns);
  if (!threeShips) return first;
  final t = first.initialTransfer;
  return GameConfiguration(
    id: first.id,
    mode: GameMode.journey,
    arenaProfile: first.arenaProfile,
    matchingCatalog: first.matching.catalog,
    groups: first.groups,
    initialTransfer: CargoTransferState(
      yard: t.yard,
      fleet: ShipFleet(
        loadingPoints: [
          for (var i = 0; i < 3; i++)
            LoadingPoint(
              id: t.fleet.loadingPoints[i].id,
              ship: f.ship('${ns}ship-$i', units: 1),
            ),
        ],
      ),
      storage: t.storage,
      remainingRetrievals: t.remainingRetrievals,
    ),
  );
}

final class FixturePartialProvider
    implements PartialPhysicalEndlessContentProvider {
  const FixturePartialProvider({
    this.rejectPartial = false,
    this.threeShips = false,
  });
  final bool rejectPartial, threeShips;
  @override
  String get id => 'partial-fixture-$rejectPartial-$threeShips';
  @override
  int get version => 1;
  @override
  int get partialRefillThreshold => 1;
  @override
  EndlessWave provide(EndlessRequest request) {
    final c = batch(request.namespace, threeShips: threeShips);
    return EndlessWave(
      configuration: c,
      placements: const [],
      physicalCertificate:
          rejectPartial && request.state.transfer.yard.remainingCargoCount > 0
          ? null
          : e.proof(c),
    );
  }
}

GameConfiguration configuration({
  bool rejectPartial = false,
  bool threeShips = false,
  int interval = 80,
}) {
  final first = batch('endless/17/initial/', threeShips: threeShips);
  return GameConfiguration(
    id: first.id,
    mode: GameMode.endless,
    arenaProfile: first.arenaProfile,
    initialTransfer: first.initialTransfer,
    matchingCatalog: first.matching.catalog,
    groups: first.groups,
    undoLimit: 2,
    endless: EndlessConfiguration(
      id: 'partial-fixture-run',
      version: 1,
      seed: 17,
      provider: FixturePartialProvider(
        rejectPartial: rejectPartial,
        threeShips: threeShips,
      ),
      measure: EndlessRefillMeasure.clearedWave,
      refillThreshold: 0,
      refillAmount: 3,
      activeCargoLimit: 6,
      arenaCapacityUnits: 6,
      queueMinimum: 0,
      queueLimit: 3,
      stages: [EndlessStage(id: 'first', shipped: 0)],
      initialPlacements: const [],
      historyPolicy: EndlessHistoryPolicy.barrierOnRefillAndResume,
      maxJournalEntries: 100,
      maxUndoHistory: 8,
      checkpointEvery: interval,
      archivePolicy: EndlessArchivePolicy.settledPrefixWaves,
      initialPhysicalCertificate: e.proof(first),
    ),
  );
}

void resume(EndlessJournal r) {
  expect(r.state.status, GameSessionStatus.paused);
  final result = r.execute(
    ResumeGame(sessionId: r.state.sessionId, expectedVersion: r.state.version),
  );
  expect(result.isApplied, isTrue, reason: '${result.issue}');
}

void main() {
  test(
    'real cargo command admits a second wave before the old wave settles',
    () {
      final r = e.run(configuration());
      e.load(r, 1);
      expect(r.state.runtime.sequence, 0);
      final prior = r.state;
      final result = old.shipOne(r);
      expect(result.isApplied, isTrue);
      final s = r.state;
      expect(s.runtime.sequence, 1);
      expect(s.runtime.waveRoots, hasLength(2));
      expect(s.runtime.archive.isEmpty, isTrue);
      expect(s.transfer.yard.remainingCargoCount, 4);
      expect(s.transfer.yard.physicalIndex!.geometry.placements, hasLength(6));
      expect(s.transfer.fleet.activeShips.first.loadedCargo, hasLength(2));
      expect(s.transfer.storage.id, prior.transfer.storage.id);
      expect(s.transfer.storage.capacity, prior.transfer.storage.capacity);
      expect(s.transfer.storage.isEmpty, isTrue);
      expect(
        s.transfer.remainingRetrievals,
        prior.transfer.remainingRetrievals,
      );
      expect(s.historyLength, 0);
      expect(
        result.events.any(
          (event) => event.kind == GameEventKind.endlessRefilled,
        ),
        isTrue,
      );
      expect(s.runtime.endlessIssue, isNull);
    },
  );

  test(
    'prefix archive releases original coordinates while a later wave is live',
    () {
      final r = e.run(configuration());
      e.load(r, 3);
      expect(r.state.runtime.waveRoots, hasLength(2));
      r.compact();
      expect(r.lastCompactionError, isNull);
      expect(r.state.runtime.archive.waves, 1);
      expect(r.state.runtime.archive.shipped, 3);
      expect(r.state.runtime.waveRoots, hasLength(1));
      expect(
        r.state.transfer.yard.physicalIndex!.geometry.placements,
        hasLength(3),
      );
      expect(
        r.state.transfer.yard.sourceOf(f.id('endless/17/initial/cargo-0')),
        isNull,
      );
      e.load(r, 2);
      final s = r.state;
      expect(s.runtime.sequence, 2);
      expect(s.runtime.waveRoots, hasLength(2));
      final reused = s
          .transfer
          .yard
          .physicalIndex!
          .geometry
          .placements[f.id('endless/17/1/cargo-0')]!;
      expect(reused.footprint.origin.x, 10);
      expect(reused.footprint.origin.y, 10);
    },
  );

  test('new ships fill vacancies and retain FIFO waiting ship', () {
    final r = e.run(configuration(threeShips: true));
    e.load(r, 2);
    final s = r.state;
    expect(s.runtime.waveRoots, hasLength(2));
    expect(s.transfer.fleet.activeShips, hasLength(3));
    expect(s.transfer.fleet.queue.ships, hasLength(1));
    final queued = s.transfer.fleet.queue.ships.single.id;
    final oldShip = s.transfer.fleet.activeShips.singleWhere(
      (ship) => ship.id.value.startsWith('endless/17/initial/'),
    );
    final cargo = s.transfer.yard.activeTrains
        .expand((train) => train.activeWagons)
        .expand((wagon) => wagon.cargo)
        .singleWhere(
          (cargo) => cargo.id.value.startsWith('endless/17/initial/'),
        );
    final result = r.execute(
      TransferCargo(
        sessionId: s.sessionId,
        expectedVersion: s.version,
        transfer: CargoTransferCommand(
          cargoId: cargo.id,
          source: s.transfer.locate(cargo.id)!.address,
          destination: CargoDestination.ship(oldShip.id),
        ),
      ),
    );
    expect(result.isApplied, isTrue, reason: '${result.issue}');
    expect(r.state.transfer.fleet.queue.ships, isEmpty);
    expect(
      r.state.transfer.fleet.activeShips.any((ship) => ship.id == queued),
      isTrue,
    );
    r.compact();
    expect(r.state.runtime.archive.waves, 1);
  });

  test(
    'cross-wave manifest ownership defers prefix archive until all settle',
    () {
      final r = e.run(configuration(threeShips: true));
      e.load(r, 2);
      final s = r.state;
      final cargo = s.transfer.yard.activeTrains
          .expand((train) => train.activeWagons)
          .expand((wagon) => wagon.cargo)
          .singleWhere(
            (cargo) => cargo.id.value.startsWith('endless/17/initial/'),
          );
      final newShip = s.transfer.fleet.activeShips.firstWhere(
        (ship) => ship.id.value.startsWith('endless/17/0/'),
      );
      final result = r.execute(
        TransferCargo(
          sessionId: s.sessionId,
          expectedVersion: s.version,
          transfer: CargoTransferCommand(
            cargoId: cargo.id,
            source: s.transfer.locate(cargo.id)!.address,
            destination: CargoDestination.ship(newShip.id),
          ),
        ),
      );
      expect(result.isApplied, isTrue, reason: '${result.issue}');
      r.compact();
      expect(r.state.runtime.archive.waves, 0);
      expect(r.state.runtime.waveRoots, hasLength(2));
      expect(
        r.state.transfer.yard.physicalIndex!.geometry.placements,
        hasLength(6),
      );
      e.load(r, 3);
      expect(r.state.runtime.archive.waves, 2);
      expect(r.state.runtime.sequence, 2);
      expect(r.state.runtime.waveRoots, hasLength(1));
      expect(r.state.runtime.endlessIssue, isNull);
    },
  );

  test('invalid optional wave defers without changing ownership or setting a content error', () {
    final r = e.run(configuration(rejectPartial: true));
    e.load(r, 2);
    expect(r.state.runtime.sequence, 0);
    expect(r.state.runtime.archive.isEmpty, isTrue);
    expect(r.state.runtime.endlessIssue, isNull);
    expect(
      r.state.transfer.yard.physicalIndex!.geometry.placements,
      hasLength(3),
    );
    expect(r.state.transfer.fleet.activeShips.single.loadedCargo, hasLength(2));
    e.load(r, 1);
    expect(r.state.runtime.sequence, 1);
    expect(r.state.runtime.archive.waves, 1);
    expect(r.state.runtime.waveRoots, hasLength(1));
    expect(r.state.runtime.endlessIssue, isNull);
  });

  test(
    'schema one replay restores two retained waves and continues identically',
    () {
      final c = configuration();
      final r = e.run(c);
      e.load(r, 2);
      final raw = jsonDecode(jsonEncode(r.snapshot('owner')));
      expect(raw['schema'], 1);
      final restored = EndlessJournal.restore(
        raw,
        configuration: c,
        owner: 'owner',
        resumedSessionId: f.id('partial-replay'),
      );
      expect(restored.state.runtime.waveRoots, r.state.runtime.waveRoots);
      expect(
        restored.state.transfer.yard.physicalLayoutData,
        r.state.transfer.yard.physicalLayoutData,
      );
      resume(restored);
      e.load(restored, 6);
      e.load(r, 6);
      expect(
        restored.state.runtime.archive.toJson(),
        r.state.runtime.archive.toJson(),
      );
      expect(
        restored.state.transfer.yard.physicalLayoutData,
        r.state.transfer.yard.physicalLayoutData,
      );
    },
  );

  test(
    'materialized checkpoint keeps two waves and continues deterministically',
    () {
      final c = configuration();
      final r = e.run(c);
      e.load(r, 2);
      r.compact();
      final raw = jsonDecode(jsonEncode(r.snapshot('owner')));
      expect(raw['schema'], 2);
      final restored = EndlessJournal.restore(
        raw,
        configuration: c,
        owner: 'owner',
        resumedSessionId: f.id('partial-compact'),
      );
      expect(restored.state.runtime.waveRoots, hasLength(2));
      expect(
        restored.state.transfer.yard.physicalLayoutData,
        r.state.transfer.yard.physicalLayoutData,
      );
      resume(restored);
      e.load(restored, 9);
      e.load(r, 9);
      expect(restored.state.runtime.sequence, r.state.runtime.sequence);
      expect(
        restored.state.runtime.archive.toJson(),
        r.state.runtime.archive.toJson(),
      );
      expect(
        restored.state.transfer.yard.physicalLayoutData,
        r.state.transfer.yard.physicalLayoutData,
      );
    },
  );

  test('checkpoint rejects reordered and duplicated wave roots', () {
    final c = configuration();
    final r = e.run(c);
    e.load(r, 2);
    r.compact();
    for (final duplicate in [false, true]) {
      final raw = jsonDecode(jsonEncode(r.snapshot('owner')));
      final state = raw['checkpoint']['state'] as Map;
      final roots = state['endless']['waveRoots'] as List;
      state['endless']['waveRoots'] = duplicate
          ? [roots.first, roots.first]
          : roots.reversed.toList();
      expect(
        () => EndlessJournal.restore(
          raw,
          configuration: c,
          owner: 'owner',
          resumedSessionId: f.id('partial-corrupt'),
        ),
        throwsA(isA<EndlessSnapshotException>()),
      );
    }
  });

  test(
    'many partial renewals and auto compaction retain at most two waves',
    () {
      final r = e.run(configuration(interval: 5));
      for (var i = 0; i < 43; i++) {
        e.load(r, 1);
        final s = r.state;
        expect(s.runtime.waveRoots.length, lessThanOrEqualTo(2));
        expect(
          s.transfer.yard.physicalIndex!.geometry.placements.length,
          lessThanOrEqualTo(6),
        );
        expect(
          s.runtime.archive.waves + s.runtime.waveRoots.length,
          s.runtime.sequence + 1,
        );
        expect(s.runtime.endlessIssue, isNull);
        expect(r.lastCompactionError, isNull);

        final stats = EndlessStatistics(s);
        final activeLoaded = s.transfer.fleet.activeShips.fold<int>(
          0,
          (sum, ship) => sum + ship.loadedCargo.length,
        );

        expect(s.movesUsed, i + 1);
        expect(activeLoaded, lessThanOrEqualTo(4));
        expect(stats.physicalShipped + activeLoaded, i + 1);
      }
      expect(r.compactionCount, greaterThan(0));
      expect(r.entryCount, lessThan(5));
    },
  );

  test('partial procedural preset has distinct save identity and legacy preset remains unchanged', () {
    final settled = PhysicalEndlessDevelopment.configuration();
    final partial = PhysicalEndlessDevelopment.configuration(
      partialRenewal: true,
    );
    expect(
      settled.endless!.provider,
      isNot(isA<PartialPhysicalEndlessContentProvider>()),
    );
    expect(
      partial.endless!.provider,
      isA<PartialPhysicalEndlessContentProvider>(),
    );
    expect(partial.endless!.id, isNot(settled.endless!.id));
    expect(partial.endless!.provider.id, isNot(settled.endless!.provider.id));
    expect(
      partial.initialTransfer.yard.physicalLayoutData,
      settled.initialTransfer.yard.physicalLayoutData,
    );
    final r = e.run(partial);
    e.load(r, 3);
    expect(r.state.runtime.endlessIssue, isNull);
    expect(r.state.runtime.waveRoots.length, lessThanOrEqualTo(2));
    r.compact();
    expect(r.lastCompactionError, isNull);
  });
}
