import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_advanced_endless_test.dart' as advanced;
import 'physical_balance_endless_test.dart' as helpers;

GameCommand next(GameState s) {
  final actions = enumerateLegalActions(
    s,
    assistance: false,
    rewinds: false,
  ).commands;
  int priority(GameCommand c) {
    if (c is WaitFutureMove && c.untilNext) return 0;
    if (c is TransformCargo) return 1;
    if (c is TransferCargo &&
        c.transfer.source.kind == CargoLocationKind.stationOutput &&
        c.transfer.destination.kind == CargoDestinationKind.ship)
      return 2;
    if (c is TransferCargo &&
        c.transfer.destination.kind == CargoDestinationKind.ship)
      return 3;
    if (c is TransferCargoGroup) return 4;
    if (c is TransferCargo &&
        c.transfer.destination.kind == CargoDestinationKind.areaTransfer &&
        c.transfer.cargoId.value.endsWith('/cross-blue'))
      return 5;
    return 99;
  }

  final legal = actions.where((c) => priority(c) < 99).toList();
  expect(legal, isNotEmpty);
  return legal.reduce((a, b) => priority(a) <= priority(b) ? a : b);
}

EndlessJournal run({int interval = 128, bool holding = true}) => EndlessJournal(
  initialConfiguration: PhysicalAllMechanicsDevelopment.endless(
    checkpointInterval: interval,
    holding: holding,
  ),
  sessionId: EntityId('all-mechanics-run'),
);

void untilPending(EndlessJournal r) {
  for (var i = 0; i < 16 && r.state.futureMoves.pending.isEmpty; i++) {
    advanced.apply(r, next(r.state));
  }
  expect(r.state.futureMoves.pending, hasLength(1));
}

