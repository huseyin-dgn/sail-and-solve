import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_balance_endless_test.dart' as balance;
import 'physical_future_endless_test.dart' as future;

const providers = <ProceduralLinkedPhysicalEndlessProvider>[
  ProceduralLinkedPhysicalEndlessProvider(),
  ProceduralLinkedFuturePhysicalEndlessProvider(),
  ProceduralLinkedBalancedPhysicalEndlessProvider(),
  ProceduralLinkedFutureBalancedPhysicalEndlessProvider(),
];

EndlessJournal run({
  bool delayed = false,
  bool balanced = false,
  int interval = 128,
}) => EndlessJournal(
  initialConfiguration: PhysicalLinkedEndlessDevelopment.configuration(
    future: delayed,
    balance: balanced,
    checkpointInterval: interval,
  ),
  sessionId: EntityId('physical-linked-run'),
);

LinkedCargoGroup group(GameState s, int color, int layer) => s
    .configuration
    .linkedCargo!
    .group(EntityId('endless/17/initial/wagon-$color/linked-$layer-0'))!;

TransferCargoGroup command(
  GameState s,
  LinkedCargoGroup g, {
  bool split = false,
}) {
  final options = const GameQueries().linkedGroup(s, g.id);
  final distribution = split
      ? options.distributions.firstWhere(
          (d) => d.assignments.values.toSet().length == 2,
        )
      : options.distributions.first;
  return TransferCargoGroup(
    sessionId: s.sessionId,
    expectedVersion: s.version,
    transfer: LinkedCargoTransferCommand(
      groupId: g.id,
      sources: options.sources,
      assignments: distribution.assignments,
    ),
  );
}

GameCommandResult send(EndlessJournal r, LinkedCargoGroup g) {
  final result = r.execute(command(r.state, g));
  expect(
    result.isApplied,
    isTrue,
    reason: '${result.issue} / ${result.transfer?.issue}',
  );
  return result;
}

int settleOne(EndlessJournal r) {
  final s = r.state;
  expect(s.futureMoves.pending, isEmpty);
  final g = s.configuration.linkedCargo!.groups.firstWhere(
    (g) => const GameQueries().linkedGroup(s, g.id).distributions.isNotEmpty,
  );
  // Prefer yard order to preserve the authored balance sequence, including
  // advanced pairs. This is only a driver of real engine commands.
  final ordered = s.transfer.yard.activeTrains
      .expand((t) => t.activeWagons)
      .expand((w) => w.cargo)
      .map((c) => s.configuration.linkedCargo!.groupFor(c.id))
      .whereType<LinkedCargoGroup>()
      .firstWhere(
        (g) =>
            const GameQueries().linkedGroup(s, g.id).distributions.isNotEmpty,
        orElse: () => g,
      );
  send(r, ordered);
  if (r.state.futureMoves.pending.isNotEmpty) future.wait(r);
  expect(r.state.futureMoves.pending, isEmpty);
  expect(r.state.runtime.endlessIssue, isNull);
  expect(r.lastCompactionError, isNull);
  return ordered.memberIds.length;
}

