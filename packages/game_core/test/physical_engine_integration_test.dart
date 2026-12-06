import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'future_move_test.dart' as fm;
import 'game_engine_test.dart' as f;
import 'linked_cargo_test.dart' as linked;
import 'physical_arena_test.dart' as geometry;
import 'transformation_test.dart' as tx;
import 'undo_checkpoints_test.dart' as rewind;

TrainYard physicalYard(
  List<PhysicalCargoPlacement> placements, {
  List<CargoContainer>? items,
  bool separateWagons = false,
}) {
  final cargo =
      items ?? placements.map((p) => f.cargo(p.cargoId.value)).toList();
  final metadata = [
    for (final p in placements)
      WagonCargoAccess(cargoId: p.cargoId, layer: p.layer),
  ];
  return TrainYard(
    physicalIndex: PhysicalObstructionIndex(geometry.validate(placements)),
    trains: [
      Train.initial(
        id: f.id('train'),
        wagons: separateWagons
            ? [
                for (final item in cargo)
                  Wagon(
                    id: f.id('wagon-${item.id.value}'),
                    cargo: [item],
                    access: metadata.where((a) => a.cargoId == item.id),
                  ),
              ]
            : [Wagon(id: f.id('wagon'), cargo: cargo, access: metadata)],
      ),
    ],
  );
}

List<PhysicalCargoPlacement> row({int x = 10}) => [
  geometry.box('a', x, 10, 10, 10),
  geometry.box('b', x, 20, 10, 10),
  geometry.box('c', x, 30, 10, 10),
];

GameState active(TrainYard yard, {CheckpointPolicy? checkpoint}) =>
    rewind.active(
      f.transfer(trains: yard, a: f.ship('s', units: 20)),
      checkpoints: checkpoint,
    );

bool accessible(GameState s, String id) =>
    s.transfer.locate(f.id(id))!.isAccessible;

GameCommandResult send(GameState s, String id) => fm.send(s, id);