void main() {
  test('all five mechanics required in certified Journey and distinct Endless identity', () {
    for (final holding in [true, false]) {
      final wave = PhysicalAllMechanicsDevelopment.journey(holding: holding);
      final c = wave.configuration, proof = wave.physicalCertificate!;
      expect(c.mode, GameMode.journey);
      expect(c.initialCargoIds, hasLength(8));
      expect(c.initialTransfer.hasCargoBalance, isTrue);
      expect(c.linkedCargo!.groups.single.memberIds, hasLength(3));
      expect(c.futureMove!.maxPending, 1);
      expect(c.consequence!.enabled, isTrue);
      expect(c.transformation!.enabled, isTrue);
      expect(proof.verify(physicalEndlessProofState(c)), isTrue);
      final kinds = proof.steps
          .map((step) => (step['command'] as Map)['kind'])
          .toList();
      expect(kinds, containsAll(['transform', 'group', 'wait', 'transfer']));
      expect(proof.costs['transformationRights'], 3);
      expect(
        proof.steps.any(
          (s) =>
              (s['command'] as Map)['target'] is Map &&
              ((s['command'] as Map)['target'] as Map)['kind'] ==
                  'areaTransfer',
        ),
        isTrue,
      );
    }
    final old = PhysicalAdvancedEndlessDevelopment.configuration();
    final combined = PhysicalAllMechanicsDevelopment.endless();
    expect(combined.endless!.provider.id, isNot(old.endless!.provider.id));
    expect(old.initialCargoIds, hasLength(5));
    expect(combined.initialCargoIds, hasLength(8));
  });

  test(
    'delayed group with balance reservation restores and completes atomically',
    () {
      final r = run();
      untilPending(r);
      final op = r.state.futureMoves.pending.single;
      expect(op.members, hasLength(3));
      expect(op.members.map((m) => m.balanceReservation!.sequence), [1, 2, 3]);
      final raw1 = jsonDecode(jsonEncode(r.snapshot('owner')));
      final copy1 = helpers.restore(r, raw1);
      r.compact();
      final raw2 = jsonDecode(jsonEncode(r.snapshot('owner')));
      expect(raw2['schema'], 2);
      final copy2 = helpers.restore(r, raw2);
      for (final journal in [r, copy1, copy2]) {
        expect(
          journal.state.futureMoves.pending.single.members.map(
            (m) => m.cargoId,
          ),
          op.members.map((m) => m.cargoId),
        );
        advanced.apply(
          journal,
          WaitFutureMove(
            sessionId: journal.state.sessionId,
            expectedVersion: journal.state.version,
            untilNext: true,
          ),
        );
        expect(journal.state.futureMoves.pending, isEmpty);
        final gold = journal.state.transfer.fleet.shipById(op.shipId)!;
        expect(gold.balance!.isBalanced, isTrue);
        expect(gold.loadedCargo, hasLength(4));
        expect(
          journal.state.transfer.fleet.statusOf(gold.id),
          ShipLifecycle.departed,
        );
      }
    },
  );

  test('group first produces a real unbalanced full ship rather than fake departure', () {
    final r = run();
    final group = enumerateLegalActions(
      r.state,
      assistance: false,
      rewinds: false,
    ).commands.whereType<TransferCargoGroup>().single;
    advanced.apply(r, group);
    final op = r.state.futureMoves.pending.single;
    advanced.apply(
      r,
      WaitFutureMove(
        sessionId: r.state.sessionId,
        expectedVersion: r.state.version,
        untilNext: true,
      ),
    );
    final convert =
        enumerateLegalActions(r.state, assistance: false, rewinds: false)
            .commands
            .whereType<TransformCargo>()
            .firstWhere((c) => c.recipeId == advanced.stable('convert'));
    advanced.apply(r, convert);
    final output = r.state.transfer.transformation!.outputs.single;
    advanced.apply(
      r,
      TransferCargo(
        sessionId: r.state.sessionId,
        expectedVersion: r.state.version,
        transfer: CargoTransferCommand(
          cargoId: output.cargo.id,
          source: r.state.transfer.locate(output.cargo.id)!.address,
          destination: CargoDestination.ship(op.shipId),
          areaId: advanced.stable('area-b'),
        ),
      ),
    );
    final ship = r.state.transfer.fleet.shipById(op.shipId)!;
    expect(ship.capacityTargetReached, isTrue);
    expect(ship.balance!.isBalanced, isFalse);
    expect(r.state.transfer.fleet.statusOf(ship.id), ShipLifecycle.active);
    expect(r.state.runtime.sequence, 0);
    r.compact();
    expect(r.lastCompactionError, isNull);
  });

  test('three settled waves retain operation sequence, lineage, three docks and checkpoint', () {
    for (final holding in [true, false]) {
      final r = run(interval: 4, holding: holding);
      final docks = r.state.transfer.fleet.loadingPoints
          .map((p) => p.id)
          .toList();
      var guard = 0;
      while (r.state.runtime.sequence < 3 && guard++ < 60) {
        advanced.apply(r, next(r.state));
        expect(r.state.runtime.waveRoots, hasLength(1));
        expect(
          r.state.transfer.yard.physicalIndex!.geometry.placements,
          hasLength(8),
        );
        expect(r.state.transfer.fleet.loadingPoints.map((p) => p.id), docks);
      }
      expect(r.state.runtime.sequence, 3);
      expect(r.state.runtime.archive.waves, 3);
      expect(EndlessStatistics(r.state).completedGoals, 24);
      expect(EndlessStatistics(r.state).physicalShipped, 24);
      expect(r.state.futureMoves.nextSequence, 3);
      expect(r.state.futureMoves.operations, isEmpty);
      expect(r.state.transfer.transformation!.lineage.archivedRecords, 9);
      r.compact();
      final copy = helpers.restore(
        r,
        jsonDecode(jsonEncode(r.snapshot('owner'))),
      );
      advanced.apply(r, next(r.state));
      advanced.apply(copy, next(copy.state));
      expect(
        copy.state.transfer.yard.physicalLayoutData,
        r.state.transfer.yard.physicalLayoutData,
      );
      expect(copy.state.movesUsed, r.state.movesUsed);
    }
  });

  test(
    'combined checkpoint rejects altered future policy or group membership',
    () {
      final r = run();
      untilPending(r);
      r.compact();
      for (final mode in ['delay', 'member']) {
        final raw = jsonDecode(jsonEncode(r.snapshot('owner')));
        if (mode == 'delay') {
          final delays = raw['checkpoint']['policy']['future']['delays'] as Map;
          delays[delays.keys.first] = 1;
        } else {
          final members =
              raw['checkpoint']['state']['groups'][0]['members'] as List;
          members.removeLast();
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
    },
  );
}
