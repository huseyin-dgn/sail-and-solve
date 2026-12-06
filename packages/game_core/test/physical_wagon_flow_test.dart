import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'future_move_test.dart' as fm;
import 'game_engine_test.dart' as f;
import 'physical_arena_test.dart' as g;
import 'physical_engine_integration_test.dart' as integration;
import 'undo_checkpoints_test.dart' as rewind;

TrainYard sequential(
  List<PhysicalCargoPlacement> placements,
  List<List<String>> wagons, {
  int limit = 1,
}) => TrainYard(
  physicalIndex: PhysicalObstructionIndex(g.validate(placements)),
  trains: [
    Train.initial(
      id: f.id('train'),
      flowPolicy: WagonFlowPolicy.sequential(activeWagonLimit: limit),
      wagons: [
        for (var i = 0; i < wagons.length; i++)
          Wagon(
            id: f.id('wagon-$i'),
            cargo: wagons[i].map(f.cargo),
            access: [
              for (final p in placements)
                if (wagons[i].contains(p.cargoId.value))
                  WagonCargoAccess(cargoId: p.cargoId, layer: p.layer),
            ],
          ),
      ],
    ),
  ],
);

TrainYard arrivalBoard() => sequential(
  [
    g.box('b', 10, 10, 10, 10),
    g.box('a', 10, 20, 10, 10),
    g.box('c', 10, 30, 10, 10),
    g.box('trigger', 70, 70, 10, 10),
  ],
  [
    ['trigger'],
    ['a', 'b'],
    ['c'],
  ],
  limit: 2,
);

GameState start(TrainYard yard, {CheckpointPolicy? checkpoint}) =>
    integration.active(yard, checkpoint: checkpoint);

GameCommandResult send(GameState s, String name) => fm.send(s, name);
bool access(GameState s, String name) => integration.accessible(s, name);

PhysicalGenerationRecipe recipe({int? limit}) => PhysicalGenerationRecipe(
  seed: 17,
  cargoCount: 6,
  profile: ArenaProfile(
    size: GridSize(width: 300, height: 200),
    layerLimit: 5,
    difficultyKey: 'physical-sequential',
  ),
  shapes: [
    PhysicalGenerationShape(
      size: CargoSize(id: f.id('small'), capacityUnits: 1, weight: 1),
      length: 10,
      width: 10,
    ),
  ],
  colorCount: 1,
  wagonCount: 3,
  maxLayers: 3,
  activeWagonLimit: limit,
);

