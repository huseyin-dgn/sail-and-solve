import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'endless_engine_test.dart' as endless;

const provider = ProceduralBalancedPhysicalEndlessProvider();
const ns = 'endless/17/initial/';
EntityId id(String name) => EntityId('$ns$name');

EndlessJournal run({int interval = 128}) => EndlessJournal(
  initialConfiguration: PhysicalBalanceEndlessDevelopment.configuration(
    checkpointInterval: interval,
  ),
  sessionId: EntityId('balance-run'),
);

GameCommandResult transfer(
  EndlessJournal journal,
  String name,
  CargoDestination destination,
) {
  final s = journal.state;
  final cargo = id(name);
  final result = journal.execute(
    TransferCargo(
      sessionId: s.sessionId,
      expectedVersion: s.version,
      transfer: CargoTransferCommand(
        cargoId: cargo,
        source: s.transfer.locate(cargo)!.address,
        destination: destination,
        confirmStorage: true,
      ),
    ),
  );
  expect(
    result.isApplied,
    isTrue,
    reason: '${result.issue} / ${result.transfer?.issue}',
  );
  return result;
}

void send(EndlessJournal journal, String name) =>
    transfer(journal, name, CargoDestination.ship(id('ship-red')));

void retrieve(EndlessJournal journal, String name) => transfer(
  journal,
  name,
  CargoDestination.storage(journal.state.transfer.storage.id),
);

Ship red(EndlessJournal journal) =>
    journal.state.transfer.fleet.shipById(id('ship-red'))!;

void wrongOrder(EndlessJournal journal) {
  for (final name in [
    'cargo-0-0-1',
    'cargo-0-1-1',
    'cargo-0-1-0',
    'cargo-0-0-0',
  ]) {
    send(journal, name);
  }
}

EndlessJournal restore(
  EndlessJournal journal,
  Object? snapshot, {
  String resumedSessionId = 'balance-resumed',
}) {
  final restored = EndlessJournal.restore(
    snapshot,
    configuration: journal.initialConfiguration,
    owner: 'owner',
    resumedSessionId: EntityId(resumedSessionId),
  );
  expect(restored.state.status, GameSessionStatus.paused);
  final result = restored.execute(
    ResumeGame(
      sessionId: restored.state.sessionId,
      expectedVersion: restored.state.version,
    ),
  );
  expect(result.isApplied, isTrue, reason: '${result.issue}');
  return restored;
}

