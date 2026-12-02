import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

EntityId id(String value) => EntityId(value);
CargoContainer cargo(String name, String wagon, {int units = 1}) =>
    CargoContainer(
      id: id(name),
      sourceWagonId: id(wagon),
      size: CargoSize(
        id: id('size-$units'),
        capacityUnits: units,
        weight: units * 2,
      ),
      properties: CargoProperties(
        colorId: id('red'),
        categoryId: id('tools'),
        wordId: id('word'),
        featureIds: [id('feature')],
      ),
    );
Wagon wagon(
  String name,
  List<String> names, {
  Map<String, String> blockers = const {},
}) => Wagon(
  id: id(name),
  cargo: names.map((c) => cargo(c, name)),
  access: [
    for (final entry in blockers.entries)
      WagonCargoAccess(cargoId: id(entry.key), blockedBy: [id(entry.value)]),
  ],
);
TrainYard yard(Wagon w) => TrainYard(
  trains: [
    Train(id: id('t'), wagons: [w]),
  ],
);
const access = CargoAccessibility();
const removal = CargoRemoval();
const flow = TrainFlow();
CargoRemovalResult remove(
  TrainYard state,
  String c, {
  String t = 't',
  String w = 'w',
}) => removal.tryRemove(state, trainId: id(t), wagonId: id(w), cargoId: id(c));
List<String> selectable(TrainYard state, {String? t, String? w}) => access
    .accessibleCargo(
      state,
      trainId: t == null ? null : id(t),
      wagonId: w == null ? null : id(w),
    )
    .map((s) => s.cargoId.value)
    .toList();
Matcher dataIssue(WagonDataIssue issue) =>
    throwsA(isA<WagonDataException>().having((e) => e.issue, 'issue', issue));