void main() {
  test(
    'waiting cargo is absent from the physical snapshot and cannot move',
    () {
      final s = start(arrivalBoard());
      final yard = s.transfer.yard;
      expect(yard.activeCargoCount, 3);
      expect(yard.remainingCargoCount, 4);
      expect(yard.physicalAccessFor(f.id('c')), isNull);
      expect(yard.blockingCargoIds(f.id('a')), isEmpty);
      expect(yard.physicalAccessFor(f.id('a'))!.allClear, isFalse);
      expect(
        s.transfer.locate(f.id('c'))!.kind,
        CargoLocationKind.notArrivedWagon,
      );
      expect(access(s, 'c'), isFalse);
      f.unchanged(s, send(s, 'c'));
      expect(yard.physicalLayoutData, isNotNull);
    },
  );

  test(
    'committed arrival adds side blockers and preserves the earlier snapshot',
    () {
      final s = start(arrivalBoard());
      final moved = send(s, 'trigger');
      fm.applied(moved);
      final next = moved.state;
      expect(
        moved.events.where((e) => e.kind == GameEventKind.wagonDeparted).length,
        1,
      );
      expect(
        moved.events
            .where((e) => e.kind == GameEventKind.wagonActivated)
            .length,
        1,
      );
      expect(next.transfer.yard.trains.single.activeWagons.map((w) => w.id), [
        f.id('wagon-1'),
        f.id('wagon-2'),
      ]);
      expect(next.transfer.yard.blockingCargoIds(f.id('a')), [
        f.id('b'),
        f.id('c'),
      ]);
      expect(access(next, 'a'), isFalse);
      expect(access(s, 'a'), isTrue);
      expect(
        next.transfer.yard.physicalIndex,
        same(s.transfer.yard.physicalIndex),
      );
      f.unchanged(next, send(next, 'a'));
      final cleared = send(next, 'c');
      fm.applied(cleared);
      expect(access(cleared.state, 'a'), isTrue);
    },
  );

  test('one active wagon retains full support until it empties', () {
    final s = start(
      sequential(
        [
          g.box('base', 10, 10, 10, 10),
          g.box('top', 10, 10, 10, 10, layer: 1),
          g.box('next', 40, 10, 10, 10),
        ],
        [
          ['base', 'top'],
          ['next'],
        ],
      ),
    );
    f.unchanged(s, send(s, 'base'));
    final top = send(s, 'top');
    fm.applied(top);
    expect(access(top.state, 'base'), isTrue);
    expect(access(top.state, 'next'), isFalse);
    final base = send(top.state, 'base');
    fm.applied(base);
    expect(access(base.state, 'next'), isTrue);
    expect(
      base.state.transfer.yard.trains.single.departedWagons.single.id,
      f.id('wagon-0'),
    );
  });

  test(
    'cross-wagon supports with sequential activation reject before play',
    () {
      final placements = [
        g.box('base', 10, 10, 10, 10),
        g.box('top', 10, 10, 10, 10, layer: 1),
      ];
      for (final limit in [1, 2]) {
        expect(
          () => sequential(placements, [
            ['base'],
            ['top'],
          ], limit: limit),
          throwsArgumentError,
        );
      }
      expect(
        () => sequential(placements, [
          ['top'],
          ['base'],
        ]),
        throwsArgumentError,
      );
    },
  );

  test('empty waiting and empty initial sequential wagons reject', () {
    final placements = [g.box('a', 10, 10, 10, 10)];
    expect(
      () => sequential(placements, [
        ['a'],
        [],
      ]),
      throwsArgumentError,
    );
    expect(
      () => sequential(placements, [
        [],
        ['a'],
      ]),
      throwsArgumentError,
    );
  });

  test('future reservation revalidates newly obstructed cargo atomically', () {
    final s = fm.setup(
      yard: arrivalBoard(),
      ship: f.ship('s', units: 20),
      delays: {'a': 3},
    );
    final scheduled = send(s, 'a');
    fm.applied(scheduled);
    final operation = scheduled.state.futureMoves.pending.single;
    final arrival = send(scheduled.state, 'trigger');
    fm.applied(arrival);
    expect(access(arrival.state, 'a'), isFalse);
    expect(arrival.state.futureMoves.pending.single.id, operation.id);
    final completed = fm.wait(arrival.state, next: true);
    fm.applied(completed);
    final next = completed.state;
    expect(next.futureMoves.pending, isEmpty);
    expect(
      next.futureMoves.operations.single.status,
      PendingTransferStatus.failed,
    );
    expect(next.futureMoves.isLocked(f.id('a')), isFalse);
    expect(next.transfer.locate(f.id('a'))!.address, operation.source);
    expect(next.transfer.cargoIds, s.transfer.cargoIds);
    expect(
      next.futureMoves.cancellationsRemaining,
      s.futureMoves.cancellationsRemaining,
    );
    expect(
      completed.events.where((e) => e.kind == GameEventKind.futureMoveFailed),
      hasLength(1),
    );
  });

  test('removing the new obstruction before due time preserves completion', () {
    final s = fm.setup(
      yard: arrivalBoard(),
      ship: f.ship('s', units: 20),
      delays: {'a': 3},
    );
    final scheduled = send(s, 'a');
    fm.applied(scheduled);
    final arrival = send(scheduled.state, 'trigger');
    fm.applied(arrival);
    final cleared = send(arrival.state, 'c');
    fm.applied(cleared);
    final completed = fm.wait(cleared.state, next: true);
    fm.applied(completed);
    expect(
      completed.state.futureMoves.operations.single.status,
      PendingTransferStatus.completed,
    );
    expect(
      completed.state.transfer.locate(f.id('a'))!.kind,
      CargoLocationKind.activeShip,
    );
    expect(completed.state.transfer.cargoIds, s.transfer.cargoIds);
  });

  test('undo and in-memory checkpoint restore wagon activation and access', () {
    final s = start(arrivalBoard(), checkpoint: rewind.policy());
    final captured = rewind.capture(s);
    expect(captured.isApplied, isTrue);
    final moved = send(captured.state, 'trigger');
    fm.applied(moved);
    final undone = rewind.undo(moved.state);
    expect(undone.isApplied, isTrue);
    expect(undone.state.transfer.yard, same(s.transfer.yard));
    expect(access(undone.state, 'a'), isTrue);
    expect(access(undone.state, 'c'), isFalse);
    final restored = rewind.restore(moved.state, captured.state.checkpoint!);
    expect(restored.isApplied, isTrue);
    expect(restored.state.transfer.yard, same(s.transfer.yard));
    expect(access(restored.state, 'c'), isFalse);
  });

  test('codec round trip keeps waiting, arrival and removal receipts', () {
    final initial = start(arrivalBoard());
    final moved = send(initial, 'trigger');
    fm.applied(moved);
    for (final s in [initial, moved.state]) {
      final yard = s.transfer.yard;
      final restored = const PhysicalLayoutCodec().restoreYard(
        jsonDecode(jsonEncode(yard.physicalLayoutData)),
        trustedTrains: yard.trains,
      );
      expect(restored.physicalLayoutData, yard.physicalLayoutData);
      expect(restored.activeCargoCount, yard.activeCargoCount);
      expect(
        restored.blockingCargoIds(f.id('a')),
        yard.blockingCargoIds(f.id('a')),
      );
      expect(
        restored.physicalAccessFor(f.id('c'))?.isAccessible,
        yard.physicalAccessFor(f.id('c'))?.isAccessible,
      );
      expect(
        restored.sourceOf(f.id('trigger'))!.isRemoved,
        yard.sourceOf(f.id('trigger'))!.isRemoved,
      );
    }
  });

  test(
    'generator opts into nonempty sequential wagons with replayable proof',
    () {
      final r = recipe(limit: 1);
      const generator = PhysicalLevelGenerator();
      final generated = generator.generate(r);
      expect(
        generated.status,
        GenerationStatus.verified,
        reason: generated.detail,
      );
      final level = generated.level!;
      final train = level.yard.trains.single;
      expect(train.wagons, hasLength(3));
      expect(train.activeWagons, hasLength(1));
      expect(train.notArrivedWagons, hasLength(2));
      expect(train.wagons.every((w) => !w.isEmpty), isTrue);
      for (final entry in level.yard.physicalIndex!.geometry.supports.entries) {
        for (final support in entry.value) {
          expect(
            level.yard.sourceOf(support)!.wagon.id,
            level.yard.sourceOf(entry.key)!.wagon.id,
          );
        }
      }
      expect(level.certificate.verify(level.startedState()), isTrue);
      final rebuilt = generator.materialize(
        r,
        level.attempt,
        level.certificate,
      );
      expect(
        gameStateFingerprint(rebuilt.startedState()),
        gameStateFingerprint(level.startedState()),
      );
      final legacy = generator.generate(recipe()).level!;
      expect(legacy.yard.trains.single.flowPolicy.isSequential, isFalse);
      expect(level.certificate.verify(legacy.startedState()), isFalse);
    },
  );

  test('invalid generator active wagon limits reject', () {
    expect(() => recipe(limit: 0), throwsArgumentError);
    expect(() => recipe(limit: 4), throwsArgumentError);
  });
}
