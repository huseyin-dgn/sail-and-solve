import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'consequence_test.dart' as consequence;
import 'future_move_test.dart' as future;
import 'game_engine_test.dart' as f;
import 'linked_cargo_test.dart' as linked;
import 'transformation_test.dart' as t;
import 'undo_checkpoints_test.dart' as undo;

FutureMoveConfiguration delay(Map<String, int> delays) =>
    FutureMoveConfiguration(
      enabled: true,
      delays: {for (final e in delays.entries) t.id(e.key): e.value},
      maxPending: 3,
      cancellationLimit: 2,
      cancellationConsumesMove: true,
      balanceReservationOrder: CargoBalanceReservationOrder.issueSequence,
    );
GameState areaState({List<String> access = const ['a', 'b']}) {
  final base = consequence.setup(a: [], b: []).transfer;
  final transfer = CargoTransferState(
    yard: TrainYard(
      trains: [
        Train.initial(
          id: t.id('train-a'),
          wagons: [
            Wagon(
              id: t.id('wagon-a'),
              cargo: [t.cargo('a'), t.cargo('b'), t.cargo('c')],
            ),
          ],
        ),
        Train.initial(
          id: t.id('train-b'),
          wagons: [
            Wagon(id: t.id('wagon-b'), cargo: [t.cargo('east')]),
          ],
        ),
      ],
    ),
    fleet: base.fleet,
    storage: base.storage,
    consequence: base.consequence,
    remainingRetrievals: base.remainingRetrievals,
  );
  return t.setup(
    transfer: transfer,
    transformation: t.config(areas: access),
  );
}