void main() {
  test(
    'balance waves use exact geometry, three ships and real direct proof',
    () {
      for (final stage in [0, 1]) {
        final w = provider.waveFor(seed: 17, sequence: 0, stage: stage)!;
        final c = w.configuration;
        final count = stage == 0 ? 12 : 24;
        expect(c.initialTransfer.yard.remainingCargoCount, count);
        expect(c.initialTransfer.fleet.activeShips, hasLength(3));
        expect(
          c.initialTransfer.yard.physicalIndex!.geometry.placements,
          hasLength(count),
        );
        expect(w.physicalCertificate!.steps, hasLength(count));
        expect(
          w.physicalCertificate!.verify(physicalEndlessProofState(c)),
          isTrue,
        );
        expect(c.initialTransfer.allCargo.map((c) => c.weight).toSet(), {1, 2});
        expect(
          c.initialTransfer.fleet.activeShips.every((s) => s.balance != null),
          isTrue,
        );
      }
    },
  );

  test('seed, sequence and stage reproduce geometry and proof', () {
    final a = provider.waveFor(seed: 17, sequence: 3, stage: 1)!;
    final b = provider.waveFor(seed: 17, sequence: 3, stage: 1)!;
    final c = provider.waveFor(seed: 18, sequence: 3, stage: 1)!;
    expect(
      a.configuration.initialTransfer.yard.physicalLayoutData,
      b.configuration.initialTransfer.yard.physicalLayoutData,
    );
    expect(a.physicalCertificate!.toJson(), b.physicalCertificate!.toJson());
    expect(
      a.configuration.initialTransfer.yard.physicalLayoutData,
      isNot(c.configuration.initialTransfer.yard.physicalLayoutData),
    );
    expect(
      a.physicalCertificate!.verify(physicalEndlessProofState(c.configuration)),
      isFalse,
    );
    expect(provider.waveFor(seed: -1, sequence: 0, stage: 0), isNull);
    expect(provider.waveFor(seed: 17, sequence: 0, stage: 2), isNull);
  });

  test('wrong automatic weight order prevents full ship from departing', () {
    final r = run();
    wrongOrder(r);
    final ship = red(r);
    expect(ship.capacityTargetReached, isTrue);
    expect(ship.balance!.isBalanced, isFalse);
    expect(ship.balance!.frontRearDifference, 0);
    expect(ship.balance!.leftRightDifference, 2);
    expect(r.state.transfer.fleet.statusOf(ship.id), ShipLifecycle.active);
    expect(r.state.runtime.sequence, 0);
    expect(EndlessStatistics(r.state).physicalShipped, 0);
  });

  test(
    'two LIFO retrievals and reloads correct balance through real commands',
    () {
      final r = run();
      wrongOrder(r);
      retrieve(r, 'cargo-0-0-1');
      retrieve(r, 'cargo-0-1-1');
      expect(r.state.transfer.remainingRetrievals, 0);
      expect(red(r).balance!.nextSequence, 4);
      send(r, 'cargo-0-1-1');
      send(r, 'cargo-0-0-1');
      final ship = red(r);
      expect(ship.balance!.isBalanced, isTrue);
      expect(ship.balance!.nextSequence, 6);
      expect(r.state.transfer.fleet.statusOf(ship.id), ShipLifecycle.departed);
      expect(r.state.transfer.storage.isEmpty, isTrue);
      expect(EndlessStatistics(r.state).physicalShipped, 4);
    },
  );

  test('materialized save retains vacancy policy and allocation gaps', () {
    final r = run();
    wrongOrder(r);
    retrieve(r, 'cargo-0-0-1');
    r.compact();
    final snapshot = jsonDecode(jsonEncode(r.snapshot('owner')));
    expect(snapshot['schema'], 2);
    final loaded = restore(r, snapshot);
    expect(
      red(loaded).balance!.configuration.vacancyPolicy,
      CargoBalanceVacancyPolicy.continueSequence,
    );
    expect(
      red(loaded).balance!.loadingSequences,
      red(r).balance!.loadingSequences,
    );
    expect(red(loaded).balance!.nextSequence, 4);
    expect(loaded.state.transfer.remainingRetrievals, 1);
    retrieve(loaded, 'cargo-0-1-1');
    send(loaded, 'cargo-0-1-1');
    send(loaded, 'cargo-0-0-1');
    expect(
      loaded.state.transfer.fleet.statusOf(id('ship-red')),
      ShipLifecycle.departed,
    );
  });

  test('changed or missing physical balance policy in local save rejects', () {
    final r = run();
    send(r, 'cargo-0-0-1');
    r.compact();
    for (final field in ['vacancy', 'frontRear', 'balance']) {
      final raw = jsonDecode(jsonEncode(r.snapshot('owner')));
      final ship = raw['checkpoint']['state']['docks'][0]['ship'] as Map;
      if (field == 'vacancy') {
        (ship['balance'] as Map).remove('vacancy');
      } else if (field == 'frontRear') {
        ship['balance']['frontRear'] = 100;
      } else {
        ship['balance'] = null;
      }
      expect(
        () => EndlessJournal.restore(
          raw,
          configuration: r.initialConfiguration,
          owner: 'owner',
          resumedSessionId: EntityId('bad'),
        ),
        throwsA(isA<EndlessSnapshotException>()),
      );
    }
  });

  test(
    'partial renewal retains balanced ships, FIFO and certified geometry',
    () {
      final r = run();
      for (var i = 0; i < 9; i++) {
        expect(endless.shipOne(r).isApplied, isTrue);
      }
      final s = r.state;
      expect(s.runtime.sequence, 1);
      expect(s.runtime.waveRoots, hasLength(2));
      expect(s.transfer.yard.remainingCargoCount, 15);
      expect(s.transfer.fleet.activeShips, hasLength(3));
      expect(s.transfer.fleet.queue.ships, hasLength(1));
      expect(red(r).balance!.isBalanced, isTrue);
      expect(
        s.transfer.fleet.knownShips.every((sh) => sh.balance != null),
        isTrue,
      );
    },
  );

  test('long balance run crosses stages with bounded ownership and replay', () {
    final r = run(interval: 5);
    for (var i = 0; i < 40; i++) {
      expect(endless.shipOne(r).isApplied, isTrue);
      final s = r.state;
      expect(s.runtime.endlessIssue, isNull);
      expect(s.runtime.waveRoots.length, lessThanOrEqualTo(2));
      expect(
        s.transfer.yard.physicalIndex!.geometry.placements.length,
        lessThanOrEqualTo(48),
      );
      expect(
        s.transfer.fleet.departedShips.every((sh) => sh.balance!.isBalanced),
        isTrue,
      );
      final loaded = s.transfer.fleet.activeShips.fold<int>(
        0,
        (n, sh) => n + sh.loadedCargo.length,
      );
      expect(EndlessStatistics(s).physicalShipped + loaded, i + 1);
      expect(r.lastCompactionError, isNull);
    }
    expect(r.state.runtime.stage, 1);
    expect(r.compactionCount, greaterThan(0));
    r.compact();
    final copy = restore(r, jsonDecode(jsonEncode(r.snapshot('owner'))));
    for (var i = 0; i < 8; i++) {
      expect(endless.shipOne(r).isApplied, isTrue);
      expect(endless.shipOne(copy).isApplied, isTrue);
    }
    expect(
      copy.state.transfer.yard.physicalLayoutData,
      r.state.transfer.yard.physicalLayoutData,
    );
    expect(
      copy.state.runtime.archive.toJson(),
      r.state.runtime.archive.toJson(),
    );
    expect(
      EndlessStatistics(copy.state).physicalShipped,
      EndlessStatistics(r.state).physicalShipped,
    );
  });

  test('ordinary physical provider does not admit balance batches', () {
    final c = PhysicalBalanceEndlessDevelopment.configuration();
    final p = c.endless!;
    expect(
      () => GameConfiguration(
        id: c.id,
        mode: c.mode,
        arenaProfile: c.arenaProfile,
        initialTransfer: c.initialTransfer,
        matchingCatalog: c.matching.catalog,
        groups: c.groups,
        endless: EndlessConfiguration(
          id: 'wrong-provider',
          version: 1,
          seed: p.seed,
          provider: const ProceduralPhysicalEndlessProvider(),
          measure: p.measure,
          refillThreshold: p.refillThreshold,
          refillAmount: p.refillAmount,
          activeCargoLimit: p.activeCargoLimit,
          arenaCapacityUnits: p.arenaCapacityUnits,
          queueMinimum: p.queueMinimum,
          queueLimit: p.queueLimit,
          stages: p.stages,
          initialPlacements: const [],
          historyPolicy: p.historyPolicy,
          maxJournalEntries: p.maxJournalEntries,
          maxUndoHistory: p.maxUndoHistory,
          checkpointEvery: p.checkpointEvery,
          archivePolicy: p.archivePolicy,
          initialPhysicalCertificate: p.initialPhysicalCertificate,
        ),
      ),
      throwsArgumentError,
    );
  });
}