void main() {
  test(
    'four separate profiles certify pairs, triples and combined mechanics',
    () {
      expect(providers.map((p) => p.id).toSet(), hasLength(4));
      for (final p in providers) {
        for (final stage in [0, 1]) {
          final w = p.waveFor(seed: 17, sequence: 0, stage: stage)!;
          final c = w.configuration;
          final proof = w.physicalCertificate!;
          final expectedSize =
              stage == 1 && p is! BalancedPhysicalEndlessContentProvider
              ? 3
              : 2;
          expect(
            c.linkedCargo!.groups.every(
              (g) => g.memberIds.length == expectedSize,
            ),
            isTrue,
          );
          expect(proof.verify(physicalEndlessProofState(c)), isTrue);
          expect(
            proof.steps.any(
              (step) => (step['command'] as Map)['kind'] == 'group',
            ),
            isTrue,
          );
          expect(
            proof.steps.any(
              (step) => (step['command'] as Map)['kind'] == 'wait',
            ),
            p is FuturePhysicalEndlessContentProvider,
          );
          expect(
            p
                .waveFor(seed: 17, sequence: 0, stage: stage)!
                .physicalCertificate!
                .toJson(),
            proof.toJson(),
          );
        }
      }
    },
  );

  test('blocked lower group and individual member reject atomically', () {
    final r = run(), s = r.state;
    final lower = group(s, 0, 0), upper = group(s, 0, 1);
    expect(const GameQueries().linkedGroup(s, lower.id).distributions, isEmpty);
    final red = balance.id('ship-red');
    final rejected = r.execute(
      TransferCargoGroup(
        sessionId: s.sessionId,
        expectedVersion: s.version,
        transfer: LinkedCargoTransferCommand(
          groupId: lower.id,
          sources: {
            for (final id in lower.memberIds)
              id: s.transfer.locate(id)!.address,
          },
          assignments: {for (final id in lower.memberIds) id: red},
        ),
      ),
    );
    expect(rejected.isApplied, isFalse);
    expect(r.state, same(s));
    final id = upper.memberIds.first;
    final single = r.execute(
      TransferCargo(
        sessionId: s.sessionId,
        expectedVersion: s.version,
        transfer: CargoTransferCommand(
          cargoId: id,
          source: s.transfer.locate(id)!.address,
          destination: CargoDestination.ship(red),
        ),
      ),
    );
    expect(single.isApplied, isFalse);
    expect(r.state, same(s));
    send(r, upper);
    expect(r.state.movesUsed, 1);
    expect(r.state.transfer.yard.remainingCargoCount, 10);
    expect(
      const GameQueries().linkedGroup(r.state, lower.id).distributions,
      isNotEmpty,
    );
  });

  test(
    'one physical group can split atomically between two compatible ships',
    () {
      final batch = providers.first
          .waveFor(seed: 17, sequence: -1, stage: 0)!
          .configuration;
      final old = batch.initialTransfer, red = old.fleet.activeShips.first;
      final blue = old.fleet.activeShips[1], gold = old.fleet.activeShips[2];
      Ship ship(String name, int units, int weight) => Ship(
        id: EntityId(name),
        capacity: ShipCapacity(totalUnits: units, maxWeight: weight),
        acceptanceConditionIds: red.acceptanceConditionIds,
      );
      final a = ship('split-a', 1, 2), b = ship('split-b', 3, 6);
      final points = old.fleet.loadingPoints;
      final c = GameConfiguration(
        id: batch.id,
        mode: GameMode.journey,
        arenaProfile: batch.arenaProfile,
        matchingCatalog: batch.matching.catalog,
        groups: batch.groups,
        linkedCargo: batch.linkedCargo,
        initialTransfer: CargoTransferState(
          yard: old.yard,
          storage: old.storage,
          remainingRetrievals: old.remainingRetrievals,
          fleet: ShipFleet(
            loadingPoints: [
              points[0].withShip(a),
              points[1].withShip(b),
              points[2].withShip(blue),
            ],
            queue: ShipQueue(ships: [gold]),
          ),
        ),
      );
      final s = physicalEndlessProofState(c), g = group(s, 0, 1);
      final result = const GameEngine().execute(s, command(s, g, split: true));
      expect(result.isApplied, isTrue);
      expect(result.state.movesUsed, 1);
      expect(
        result.state.transfer.fleet.shipById(a.id)!.loadedCargo,
        hasLength(1),
      );
      expect(
        result.state.transfer.fleet.shipById(b.id)!.loadedCargo,
        hasLength(1),
      );
      expect(
        result.state.transfer.fleet.statusOf(a.id),
        ShipLifecycle.departed,
      );
      expect(
        result.state.transfer.fleet.statusOf(gold.id),
        ShipLifecycle.active,
      );
      expect(
        g.memberIds.every(
          (id) =>
              result.state.transfer.locate(id)!.kind !=
              CargoLocationKind.activeWagon,
        ),
        isTrue,
      );
    },
  );

  test(
    'delayed group locks all owners and cancellation releases all members',
    () {
      final r = run(delayed: true), g = group(r.state, 0, 1);
      final before = r.state;
      send(r, g);
      final op = r.state.futureMoves.pending.single;
      expect(op.groupId, g.id);
      expect(op.members, hasLength(2));
      expect(r.state.futureMoves.reservations[op.shipId]!.capacity, 2);
      expect(r.state.futureMoves.reservations[op.shipId]!.weight, 3);
      for (final member in g.memberIds) {
        expect(r.state.futureMoves.isLocked(member), isTrue);
        expect(
          r.state.transfer.locate(member)!.address,
          before.transfer.locate(member)!.address,
        );
      }
      future.cancel(r);
      expect(r.state.futureMoves.cancellationsRemaining, 2);
      expect(r.state.movesUsed, 2);
      expect(r.state.futureMoves.reservations, isEmpty);
      expect(
        g.memberIds.every((id) => !r.state.futureMoves.isLocked(id)),
        isTrue,
      );
      send(r, g);
      future.wait(r);
      expect(r.state.transfer.yard.remainingCargoCount, 10);
      expect(r.state.futureMoves.cancellationsRemaining, 2);
    },
  );

  test(
    'two group reservations settle separately, preserving the other group',
    () {
      final r = run(delayed: true, balanced: true);
      send(r, group(r.state, 0, 1));
      send(r, group(r.state, 1, 1));
      expect(r.state.futureMoves.pending, hasLength(2));
      final second = r.state.futureMoves.pending.last;
      expect(second.members.every((m) => m.balanceReservation != null), isTrue);
      future.wait(r);
      expect(r.state.futureMoves.pending.single.id, second.id);
      future.wait(r);
      expect(r.state.futureMoves.pending, isEmpty);
      expect(r.state.transfer.yard.remainingCargoCount, 8);
    },
  );

  test('combined pending group survives schema 1 and schema 2 restore', () {
    for (final compact in [false, true]) {
      final r = run(delayed: true, balanced: true);
      send(r, group(r.state, 0, 1));
      if (compact) r.compact();
      final copy = balance.restore(
        r,
        jsonDecode(jsonEncode(r.snapshot('owner'))),
      );
      final op = r.state.futureMoves.pending.single,
          restored = copy.state.futureMoves.pending.single;
      expect(restored.groupId, op.groupId);
      expect(
        restored.members.map((m) => m.cargoId),
        op.members.map((m) => m.cargoId),
      );
      expect(
        restored.members.map((m) => m.balanceReservation!.sequence),
        op.members.map((m) => m.balanceReservation!.sequence),
      );
      future.wait(r);
      future.wait(copy);
      expect(
        balance.red(copy).balance!.assignments,
        balance.red(r).balance!.assignments,
      );
      expect(copy.state.movesUsed, r.state.movesUsed);
    }
  });

  test('tampered group definitions cannot hydrate a physical checkpoint', () {
    final r = run(delayed: true, balanced: true);
    send(r, group(r.state, 0, 1));
    r.compact();
    for (final change in ['remove', 'cost', 'members']) {
      final raw = jsonDecode(jsonEncode(r.snapshot('owner')));
      final groups = raw['checkpoint']['state']['groups'] as List;
      if (change == 'remove') {
        groups.removeAt(0);
      } else if (change == 'cost') {
        raw['checkpoint']['policy']['linked']['cost'][0] = false;
      } else {
        groups.first['members'] = groups.last['members'];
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

  test('partial renewal preserves old groups and forbids active reservation admission', () {
    final r = run(delayed: true, balanced: true);
    for (var i = 0; i < 4; i++) {
      settleOne(r);
    }
    expect(r.state.transfer.yard.remainingCargoCount, 4);
    final g = group(r.state, 2, 1);
    send(r, g);
    expect(r.state.runtime.sequence, 0);
    expect(r.state.futureMoves.pending, hasLength(1));
    future.wait(r);
    expect(r.state.runtime.sequence, 1);
    expect(r.state.runtime.waveRoots, hasLength(2));
    expect(r.state.configuration.linkedCargo!.group(g.id), isNotNull);
    expect(r.state.transfer.yard.remainingCargoCount, 14);
  });

  test(
    'four long profiles preserve ownership and bounds across checkpoints',
    () {
      for (final delayed in [false, true]) {
        for (final balanced in [false, true]) {
          final r = run(delayed: delayed, balanced: balanced, interval: 7);
          var loaded = 0;
          for (var i = 0; i < 24; i++) {
            loaded += settleOne(r);
            final s = r.state;
            final active = s.transfer.fleet.activeShips.fold<int>(
              0,
              (n, sh) => n + sh.loadedCargo.length,
            );
            expect(EndlessStatistics(s).physicalShipped + active, loaded);
            expect(s.runtime.waveRoots.length, lessThanOrEqualTo(2));
            expect(
              s.transfer.yard.physicalIndex!.geometry.placements.length,
              lessThanOrEqualTo(48),
            );
            expect(
              s.configuration.linkedCargo!.groups.every(
                (g) => s.configuration.initialCargoIds.containsAll(g.memberIds),
              ),
              isTrue,
            );
            if (balanced)
              expect(
                s.transfer.fleet.departedShips.every(
                  (sh) => sh.balance!.isBalanced,
                ),
                isTrue,
              );
          }
          expect(r.state.runtime.stage, 1);
          expect(r.state.runtime.archive.waves, greaterThan(0));
          r.compact();
          final copy = balance.restore(
            r,
            jsonDecode(jsonEncode(r.snapshot('owner'))),
          );
          expect(settleOne(copy), settleOne(r));
          expect(
            copy.state.transfer.yard.physicalLayoutData,
            r.state.transfer.yard.physicalLayoutData,
          );
          expect(
            EndlessStatistics(copy.state).physicalShipped,
            EndlessStatistics(r.state).physicalShipped,
          );
        }
      }
    },
  );
}