void main() {
  test('Future locks reject transformation without changing capacity weight or region reservation', () {
    var s = t.setup(future: delay({'a': 2}));
    s = undo.send(s, 'a', ship: 's').state;
    final before = s.futureMoves;
    final r = t.transform(s, 'convert', [t.id('a')]);
    f.unchanged(s, r);
    expect(r.transformationIssue, TransformationIssue.locked);
    expect(r.state.futureMoves, same(before));
    t.integrity(s);
    final cancelled = future.cancel(s);
    t.applied(cancelled);
    final changed = t.transform(cancelled.state, 'convert', [t.id('a')]);
    t.applied(changed);
    t.integrity(changed.state);
  });
  test('Transformation advances existing due operations after its commit without extra moves', () {
    var s = t.setup(future: delay({'loose': 1}));
    s = undo.send(s, 'loose', ship: 's').state;
    final r = t.transform(s, 'merge', ['a', 'b', 'c'].map(t.id).toList());
    t.applied(r);
    t.integrity(r.state);
    expect(r.state.futureMoves.pending, isEmpty);
    expect(
      r.state.transfer.locate(t.id('loose'))!.kind,
      CargoLocationKind.activeShip,
    );
    expect(r.movesConsumed, 1);
    expect(r.turnsAdvanced, 1);
    final kinds = r.events.map((e) => e.kind).toList();
    expect(
      kinds.indexOf(GameEventKind.cargoTransformed),
      lessThan(kinds.indexOf(GameEventKind.futureMoveCompleted)),
    );
    expect(undo.undo(r.state).isApplied, isFalse);
  });
  test('Explicit zero-turn transformation leaves pending deadline and source ownership intact', () {
    final definitions = [
      t.recipe(
        'convert',
        TransformationKind.convert,
        ['small-rule'],
        [t.output(color: 'blue')],
        turn: false,
        move: false,
      ),
    ];
    var s = t.setup(
      future: delay({'loose': 1}),
      transformation: t.config(definitions: definitions),
    );
    s = undo.send(s, 'loose', ship: 's').state;
    final r = t.transform(s, 'convert', [t.id('a')]);
    t.applied(r);
    expect(r.state.turn, s.turn);
    expect(r.state.movesUsed, s.movesUsed);
    expect(r.state.futureMoves.pending, hasLength(1));
    t.integrity(r.state);
  });
  test(
    'Ship/departed sources cannot bypass retrieval or manifest protection',
    () {
      var s = t.setup(
        ship: f.ship('s', units: 1),
        items: [t.cargo('a'), t.cargo('b')],
      );
      s = undo.send(s, 'a', ship: 's').state;
      final r = t.transform(s, 'convert', [t.id('a')]);
      f.unchanged(s, r);
      expect(r.transformationIssue, TransformationIssue.blocked);
      expect(undo.undo(s).isApplied, isFalse);
    },
  );
  test('Active ship transformations remain closed even with rights and matching input', () {
    var s = t.setup();
    s = undo.send(s, 'a', ship: 's').state;
    final r = t.transform(s, 'convert', [t.id('a')]);
    f.unchanged(s, r);
    expect(r.transformationIssue, TransformationIssue.sourceUnsupported);
  });
  test('Explicit depot sources preserve LIFO and normal outputs do not enter storage', () {
    final definitions = [
      t.recipe(
        'convert',
        TransformationKind.convert,
        ['small-rule'],
        [t.output(color: 'blue')],
        sources: {TransformationSource.storage},
      ),
    ];
    final base = f.transfer(
      a: f.ship('s'),
      stored: [t.cargo('bottom'), t.cargo('top')],
    );
    final s = t.setup(
      transfer: base,
      transformation: t.config(definitions: definitions),
    );
    final rejected = t.transform(s, 'convert', [t.id('bottom')]);
    f.unchanged(s, rejected);
    expect(rejected.transformationIssue, TransformationIssue.blocked);
    final r = t.transform(s, 'convert', [t.id('top')]);
    t.applied(r);
    expect(r.state.transfer.storage.top!.id, t.id('bottom'));
    expect(t.outputs(r.state), hasLength(1));
    t.integrity(r.state);
  });
  test('Whole group transformation retires group and preserves every root obligation', () {
    final definitions = [
      t.recipe(
        'merge',
        TransformationKind.merge,
        ['small-rule', 'small-rule', 'small-rule'],
        [t.output(size: t.large)],
        sources: {TransformationSource.activeWagon},
        groups: TransformationGroupPolicy.completeGroupsToIndependent,
      ),
    ];
    final groups = LinkedCargoConfiguration(
      enabled: true,
      groups: [
        linked.group(members: ['a', 'b', 'c']),
      ],
      cost: linked.cost,
    );
    final s = t.setup(
      transformation: t.config(definitions: definitions),
      linked: groups,
    );
    final r = t.transform(s, 'merge', ['a', 'b', 'c'].map(t.id).toList());
    t.applied(r);
    expect(r.transformation!.record.retiredGroupIds, {t.id('g')});
    expect(f.queries.snapshot(r.state).linkedGroups, isEmpty);
    expect(
      r.state.transfer.transformation!.lineage.rootsById[t
          .outputs(r.state)
          .single],
      {t.id('a'), t.id('b'), t.id('c')},
    );
    final loaded = undo.send(
      r.state,
      t.outputs(r.state).single.value,
      ship: 's',
    );
    t.applied(loaded);
    t.integrity(loaded.state);
    final restored = undo.undo(loaded.state);
    t.applied(restored);
    final original = undo.undo(restored.state);
    t.applied(original);
    expect(f.queries.snapshot(original.state).linkedGroups, hasLength(1));
  });
  test(
    'Partial linked input and blocked whole-group merge roll back every owner',
    () {
      final groups = LinkedCargoConfiguration(
        enabled: true,
        groups: [linked.group()],
        cost: linked.cost,
      );
      final s = t.setup(linked: groups);
      final r = t.transform(s, 'convert', [t.id('a')]);
      f.unchanged(s, r);
      expect(r.transformationIssue, TransformationIssue.partialGroup);
    },
  );
  test(
    'Pending whole group cannot transform and never loses its reservation',
    () {
      final definitions = [
        t.recipe(
          'merge',
          TransformationKind.merge,
          ['small-rule', 'small-rule'],
          [t.output()],
          sources: {TransformationSource.activeWagon},
          groups: TransformationGroupPolicy.completeGroupsToIndependent,
        ),
      ];
      final groups = LinkedCargoConfiguration(
        enabled: true,
        groups: [linked.group(delay: 2)],
        cost: linked.cost,
      );
      var s = t.setup(
        linked: groups,
        future: delay({}),
        transformation: t.config(definitions: definitions),
      );
      s = linked.send(s).state;
      final r = t.transform(s, 'merge', ['a', 'b'].map(t.id).toList());
      f.unchanged(s, r);
      expect(r.transformationIssue, TransformationIssue.locked);
      expect(r.state.futureMoves.pending.single.members, hasLength(2));
    },
  );
  for (final area in ['a', 'b']) {
    test(
      'Shared station has independent $area access but one central rights counter',
      () {
        final s = areaState();
        final inputs = [t.id(area == 'a' ? 'a' : 'east')];
        final r = f.engine.execute(
          s,
          t.command(s, 'convert', inputs, area: t.id(area)),
        );
        t.applied(r);
        t.integrity(r.state);
        expect(
          r.state.transfer.transformation!.outputs.single.areaId,
          t.id(area),
        );
        expect(
          r.state.transfer.transformation!.remainingRights[t.id('station')],
          9,
        );
      },
    );
  }
  test(
    'Station cannot combine areas or teleport an output across a connection',
    () {
      var s = areaState();
      final mixed = f.engine.execute(
        s,
        t.command(
          s,
          'merge',
          ['a', 'b', 'east'].map(t.id).toList(),
          area: t.id('a'),
        ),
      );
      f.unchanged(s, mixed);
      expect(mixed.transformationIssue, TransformationIssue.areaAccessDenied);
      s = f.engine
          .execute(s, t.command(s, 'convert', [t.id('a')], area: t.id('a')))
          .state;
      final output = t.outputs(s).single;
      final wrong = consequence.move(
        s,
        output.value,
        CargoDestination.ship(t.id('ship-b')),
        areaId: 'b',
      );
      f.unchanged(s, wrong);
      final missing = f.engine.execute(
        s,
        t.command(s, 'convert', [t.id('east')]),
      );
      f.unchanged(s, missing);
    },
  );
  test(
    'Inaccessible station rejects a valid matching input from the other area',
    () {
      final s = areaState(access: ['a']);
      final r = f.engine.execute(
        s,
        t.command(s, 'convert', [t.id('east')], area: t.id('b')),
      );
      f.unchanged(s, r);
      expect(r.transformationIssue, TransformationIssue.areaAccessDenied);
    },
  );
  test(
    'Transformation is a real continuation when matching offers no ship target',
    () {
      final s = t.setup(
        ship: f.ship('s', rule: 'blue-rule', units: 1),
        items: [t.cargo('a')],
      );
      expect(f.queries.legalMoves(s).transformations, greaterThan(0));
      expect(f.queries.outcome(s).isTerminal, isFalse);
      final transformed = t.transform(s, 'convert', [t.id('a')]);
      t.applied(transformed);
      final shipped = undo.send(
        transformed.state,
        t.outputs(transformed.state).single.value,
        ship: 's',
      );
      t.applied(shipped);
      expect(shipped.state.status, GameSessionStatus.won);
    },
  );
  test('Transfer point input requires explicit recipe source and preserves area/order', () {
    var s = areaState();
    s = consequence.move(s, 'a', consequence.crossing('b'), areaId: 'a').state;
    final rejected = f.engine.execute(
      s,
      t.command(s, 'convert', [t.id('a')], area: t.id('b')),
    );
    f.unchanged(s, rejected);
    expect(rejected.transformationIssue, TransformationIssue.sourceUnsupported);
    final base = s.configuration.initialTransfer;
    final definitions = [
      t.recipe(
        'convert',
        TransformationKind.convert,
        ['small-rule'],
        [t.output()],
        sources: {TransformationSource.transferPoint},
      ),
    ];
    // Construct a fresh level with an authored point owner, not injected lineage.
    final held = ConsequenceCargoState(
      configuration: base.consequence!.configuration,
      cargo: [
        TransferPointCargo(
          cargo: t.cargo('held'),
          pointId: t.id('bridge'),
          areaId: t.id('b'),
        ),
      ],
    );
    final transfer = CargoTransferState(
      yard: base.yard,
      fleet: base.fleet,
      storage: base.storage,
      remainingRetrievals: 2,
      consequence: held,
    );
    final fresh = t.setup(
      transfer: transfer,
      transformation: t.config(definitions: definitions, areas: ['a', 'b']),
    );
    final converted = f.engine.execute(
      fresh,
      t.command(fresh, 'convert', [t.id('held')], area: t.id('b')),
    );
    t.applied(converted);
    expect(converted.state.transfer.consequence!.cargo, isEmpty);
    expect(
      converted.state.transfer.transformation!.outputs.single.areaId,
      t.id('b'),
    );
    t.integrity(converted.state);
  });
}