void main() {
  test(
    'both sides reject a real command; one side permits it after removal',
    () {
      final initial = active(physicalYard(row()));
      expect(accessible(initial, 'a'), isTrue);
      expect(accessible(initial, 'b'), isFalse);
      expect(accessible(initial, 'c'), isTrue);
      final yard = initial.transfer.yard;
      expect(yard.blockingCargoIds(f.id('a')), isEmpty);
      expect(yard.physicalAccessFor(f.id('a'))!.allClear, isFalse);
      expect(yard.blockingCargoIds(f.id('b')), [f.id('a'), f.id('c')]);
      expect(
        f.queries.snapshot(initial).blockedCargo.map((s) => s.source!.cargoId),
        [f.id('b')],
      );
      f.unchanged(initial, send(initial, 'b'));
      final moved = send(initial, 'a');
      fm.applied(moved);
      expect(accessible(moved.state, 'b'), isTrue);
      expect(
        moved.state.transfer.yard.physicalAccessFor(f.id('b'))!.allClear,
        isFalse,
      );
      expect(moved.state.transfer.yard.physicalIndex, same(yard.physicalIndex));
      expect(accessible(initial, 'b'), isFalse);
      fm.applied(send(moved.state, 'b'));
    },
  );

  test('cross-wagon overhead protects all supports until actual removal', () {
    final initial = active(
      physicalYard([
        geometry.box('a', 10, 10, 10, 10),
        geometry.box('b', 20, 10, 10, 10),
        geometry.box('top', 10, 10, 20, 10, layer: 1),
      ], separateWagons: true),
    );
    f.unchanged(initial, send(initial, 'a'));
    f.unchanged(initial, send(initial, 'b'));
    final moved = send(initial, 'top');
    fm.applied(moved);
    expect(accessible(moved.state, 'a'), isTrue);
    expect(accessible(moved.state, 'b'), isTrue);
    expect(
      moved.state.transfer.yard.sourceOf(f.id('top'))!.wagon.status,
      WagonStatus.departed,
    );
    expect(moved.state.transfer.yard.physicalAccessFor(f.id('top')), isNull);
  });

  test(
    'undo restores original physical obstructions and immutable geometry',
    () {
      final initial = active(physicalYard(row()));
      final moved = send(initial, 'a');
      fm.applied(moved);
      final undone = rewind.undo(moved.state);
      expect(undone.isApplied, isTrue);
      expect(undone.state.transfer.yard, same(initial.transfer.yard));
      expect(accessible(undone.state, 'b'), isFalse);
    },
  );

  test(
    'checkpoint restores blockers rather than recalculating legacy edges',
    () {
      final initial = active(physicalYard(row()), checkpoint: rewind.policy());
      final captured = rewind.capture(initial);
      expect(captured.isApplied, isTrue);
      final moved = send(captured.state, 'a');
      fm.applied(moved);
      final restored = rewind.restore(moved.state, captured.state.checkpoint!);
      expect(restored.isApplied, isTrue);
      expect(accessible(restored.state, 'b'), isFalse);
      expect(restored.state.transfer.yard, same(initial.transfer.yard));
    },
  );

  test(
    'Future Move reservation does not remove a blocker; completion does',
    () {
      final initial = fm.setup(
        yard: physicalYard(row()),
        ship: f.ship('s', units: 20),
      );
      final scheduled = send(initial, 'a');
      fm.applied(scheduled);
      expect(scheduled.state.futureMoves.pending, hasLength(1));
      expect(accessible(scheduled.state, 'b'), isFalse);
      expect(scheduled.state.transfer.yard, same(initial.transfer.yard));
      final completed = fm.wait(scheduled.state, next: true);
      fm.applied(completed);
      expect(completed.state.futureMoves.pending, isEmpty);
      expect(accessible(completed.state, 'b'), isTrue);
    },
  );

  test('cancellation keeps the physical board unchanged', () {
    final initial = fm.setup(
      yard: physicalYard(row()),
      ship: f.ship('s', units: 20),
    );
    final scheduled = send(initial, 'a');
    fm.applied(scheduled);
    final cancelled = fm.cancel(scheduled.state);
    fm.applied(cancelled);
    expect(cancelled.state.transfer.yard, same(initial.transfer.yard));
    expect(accessible(cancelled.state, 'b'), isFalse);
  });

  test(
    'linked group rejects blocked member, commits whole group once clear',
    () {
      final items = ['a', 'b', 'c'].map(linked.cargo).toList();
      final initial = linked.setup(yard: physicalYard(row(), items: items));
      f.unchanged(initial, linked.send(initial));
      final moved = send(initial, 'c');
      fm.applied(moved);
      final group = linked.send(moved.state);
      linked.applied(group);
      expect(group.state.transfer.yard.remainingCargoCount, 0);
      expect(
        group.state.transfer.yard.physicalIndex,
        same(initial.transfer.yard.physicalIndex),
      );
    },
  );

  test(
    'transformation rejects blocked input and preserves removal receipts',
    () {
      final initial = tx.setup(
        transfer: f.transfer(
          trains: physicalYard(
            row(),
            items: ['a', 'b', 'c'].map(tx.cargo).toList(),
          ),
          a: f.ship('s', units: 20),
        ),
      );
      f.unchanged(initial, tx.transform(initial, 'convert', [f.id('b')]));
      final converted = tx.transform(initial, 'convert', [f.id('a')]);
      tx.applied(converted);
      expect(accessible(converted.state, 'b'), isTrue);
      expect(
        converted.state.transfer.yard.sourceOf(f.id('a'))!.isRemoved,
        isTrue,
      );
      expect(tx.outputs(converted.state), hasLength(1));
      tx.integrity(converted.state);
    },
  );

  test('canonical state binds geometry without changing legacy schema', () {
    final first = active(physicalYard(row()));
    final second = active(physicalYard(row(x: 15)));
    final legacy = active(f.yard([f.cargo('a'), f.cargo('b'), f.cargo('c')]));
    expect(canonicalGameState(first)['physicalLayout'], isNotNull);
    expect(
      canonicalGameState(first)['physicalLayout'],
      isNot(equals(canonicalGameState(second)['physicalLayout'])),
    );
    expect(canonicalGameState(legacy).containsKey('physicalLayout'), isFalse);
    final moved = send(first, 'a');
    fm.applied(moved);
    expect(
      canonicalGameState(moved.state)['physicalLayout'],
      canonicalGameState(first)['physicalLayout'],
    );
  });

  test('physical inventory cannot silently omit a placement or add an ID', () {
    final yard = physicalYard(row());
    expect(
      () => TrainYard(physicalIndex: yard.physicalIndex),
      throwsArgumentError,
    );
    expect(
      () => physicalYard(
        row(),
        items: [f.cargo('a'), f.cargo('b'), f.cargo('x')],
      ),
      throwsArgumentError,
    );
  });

  test('mixed legacy blockers and physical policy rejected', () {
    final yard = physicalYard(row());
    expect(
      () => TrainYard(
        trains: yard.trains,
        physicalIndex: yard.physicalIndex,
        blockers: [ArenaBlocker(cargoId: f.id('a'), blockerId: f.id('b'))],
      ),
      throwsArgumentError,
    );
    expect(
      () => TrainYard(
        physicalIndex: yard.physicalIndex,
        trains: [
          Train.initial(
            id: f.id('train'),
            wagons: [
              Wagon(
                id: f.id('wagon'),
                cargo: ['a', 'b', 'c'].map(f.cargo),
                access: [
                  WagonCargoAccess(cargoId: f.id('b'), blockedBy: [f.id('a')]),
                ],
              ),
            ],
          ),
        ],
      ),
      throwsArgumentError,
    );
  });

  test('wrong physical layer rejected; valid sequential policy accepted', () {
    final yard = physicalYard(row());
    expect(
      () => TrainYard(
        physicalIndex: yard.physicalIndex,
        trains: [
          Train.initial(
            id: f.id('train'),
            wagons: [
              Wagon(
                id: f.id('wagon'),
                cargo: ['a', 'b', 'c'].map(f.cargo),
                access: [WagonCargoAccess(cargoId: f.id('a'), layer: 1)],
              ),
            ],
          ),
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => TrainYard(
        physicalIndex: yard.physicalIndex,
        trains: [
          Train.initial(
            id: f.id('train'),
            wagons: yard.trains.single.wagons,
            flowPolicy: WagonFlowPolicy.sequential(activeWagonLimit: 1),
          ),
        ],
      ),
      returnsNormally,
    );
  });

  test(
    'Endless mode cannot silently activate incomplete physical persistence',
    () {
      final yard = physicalYard(row());
      expect(
        () => f.initial(f.transfer(trains: yard), mode: GameMode.endless),
        throwsArgumentError,
      );
    },
  );
}