void main() {
  test('Multiple trains retain their own wagon order and derived source relationships', () {
    final a = Train(
      id: id('z'),
      wagons: [
        wagon('w2', ['b', 'a']),
        wagon('w1', ['c']),
      ],
    );
    final b = Train(
      id: id('a'),
      wagons: [
        wagon('other', ['d']),
      ],
    );
    final state = TrainYard(trains: [a, b]);
    expect(selectable(state), ['b', 'a', 'c', 'd']);
    expect(selectable(state, t: 'z'), ['b', 'a', 'c']);
    expect(selectable(state, w: 'w1'), ['c']);
    expect(state.sourceOf(id('c'))!.train, same(a));
    expect(state.sourceOf(id('c'))!.wagonIndex, 1);
    expect(state.sourceOf(id('c'))!.wagon.id, id('w1'));
    expect(state.activeTrains, [a, b]);
  });

  test('Initial activation is level-defined, with arbitrary counts and empty train support', () {
    for (final limit in [1, 2, 7]) {
      final t = Train.initial(
        id: id('t'),
        flowPolicy: WagonFlowPolicy.sequential(activeWagonLimit: limit),
        wagons: [
          wagon('w1', ['a']),
          wagon('w2', ['b']),
          wagon('w3', ['c']),
        ],
      );
      expect(t.activeWagons.length, limit < 3 ? limit : 3);
      expect(t.notArrivedWagons.length, limit < 3 ? 3 - limit : 0);
      expect(t.departedWagons, isEmpty);
      expect(t.wagons.map((w) => w.id.value), ['w1', 'w2', 'w3']);
    }
    expect(Train.initial(id: id('empty')).wagons, isEmpty);
    expect(TrainYard().remainingCargoCount, 0);
    for (final invalid in [0, -1]) {
      expect(
        () => WagonFlowPolicy.sequential(activeWagonLimit: invalid),
        throwsArgumentError,
      );
    }
  });

  test('Blocked cargo retains its visible properties and reports its direct blocker', () {
    final state = yard(wagon('w', ['a', 'b'], blockers: {'b': 'a'}));
    final result = access.inspect(state, id('b'));
    expect(result.issue, TrainOperationIssue.blocked);
    expect(result.isAccessible, isFalse);
    expect(result.isVisible, isTrue);
    expect(result.isInActiveWagon, isTrue);
    expect(result.blockingCargoIds, [id('a')]);
    expect(result.source!.cargo!.properties.colorId, id('red'));
    expect(result.source!.cargo!.properties.categoryId, id('tools'));
    expect(result.source!.cargo!.properties.wordId, id('word'));
    expect(result.source!.cargo!.properties.featureIds, {id('feature')});
    final rejected = remove(state, 'b');
    expect(rejected.isSuccess, isFalse);
    expect(rejected.yard, same(state));
    expect(rejected.removedCargo, isNull);
    expect(rejected.newlyAccessible, isEmpty);
    expect(rejected.selection.blockingCargoIds, [id('a')]);
  });

  test('A-B-C chain opens only the next direct dependency; independent D is unchanged', () {
    final original = yard(
      wagon('w', ['a', 'b', 'c', 'd'], blockers: {'b': 'a', 'c': 'b'}),
    );
    expect(selectable(original), ['a', 'd']);
    final first = remove(original, 'a');
    expect(first.isSuccess, isTrue);
    expect(first.wagonBecameEmpty, isFalse);
    expect(first.removedCargo!.id, id('a'));
    expect(first.removedCargo!.sourceWagonId, id('w'));
    expect(first.newlyAccessible.map((s) => s.cargoId.value), ['b']);
    expect(selectable(first.yard), ['b', 'd']);
    expect(access.inspect(first.yard, id('c')).blockingCargoIds, [id('b')]);
    final second = remove(first.yard, 'b');
    expect(selectable(second.yard), ['c', 'd']);
    expect(second.newlyAccessible.map((s) => s.cargoId.value), ['c']);
    expect(selectable(original), ['a', 'd']);
    expect(original.remainingCargoCount, 4);
    final unrelated = remove(original, 'd');
    expect(unrelated.newlyAccessible, isEmpty);
    expect(access.inspect(unrelated.yard, id('b')).blockingCargoIds, [id('a')]);
    expect(access.inspect(unrelated.yard, id('c')).blockingCargoIds, [id('b')]);
  });

  test(
    'A single blocker may release several direct children in cargo order',
    () {
      final state = yard(
        wagon('w', ['a', 'c', 'b'], blockers: {'b': 'a', 'c': 'a'}),
      );
      final result = remove(state, 'a');
      expect(result.newlyAccessible.map((s) => s.cargoId.value), ['c', 'b']);
      expect(
        access
            .newlyAccessibleCargo(state, result.yard)
            .map((s) => s.cargoId.value),
        ['c', 'b'],
      );
      expect(() => result.newlyAccessible.clear(), throwsUnsupportedError);
    },
  );

  test(
    'Missing or mismatched sources reject without changing the snapshot',
    () {
      final state = TrainYard(
        trains: [
          Train(
            id: id('t'),
            wagons: [
              wagon('w', ['a']),
            ],
          ),
          Train(
            id: id('other'),
            wagons: [
              wagon('elsewhere', ['b']),
            ],
          ),
        ],
      );
      final results = [
        (remove(state, 'missing'), TrainOperationIssue.cargoNotFound),
        (remove(state, 'a', t: 'missing'), TrainOperationIssue.trainNotFound),
        (remove(state, 'a', w: 'missing'), TrainOperationIssue.wagonNotFound),
        (
          remove(state, 'a', t: 'other'),
          TrainOperationIssue.invalidSourceRelation,
        ),
        (remove(state, 'b'), TrainOperationIssue.invalidSourceRelation),
      ];
      for (final (result, issue) in results) {
        expect(result.issue, issue);
        expect(result.yard, same(state));
        expect(result.removedCargo, isNull);
        expect(result.wagonBecameEmpty, isFalse);
      }
      expect(selectable(state), ['a', 'b']);
    },
  );

  test(
    'Inactive wagon cargo is visible data but never a selectable source',
    () {
      final t = Train.initial(
        id: id('t'),
        wagons: [
          wagon('w', ['a']),
          wagon('later', ['b']),
        ],
        flowPolicy: WagonFlowPolicy.sequential(activeWagonLimit: 1),
      );
      final state = TrainYard(trains: [t]);
      final result = access.inspect(state, id('b'));
      expect(result.issue, TrainOperationIssue.inactiveWagon);
      expect(result.isInActiveWagon, isFalse);
      expect(result.isVisible, isTrue);
      expect(selectable(state), ['a']);
      expect(remove(state, 'b', w: 'later').yard, same(state));
    },
  );

  test(
    'Last removal marks emptiness and a repeated removal has its own reason',
    () {
      final original = yard(wagon('w', ['a']));
      final result = remove(original, 'a');
      expect(result.wagonBecameEmpty, isTrue);
      expect(result.yard.trains.single.wagons.single.isEmpty, isTrue);
      expect(
        result.yard.trains.single.wagons.single.status,
        WagonStatus.active,
      );
      expect(result.yard.sourceOf(id('a'))!.isRemoved, isTrue);
      final repeated = remove(result.yard, 'a');
      expect(repeated.issue, TrainOperationIssue.alreadyRemoved);
      expect(repeated.yard, same(result.yard));
      expect(repeated.removedCargo, isNull);
      expect(repeated.wagonBecameEmpty, isFalse);
      expect(original.trains.single.wagons.single.cargo.single.id, id('a'));
    },
  );

  test('Self, cycles, unknown references and cross-wagon blockers are explicit invalid data', () {
    expect(
      () => wagon('w', ['a'], blockers: {'a': 'a'}),
      dataIssue(WagonDataIssue.selfBlocking),
    );
    for (final blockers in [
      {'a': 'b', 'b': 'a'},
      {'a': 'b', 'b': 'c', 'c': 'a'},
    ]) {
      expect(
        () => wagon('w', ['a', 'b', 'c'], blockers: blockers),
        dataIssue(WagonDataIssue.cyclicBlocking),
      );
    }
    expect(
      () => wagon('w', ['a'], blockers: {'a': 'outside'}),
      dataIssue(WagonDataIssue.unknownReference),
    );
    final other = wagon('other', ['outside']);
    expect(
      () => Train(
        id: id('t'),
        wagons: [
          other,
          wagon('w', ['a'], blockers: {'a': 'outside'}),
        ],
      ),
      dataIssue(WagonDataIssue.unknownReference),
    );
    expect(
      () => WagonCargoAccess(cargoId: id('a'), blockedBy: [id('b'), id('b')]),
      dataIssue(WagonDataIssue.duplicateRelation),
    );
    expect(
      () => WagonCargoAccess(cargoId: id('a'), blockedBy: [id('b'), id('c')]),
      dataIssue(WagonDataIssue.multipleBlockersUnsupported),
    );
    expect(
      () => Wagon(
        id: id('w'),
        cargo: [cargo('a', 'w')],
        access: [
          WagonCargoAccess(cargoId: id('a')),
          WagonCargoAccess(cargoId: id('a')),
        ],
      ),
      dataIssue(WagonDataIssue.duplicateRelation),
    );
  });

  test('Identity and original source consistency span all trains', () {
    final a = Train(
      id: id('t'),
      wagons: [
        wagon('w', ['a']),
      ],
    );
    expect(() => TrainYard(trains: [a, a]), throwsArgumentError);
    expect(
      () => TrainYard(
        trains: [
          a,
          Train(
            id: id('other'),
            wagons: [
              wagon('w', ['b']),
            ],
          ),
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => TrainYard(
        trains: [
          a,
          Train(
            id: id('other'),
            wagons: [
              wagon('other', ['a']),
            ],
          ),
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => Wagon(id: id('wrong'), cargo: [cargo('a', 'origin')]),
      dataIssue(WagonDataIssue.sourceMismatch),
    );
    expect(
      () => Wagon(
        id: id('w'),
        cargo: [cargo('a', 'w')],
        removedCargoIds: [id('a')],
      ),
      dataIssue(WagonDataIssue.invalidLifecycle),
    );
    final changedSize = CargoContainer(
      id: id('b'),
      size: CargoSize(id: id('size-1'), capacityUnits: 7, weight: 2),
      properties: CargoProperties(),
    );
    expect(
      () => TrainYard(
        trains: [
          a,
          Train(
            id: id('other'),
            wagons: [
              Wagon(id: id('elsewhere'), cargo: [changedSize]),
            ],
          ),
        ],
      ),
      throwsArgumentError,
    );
  });

  test('Side-by-side and stacked anchors are data only and remain intact after removal', () {
    final w = Wagon(
      id: id('w'),
      gridSize: GridSize(width: 2, height: 1),
      cargo: [cargo('a', 'w'), cargo('b', 'w'), cargo('c', 'w')],
      access: [
        WagonCargoAccess(
          cargoId: id('a'),
          position: GridPosition(column: 0, row: 0),
          layer: 1,
        ),
        WagonCargoAccess(
          cargoId: id('b'),
          position: GridPosition(column: 0, row: 0),
          blockedBy: [id('a')],
        ),
        WagonCargoAccess(
          cargoId: id('c'),
          position: GridPosition(column: 1, row: 0),
        ),
      ],
    );
    final result = remove(yard(w), 'a');
    expect(
      result.yard.trains.single.wagons.single.accessFor(id('b'))!.position,
      GridPosition(column: 0, row: 0),
    );
    expect(
      result.yard.trains.single.wagons.single.accessFor(id('c'))!.position,
      GridPosition(column: 1, row: 0),
    );
    expect(w.accessFor(id('a'))!.layer, 1);
    expect(
      () => WagonCargoAccess(cargoId: id('a'), layer: -1),
      dataIssue(WagonDataIssue.invalidLayout),
    );
    expect(
      () => Wagon(
        id: id('w'),
        gridSize: GridSize(width: 1, height: 1),
        cargo: [cargo('a', 'w')],
        access: [
          WagonCargoAccess(
            cargoId: id('a'),
            position: GridPosition(column: 1, row: 0),
          ),
        ],
      ),
      dataIssue(WagonDataIssue.invalidLayout),
    );
    expect(
      () => Wagon(
        id: id('w'),
        cargo: [cargo('a', 'w')],
        access: [WagonCargoAccess(cargoId: id('a'), isVisible: false)],
      ),
      dataIssue(WagonDataIssue.hiddenCargoUnsupported),
    );
  });

  test('Sequential flow replaces empty wagons in order and never invents a last successor', () {
    var state = TrainYard(
      trains: [
        Train.initial(
          id: id('t'),
          wagons: [
            wagon('w1', ['a']),
            wagon('w2', ['b']),
            wagon('w3', ['c']),
          ],
          flowPolicy: WagonFlowPolicy.sequential(activeWagonLimit: 1),
        ),
      ],
    );
    final early = flow.advance(state, id('t'));
    expect(early.yard, same(state));
    expect(early.changed, isFalse);
    for (final (c, w, next) in [
      ('a', 'w1', 'w2'),
      ('b', 'w2', 'w3'),
      ('c', 'w3', null),
    ]) {
      state = remove(state, c, w: w).yard;
      final result = flow.advance(state, id('t'));
      expect(result.departedWagonIds, [id(w)]);
      expect(result.activatedWagonIds, next == null ? [] : [id(next)]);
      state = result.yard;
      expect(state.trains.single.wagons.map((w) => w.id.value), [
        'w1',
        'w2',
        'w3',
      ]);
    }
    expect(state.trains.single.departedWagons.length, 3);
    expect(state.trains.single.activeWagons, isEmpty);
    expect(state.trains.single.notArrivedWagons, isEmpty);
    expect(flow.advance(state, id('t')).yard, same(state));
  });

  test('Several active slots refill independently while other trains keep identical snapshots', () {
    final a = Train.initial(
      id: id('t'),
      wagons: [
        wagon('w1', ['a']),
        wagon('w2', ['b']),
        wagon('w3', ['c']),
        wagon('w4', ['d']),
      ],
      flowPolicy: WagonFlowPolicy.sequential(activeWagonLimit: 2),
    );
    final b = Train.initial(
      id: id('other'),
      wagons: [
        wagon('b1', ['e']),
        wagon('b2', ['f']),
      ],
      flowPolicy: WagonFlowPolicy.sequential(activeWagonLimit: 1),
    );
    final original = TrainYard(trains: [a, b]);
    final removed = remove(original, 'b', w: 'w2').yard;
    final result = flow.advance(removed, id('t'));
    expect(result.activatedWagonIds, [id('w3')]);
    expect(result.yard.trains.first.activeWagons.map((w) => w.id.value), [
      'w1',
      'w3',
    ]);
    expect(result.yard.trains.first.notArrivedWagons.map((w) => w.id.value), [
      'w4',
    ]);
    expect(result.yard.trains.last, same(b));
    expect(selectable(result.yard, t: 'other'), ['e']);
    expect(original.trains.first.activeWagons.map((w) => w.id.value), [
      'w1',
      'w2',
    ]);
    expect(
      flow.advance(original, id('missing')).issue,
      TrainOperationIssue.trainNotFound,
    );
  });

  test('All-at-start flow retires empties without generating extra wagons', () {
    final original = TrainYard(
      trains: [
        Train.initial(
          id: id('t'),
          wagons: [
            wagon('w1', ['a']),
            wagon('w2', ['b']),
          ],
        ),
      ],
    );
    expect(original.trains.single.activeWagons.length, 2);
    final result = flow.advance(remove(original, 'a', w: 'w1').yard, id('t'));
    expect(result.departedWagonIds, [id('w1')]);
    expect(result.activatedWagonIds, isEmpty);
    expect(result.yard.trains.single.activeWagons.single.id, id('w2'));
    expect(result.yard.trains.single.wagons.length, 2);
  });

  test('Lifecycle validation prevents inconsistent arrival order and premature departure', () {
    expect(
      () => wagon('w', ['a']).withStatus(WagonStatus.departed),
      dataIssue(WagonDataIssue.invalidLifecycle),
    );
    final waiting = wagon('w1', ['a']).withStatus(WagonStatus.notArrived);
    expect(
      () => Train(id: id('t'), wagons: [waiting]),
      dataIssue(WagonDataIssue.invalidLifecycle),
    );
    expect(
      () => Train(
        id: id('t'),
        wagons: [
          waiting,
          wagon('w2', ['b']),
        ],
        flowPolicy: WagonFlowPolicy.sequential(activeWagonLimit: 1),
      ),
      dataIssue(WagonDataIssue.invalidLifecycle),
    );
    expect(
      () => Train(
        id: id('t'),
        wagons: [
          wagon('w1', ['a']),
          wagon('w2', ['b']),
        ],
        flowPolicy: WagonFlowPolicy.sequential(activeWagonLimit: 1),
      ),
      dataIssue(WagonDataIssue.invalidLifecycle),
    );
    expect(
      () => Train.initial(id: id('t'), wagons: [waiting]),
      dataIssue(WagonDataIssue.invalidLifecycle),
    );
    expect(
      () => Wagon(
        id: id('w'),
        status: WagonStatus.notArrived,
        removedCargoIds: [id('old')],
      ),
      dataIssue(WagonDataIssue.invalidLifecycle),
    );
  });

  test('One bounded flow step activates authored empty wagons without recursive skipping', () {
    final initial = Train.initial(
      id: id('t'),
      wagons: [
        wagon('w1', []),
        wagon('w2', []),
        wagon('w3', ['a']),
      ],
      flowPolicy: WagonFlowPolicy.sequential(activeWagonLimit: 1),
    );
    final first = flow.advance(TrainYard(trains: [initial]), id('t'));
    expect(first.activatedWagonIds, [id('w2')]);
    expect(first.departedWagonIds, [id('w1')]);
    final second = flow.advance(first.yard, id('t'));
    expect(second.activatedWagonIds, [id('w3')]);
  });

  test('Remaining counts and capacity measures distinguish active cargo from future wagons', () {
    final initial = TrainYard(
      trains: [
        Train.initial(
          id: id('t'),
          wagons: [
            Wagon(id: id('w1'), cargo: [cargo('a', 'w1', units: 2)]),
            Wagon(
              id: id('w2'),
              cargo: [cargo('b', 'w2', units: 3), cargo('c', 'w2', units: 4)],
            ),
          ],
          flowPolicy: WagonFlowPolicy.sequential(activeWagonLimit: 1),
        ),
      ],
    );
    expect(initial.remainingCargoCount, 3);
    expect(initial.remainingCapacityUnits, 9);
    expect(initial.activeCargoCount, 1);
    final removed = remove(initial, 'a', w: 'w1');
    expect(removed.yard.remainingCargoCount, 2);
    expect(removed.yard.remainingCapacityUnits, 7);
    expect(removed.yard.activeCargoCount, 0);
    expect(initial.remainingCapacityUnits, 9);
    expect(flow.advance(removed.yard, id('t')).yard.activeCargoCount, 2);
  });

  test(
    'Input collections, query results and flow results stay deeply immutable',
    () {
      final items = [cargo('a', 'w'), cargo('b', 'w')];
      final blockers = [id('a')];
      final declarations = [
        WagonCargoAccess(cargoId: id('b'), blockedBy: blockers),
      ];
      final w = Wagon(id: id('w'), cargo: items, access: declarations);
      final wagons = [w];
      final t = Train(id: id('t'), wagons: wagons);
      final trains = [t];
      final original = TrainYard(trains: trains);
      items.clear();
      blockers.clear();
      declarations.clear();
      wagons.clear();
      trains.clear();
      expect(selectable(original), ['a']);
      expect(() => original.trains.clear(), throwsUnsupportedError);
      expect(() => w.access.clear(), throwsUnsupportedError);
      expect(
        () => access.inspect(original, id('b')).blockingCargoIds.clear(),
        throwsUnsupportedError,
      );
      expect(
        () => access.accessibleCargo(original).clear(),
        throwsUnsupportedError,
      );
      final result = remove(original, 'a');
      expect(
        () => result.yard.trains.single.wagons.single.removedCargoIds.clear(),
        throwsUnsupportedError,
      );
      final finished = remove(result.yard, 'b').yard;
      final advanced = flow.advance(finished, id('t'));
      expect(() => advanced.departedWagonIds.clear(), throwsUnsupportedError);
      expect(selectable(original), ['a']);
      expect(selectable(remove(original, 'a').yard), selectable(result.yard));
    },
  );
}
