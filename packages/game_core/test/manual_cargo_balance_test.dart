import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'consequence_test.dart' as areas;
import 'endless_compaction_test.dart' show NoContent;
import 'game_engine_test.dart' as f;
import 'linked_cargo_test.dart' as linked;
import 'undo_checkpoints_test.dart' as undo;

const engine = GameEngine();
final policy = CargoBalanceConfiguration(
  loadingOrder: CargoRegion.values,
  frontRearTolerance: 0,
  leftRightTolerance: 0,
  vacancyPolicy: CargoBalanceVacancyPolicy.continueSequence,
  manualPlacement: true,
);
Ship vessel(String id, {int units = 6}) =>
    f.ship(id, units: units).withCargoBalance(policy);
GameConfiguration configuration({bool delayed = false}) => GameConfiguration(
  id: f.id('manual-test'),
  mode: GameMode.journey,
  initialTransfer: f.transfer(
    items: [f.cargo('x'), f.cargo('y'), f.cargo('z')],
    a: vessel('s'),
    b: f.ship('other', rule: 'blue-rule'),
    waiting: [
      for (var i = 0; i < 3; i++) f.ship('queue-$i', rule: 'blue-rule'),
    ],
  ),
  matchingCatalog: f.catalog(),
  groups: f.independent,
  futureMove: delayed
      ? FutureMoveConfiguration(
          enabled: true,
          delays: {f.id('y'): 2},
          maxPending: 2,
          cancellationLimit: 1,
          cancellationConsumesMove: true,
          balanceReservationOrder: CargoBalanceReservationOrder.issueSequence,
        )
      : null,
);
GameState start({bool delayed = false}) => f.start(
  GameState.initial(
    sessionId: f.id('manual'),
    configuration: configuration(delayed: delayed),
  ),
);
TransferCargo command(
  GameState s,
  String cargo,
  CargoRegion? region, {
  String ship = 's',
  EntityId? area,
  CargoDestination? target,
}) => TransferCargo(
  sessionId: s.sessionId,
  expectedVersion: s.version,
  transfer: CargoTransferCommand(
    cargoId: f.id(cargo),
    source: s.transfer.locate(f.id(cargo))!.address,
    destination: target ?? CargoDestination.ship(f.id(ship)),
    areaId: area,
    balanceRegion: region,
  ),
);
GameState apply(GameState s, GameCommand cmd) {
  final r = engine.execute(s, cmd);
  expect(r.isApplied, isTrue, reason: '${r.issue}/${r.transfer?.issue}');
  return r.state;
}

CargoBalanceState balance(GameState s, [String ship = 's']) =>
    s.transfer.fleet.shipById(f.id(ship))!.balance!;

