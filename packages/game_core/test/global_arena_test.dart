import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'consequence_test.dart' as c;
import 'game_engine_test.dart' as f;
import 'linked_cargo_test.dart' as g;
import 'transformation_test.dart' as t;

TrainYard yard({Iterable<ArenaBlocker>? edges, bool reverse = false}) {
  final wagons = [
    for (final (name, layer) in [('a', 0), ('b', 1), ('c', 1), ('d', 0)])
      Wagon(
        id: f.id('wagon-$name'),
        cargo: [f.cargo(name)],
        access: [WagonCargoAccess(cargoId: f.id(name), layer: layer)],
      ),
  ];
  return TrainYard(
    trains: [
      Train.initial(
        id: f.id('train'),
        wagons: reverse ? wagons.reversed : wagons,
      ),
    ],
    blockers:
        edges ??
        [
          ArenaBlocker(cargoId: f.id('a'), blockerId: f.id('b')),
          ArenaBlocker(cargoId: f.id('a'), blockerId: f.id('c')),
          ArenaBlocker(cargoId: f.id('d'), blockerId: f.id('c')),
        ],
  );
}

GameState initial({FutureMoveConfiguration? future}) => f.start(
  GameState.initial(
    sessionId: f.id('global-session'),
    configuration: GameConfiguration(
      id: f.id('global-level'),
      mode: GameMode.journey,
      initialTransfer: f.transfer(trains: yard(), a: f.ship('ship', units: 20)),
      matchingCatalog: f.catalog(),
      groups: f.independent,
      undoLimit: 3,
      checkpointPolicy: CheckpointPolicy(
        restoreLimit: 2,
        authorize: (_, _, moves) => moves,
      ),
      futureMove: future,
    ),
  ),
);
GameCommandResult send(GameState s, String cargo) => f.engine.execute(
  s,
  f.move(s, cargo, CargoDestination.ship(f.id('ship')), version: s.version),
);
void main() {
  test('atomic linked group waits for an external wagon blocker', () {
    final y = TrainYard(
      trains: [
        Train.initial(
          id: f.id('train'),
          wagons: [
            Wagon(id: f.id('lower'), cargo: [g.cargo('a')]),
            Wagon(
              id: f.id('upper'),
              cargo: [g.cargo('b'), g.cargo('c')],
              access: [
                for (final name in ['b', 'c'])
                  WagonCargoAccess(cargoId: f.id(name), layer: 1),
              ],
            ),
            Wagon(
              id: f.id('top'),
              cargo: [g.cargo('d')],
              access: [WagonCargoAccess(cargoId: f.id('d'), layer: 2)],
            ),
          ],
        ),
      ],
      blockers: [
        ArenaBlocker(cargoId: f.id('a'), blockerId: f.id('b')),
        ArenaBlocker(cargoId: f.id('a'), blockerId: f.id('c')),
        ArenaBlocker(cargoId: f.id('b'), blockerId: f.id('d')),
      ],
    );
    final s = f.start(
      GameState.initial(
        sessionId: f.id('group-session'),
        configuration: GameConfiguration(
          id: f.id('group-global'),
          mode: GameMode.journey,
          initialTransfer: f.transfer(trains: y, a: f.ship('ship', units: 20)),
          matchingCatalog: MatchingCatalog(
            colorIds: [f.id('red')],
            categoryIds: [f.id('tools')],
            sizeIds: [f.id('size-1-1')],
            conditions: [
              MatchCondition(
                id: f.id('red-rule'),
                expression: ColorMatch(f.id('red')),
              ),
            ],
          ),
          linkedCargo: LinkedCargoConfiguration(
            enabled: true,
            cost: g.cost,
            groups: [
              g.group(wagon: 'upper', members: ['b', 'c']),
            ],
          ),
          groups: f.independent,
        ),
      ),
    );
    expect(f.queries.linkedGroup(s, f.id('g')).canMove, isFalse);
    expect(f.queries.legalMoves(s).linkedGroups, 0);
    final cleared = send(s, 'd').state;
    final options = f.queries.linkedGroup(cleared, f.id('g'));
    expect(options.canMove, isTrue);
    final result = f.engine.execute(
      cleared,
      TransferCargoGroup(
        sessionId: cleared.sessionId,
        expectedVersion: cleared.version,
        transfer: LinkedCargoTransferCommand(
          groupId: f.id('g'),
          sources: options.sources,
          assignments: options.distributions.first.assignments,
        ),
      ),
    );
    expect(result.isApplied, isTrue);
    expect(result.movesConsumed, 1);
    expect(result.state.transfer.locate(f.id('a'))!.isAccessible, isTrue);
    expect(s.transfer.locate(f.id('a'))!.isAccessible, isFalse);
    expect(result.state.transfer.cargoIds, s.transfer.cargoIds);
  });
  test('physical edges across Consequence areas are rejected', () {
    final y = TrainYard(
      trains: [
        Train.initial(
          id: f.id('train-a'),
          wagons: [
            Wagon(id: f.id('a'), cargo: [f.cargo('a')]),
          ],
        ),
        Train.initial(
          id: f.id('train-b'),
          wagons: [
            Wagon(
              id: f.id('b'),
              cargo: [f.cargo('b')],
              access: [WagonCargoAccess(cargoId: f.id('b'), layer: 1)],
            ),
          ],
        ),
      ],
      blockers: [ArenaBlocker(cargoId: f.id('a'), blockerId: f.id('b'))],
    );
    final transfer = f.transfer(trains: y);
    expect(
      () => CargoTransferState(
        yard: y,
        fleet: transfer.fleet,
        storage: TemporaryStorage(id: f.id('storage-a'), capacity: 3),
        remainingRetrievals: 0,
        consequence: ConsequenceCargoState(
          configuration: ConsequenceConfiguration(
            enabled: true,
            storagePolicy: ConsequenceStoragePolicy.shared,
            areas: [c.area('a'), c.area('b')],
            transferPoints: [c.point()],
          ),
        ),
      ),
      throwsArgumentError,
    );
  });
  test('a pending Future Move remains a blocker until its real completion', () {
    final s = initial(
      future: FutureMoveConfiguration(
        enabled: true,
        delays: {f.id('c'): 2},
        maxPending: 1,
        cancellationLimit: 1,
        cancellationConsumesMove: false,
      ),
    );
    final pending = send(s, 'c').state;
    expect(pending.futureMoves.isLocked(f.id('c')), isTrue);
    expect(pending.transfer.locate(f.id('d'))!.isAccessible, isFalse);
    final completed = f.engine.execute(
      pending,
      WaitFutureMove(
        sessionId: pending.sessionId,
        expectedVersion: pending.version,
        untilNext: true,
      ),
    );
    expect(completed.isApplied, isTrue);
    expect(completed.state.transfer.locate(f.id('d'))!.isAccessible, isTrue);
    expect(completed.state.transfer.locate(f.id('a'))!.blockingCargoIds, [
      f.id('b'),
    ]);
  });
  test('waiting wagon cannot invisibly block; arrival activates only co-present links', () {
    final y = TrainYard(
      trains: [
        Train.initial(
          id: f.id('queue'),
          flowPolicy: WagonFlowPolicy.sequential(activeWagonLimit: 1),
          wagons: [
            Wagon(id: f.id('empty')),
            Wagon(
              id: f.id('waiting'),
              cargo: [f.cargo('upper')],
              access: [WagonCargoAccess(cargoId: f.id('upper'), layer: 1)],
            ),
          ],
        ),
        Train.initial(
          id: f.id('other'),
          wagons: [
            Wagon(id: f.id('lower'), cargo: [f.cargo('lower')]),
          ],
        ),
      ],
      blockers: [
        ArenaBlocker(cargoId: f.id('lower'), blockerId: f.id('upper')),
      ],
    );
    expect(
      const CargoAccessibility().inspect(y, f.id('lower')).isAccessible,
      isTrue,
    );
    final arrived = const TrainFlow().advance(y, f.id('queue'));
    expect(arrived.activatedWagonIds, [f.id('waiting')]);
    expect(
      const CargoAccessibility()
          .inspect(arrived.yard, f.id('lower'))
          .isAccessible,
      isFalse,
    );
    expect(
      const CargoAccessibility().inspect(y, f.id('lower')).isAccessible,
      isTrue,
    );
  });
  test('consumed transformation blocker releases other wagons and output stays in station bay', () {
    final y = TrainYard(
      trains: [
        Train.initial(
          id: f.id('train'),
          wagons: [
            Wagon(id: f.id('bottom'), cargo: [t.cargo('bottom')]),
            Wagon(
              id: f.id('upper'),
              cargo: [t.cargo('upper')],
              access: [WagonCargoAccess(cargoId: f.id('upper'), layer: 1)],
            ),
          ],
        ),
      ],
      blockers: [
        ArenaBlocker(cargoId: f.id('bottom'), blockerId: f.id('upper')),
      ],
    );
    final s = t.setup(
      transfer: f.transfer(trains: y, a: f.ship('s', units: 12)),
    );
    expect(s.transfer.locate(f.id('bottom'))!.isAccessible, isFalse);
    final result = t.transform(s, 'convert', [f.id('upper')]);
    t.applied(result);
    expect(result.state.transfer.locate(f.id('bottom'))!.isAccessible, isTrue);
    expect(
      result.state.transfer.yard.blockingCargoIds(f.id('bottom')),
      isEmpty,
    );
    expect(
      result.state.transfer.locate(t.outputs(result.state).single)!.kind,
      CargoLocationKind.stationOutput,
    );
    t.integrity(result.state);
  });
  test(
    'cross-wagon multiple/shared blockers, commands, queries and snapshots',
    () {
      final s = initial();
      expect(f.queries.legalMoves(s).wagonToShip, 2);
      f.unchanged(s, send(s, 'a'));
      final b = send(s, 'b');
      expect(b.isApplied, isTrue);
      expect(b.state.transfer.locate(f.id('a'))!.blockingCargoIds, [f.id('c')]);
      expect(b.state.transfer.locate(f.id('a'))!.isAccessible, isFalse);
      final c = send(b.state, 'c');
      expect(c.isApplied, isTrue);
      expect(c.transfer!.newlyAccessible.map((s) => s.cargoId).toSet(), {
        f.id('a'),
        f.id('d'),
      });
      expect(s.transfer.yard.blockingCargoIds(f.id('a')), [
        f.id('b'),
        f.id('c'),
      ]);
      expect(c.state.transfer.yard.sourceOf(f.id('a'))!.cargo, isNotNull);
      expect(
        c.state.transfer.yard.sourceOf(f.id('b'))!.wagon.status,
        WagonStatus.departed,
      );
      expect(f.queries.snapshot(s).blockedCargo.length, 2);
    },
  );
  test('reject unknown, self, duplicate, invalid layer and cyclic edges', () {
    for (final edges in [
      [ArenaBlocker(cargoId: f.id('missing'), blockerId: f.id('b'))],
      [ArenaBlocker(cargoId: f.id('a'), blockerId: f.id('a'))],
      [
        for (var i = 0; i < 2; i++)
          ArenaBlocker(cargoId: f.id('a'), blockerId: f.id('b')),
      ],
      [ArenaBlocker(cargoId: f.id('b'), blockerId: f.id('a'))],
      [
        ArenaBlocker(cargoId: f.id('a'), blockerId: f.id('b')),
        ArenaBlocker(cargoId: f.id('b'), blockerId: f.id('a')),
      ],
    ]) {
      expect(() => yard(edges: edges), throwsArgumentError);
    }
  });
  test('input order does not change blockers or accessibility', () {
    for (final name in ['a', 'b', 'c', 'd']) {
      final a = const CargoAccessibility().inspect(yard(), f.id(name));
      final b = const CargoAccessibility().inspect(
        yard(reverse: true),
        f.id(name),
      );
      expect(a.blockingCargoIds, b.blockingCargoIds);
      expect(a.isAccessible, b.isAccessible);
    }
  });
  test('undo and checkpoint restore access with monotonic versions', () {
    final s = initial();
    final saved = f.engine
        .execute(
          s,
          CreateCheckpoint(sessionId: s.sessionId, expectedVersion: s.version),
        )
        .state;
    final moved = send(saved, 'c').state;
    final undo = f.engine.execute(
      moved,
      UndoCommand(sessionId: moved.sessionId, expectedVersion: moved.version),
    );
    expect(undo.isApplied, isTrue);
    expect(undo.state.version, greaterThan(moved.version));
    expect(undo.state.transfer.locate(f.id('d'))!.isAccessible, isFalse);
    final again = send(undo.state, 'c').state;
    final restored = f.engine.execute(
      again,
      RestoreCheckpoint(
        sessionId: again.sessionId,
        expectedVersion: again.version,
        checkpoint: saved.checkpoint!,
      ),
    );
    expect(restored.isApplied, isTrue);
    expect(restored.state.transfer.locate(f.id('d'))!.isAccessible, isFalse);
  });
}