void main() {
  test(
    'manual ship rejects missing choice and loads exactly the selected region',
    () {
      var s = start();
      final selection = const GameQueries().selectCargo(s, f.id('x'));
      expect(selection.targets.single.balanceRegions, CargoRegion.values);
      f.unchanged(s, engine.execute(s, command(s, 'x', null)));
      s = apply(s, command(s, 'x', CargoRegion.rearLeft));
      expect(balance(s).assignments[f.id('x')], CargoRegion.rearLeft);
      expect(balance(s).left, 1);
      expect(balance(s).rear, 1);
      s = apply(s, command(s, 'y', CargoRegion.frontRight));
      expect(balance(s).isBalanced, isTrue);
      expect(balance(s).assignments[f.id('x')], CargoRegion.rearLeft);
      s = apply(
        s,
        command(
          s,
          'x',
          null,
          target: CargoDestination.storage(f.id('storage')),
        ),
      );
      expect(balance(s).assignments, {f.id('y'): CargoRegion.frontRight});
      expect(s.transfer.storage.top!.id, f.id('x'));
      s = apply(s, command(s, 'x', CargoRegion.rearLeft));
      expect(balance(s).isBalanced, isTrue);
      expect(balance(s).loadingSequences[f.id('x')], 2);
    },
  );

  test('actual departure uses chosen regions, not the automatic cycle', () {
    GameState run(CargoRegion second) {
      var s = undo.active(
        f.transfer(
          items: [f.cargo('x'), f.cargo('y')],
          a: vessel('s', units: 2),
        ),
      );
      s = apply(s, command(s, 'x', CargoRegion.rearLeft));
      return apply(s, command(s, 'y', second));
    }

    final balanced = run(CargoRegion.frontRight);
    expect(balanced.transfer.fleet.statusOf(f.id('s')), ShipLifecycle.departed);
    final unbalanced = run(CargoRegion.rearLeft);
    expect(unbalanced.transfer.fleet.statusOf(f.id('s')), ShipLifecycle.active);
    expect(balance(unbalanced).isBalanced, isFalse);
  });

  test('preview and solver enumerate real regions; commands round trip without altering legacy shape', () {
    final s = start();
    final targets = {f.id('x'): f.id('s')};
    final preview = const GameQueries().previewBalance(
      s,
      targets,
      balanceRegions: {f.id('x'): CargoRegion.rearRight},
    );
    expect(preview[f.id('s')]!.regionWeights[CargoRegion.rearRight], 1);
    expect(balance(s).right, 0);
    expect(const GameQueries().previewBalance(s, targets), isEmpty);
    final choices = enumerateLegalActions(s, assistance: false, rewinds: false)
        .commands
        .whereType<TransferCargo>()
        .where((c) => c.transfer.cargoId == f.id('x'))
        .toList();
    expect(
      choices.map((c) => c.transfer.balanceRegion).toSet(),
      CargoRegion.values.toSet(),
    );
    final raw = encodeGameCommand(command(s, 'x', CargoRegion.rearRight));
    expect(encodeGameCommand(decodeGameCommand(raw, s)), raw);
    final legacy = encodeGameCommand(command(s, 'x', null));
    expect(legacy.containsKey('balanceRegion'), isFalse);
  });

  test('Future Move preserves selected region at completion and releases cancellation', () {
    var s = start(delayed: true);
    s = apply(s, command(s, 'y', CargoRegion.rearRight));
    final pending = s.futureMoves.pending.single;
    expect(pending.balanceReservation!.region, CargoRegion.rearRight);
    expect(balance(s).assignments, isEmpty);
    expect(
      s.futureMoves
          .projectedBalance(s.transfer.fleet.shipById(f.id('s'))!)!
          .right,
      1,
    );
    s = apply(
      s,
      CancelFutureMove(
        sessionId: s.sessionId,
        expectedVersion: s.version,
        operationId: pending.id,
      ),
    );
    expect(s.futureMoves.pending, isEmpty);
    expect(s.futureMoves.cancellationsRemaining, 0);
    s = apply(s, command(s, 'y', CargoRegion.frontRight));
    expect(s.futureMoves.pending.single.balanceReservation!.sequence, 1);
    s = apply(
      s,
      WaitFutureMove(
        sessionId: s.sessionId,
        expectedVersion: s.version,
        untilNext: true,
      ),
    );
    expect(s.futureMoves.pending, isEmpty);
    expect(balance(s).assignments[f.id('y')], CargoRegion.frontRight);
  });

  test(
    'linked delayed group requires every member choice and commits atomically',
    () {
      var s = linked.setup(
        ship: vessel('s'),
        future: FutureMoveConfiguration(
          enabled: true,
          delays: {f.id('a'): 2, f.id('b'): 2},
          maxPending: 2,
          cancellationLimit: 1,
          cancellationConsumesMove: true,
          balanceReservationOrder: CargoBalanceReservationOrder.issueSequence,
        ),
      );
      final options = const GameQueries().linkedGroup(s, f.id('g'));
      TransferCargoGroup group(Map<EntityId, CargoRegion> regions) =>
          TransferCargoGroup(
            sessionId: s.sessionId,
            expectedVersion: s.version,
            transfer: LinkedCargoTransferCommand(
              groupId: f.id('g'),
              sources: options.sources,
              assignments: options.distributions.single.assignments,
              balanceRegions: regions,
            ),
          );
      f.unchanged(
        s,
        engine.execute(s, group({f.id('a'): CargoRegion.rearLeft})),
      );
      final cmd = group({
        f.id('a'): CargoRegion.rearLeft,
        f.id('b'): CargoRegion.frontRight,
      });
      expect(
        encodeGameCommand(decodeGameCommand(encodeGameCommand(cmd), s)),
        encodeGameCommand(cmd),
      );
      s = apply(s, cmd);
      expect(
        s.futureMoves.pending.single.members
            .map((m) => m.balanceReservation!.region)
            .toSet(),
        {CargoRegion.rearLeft, CargoRegion.frontRight},
      );
      s = apply(
        s,
        WaitFutureMove(
          sessionId: s.sessionId,
          expectedVersion: s.version,
          untilNext: true,
        ),
      );
      expect(balance(s).assignments, {
        f.id('a'): CargoRegion.rearLeft,
        f.id('b'): CargoRegion.frontRight,
      });
      expect(balance(s).isBalanced, isTrue);
    },
  );

  test(
    'direct area route remains discoverable and requires a manual choice',
    () {
      final s = areas.setup(
        policy: AreaTransferPolicy.direct,
        shipB: f.ship('ship-b', rule: 'blue-rule').withCargoBalance(policy),
      );
      final target = areas.crossing('b', ship: 'ship-b');
      final option = const GameQueries().selectCargo(
        s,
        f.id('blue-a'),
        areaId: f.id('a'),
      );
      expect(
        option.areaTargets.any(
          (t) => t.destination.directShipId == f.id('ship-b'),
        ),
        isTrue,
      );
      f.unchanged(
        s,
        engine.execute(
          s,
          command(s, 'blue-a', null, area: f.id('a'), target: target),
        ),
      );
      final preview = const GameQueries().previewBalance(
        s,
        {f.id('blue-a'): f.id('ship-b')},
        areaId: f.id('a'),
        balanceRegions: {f.id('blue-a'): CargoRegion.rearRight},
        directDestination: target,
      );
      expect(
        preview[f.id('ship-b')]!.regionWeights[CargoRegion.rearRight],
        s.transfer.locate(f.id('blue-a'))!.cargo.weight,
      );
      expect(balance(s, 'ship-b').assignments, isEmpty);
      final loaded = apply(
        s,
        command(
          s,
          'blue-a',
          CargoRegion.rearRight,
          area: f.id('a'),
          target: target,
        ),
      );
      expect(
        balance(loaded, 'ship-b').assignments[f.id('blue-a')],
        CargoRegion.rearRight,
      );
    },
  );

  test('manual region and pending reservation survive replay and materialized checkpoint', () {
    final base = configuration(delayed: true);
    final transfer = base.initialTransfer;
    final placements = [
      for (final (index, cargo) in ['x', 'y', 'z'].indexed)
        EndlessPlacement(
          cargoId: f.id(cargo),
          column: 10 + index * 30,
          row: 10,
          layer: 0,
          width: 20,
          length: 20,
        ),
    ];
    final initial = GameConfiguration(
      id: base.id,
      mode: GameMode.journey,
      arenaProfile: ArenaProfile(
        size: GridSize(width: 120, height: 60),
        layerLimit: 1,
        difficultyKey: 'manual-balance-test',
      ),
      initialTransfer: CargoTransferState(
        yard: f.yard(
          [for (final p in placements) f.cargo(p.cargoId.value)],
          access: [
            for (final p in placements)
              WagonCargoAccess(
                cargoId: p.cargoId,
                position: GridPosition(column: p.column, row: p.row),
                layer: p.layer,
              ),
          ],
        ),
        fleet: ShipFleet(
          loadingPoints: [
            for (final point in transfer.fleet.loadingPoints)
              if (point.ship == null)
                LoadingPoint(
                  id: point.id,
                  ship: f.ship('third', rule: 'blue-rule'),
                )
              else
                point,
          ],
          queue: transfer.fleet.queue,
        ),
        storage: transfer.storage,
        remainingRetrievals: transfer.remainingRetrievals,
      ),
      matchingCatalog: base.matching.catalog,
      groups: base.groups,
      futureMove: base.futureMove,
    );
    final config = EndlessDevelopment.configuration(
      initial: initial,
      placements: placements,
      provider: const NoContent(),
    );
    final journal = EndlessJournal(
      initialConfiguration: config,
      sessionId: f.id('run'),
    );
    expect(
      journal
          .execute(command(journal.state, 'x', CargoRegion.rearLeft))
          .isApplied,
      isTrue,
    );
    expect(
      journal
          .execute(command(journal.state, 'y', CargoRegion.frontRight))
          .isApplied,
      isTrue,
    );
    for (final compact in [false, true]) {
      if (compact) journal.compact();
      final raw = jsonDecode(jsonEncode(journal.snapshot('owner')));
      expect(raw['schema'], compact ? 2 : 1);
      final copy = EndlessJournal.restore(
        raw,
        configuration: config,
        owner: 'owner',
        resumedSessionId: f.id('resume-$compact'),
      );
      expect(balance(copy.state).configuration.manualPlacement, isTrue);
      expect(balance(copy.state).assignments[f.id('x')], CargoRegion.rearLeft);
      expect(
        copy.state.futureMoves.pending.single.balanceReservation!.region,
        CargoRegion.frontRight,
      );
      expect(
        copy
            .execute(
              ResumeGame(
                sessionId: copy.state.sessionId,
                expectedVersion: copy.state.version,
              ),
            )
            .isApplied,
        isTrue,
      );
      expect(
        copy
            .execute(
              WaitFutureMove(
                sessionId: copy.state.sessionId,
                expectedVersion: copy.state.version,
                untilNext: true,
              ),
            )
            .isApplied,
        isTrue,
      );
      expect(balance(copy.state).isBalanced, isTrue);
    }
  });
}
