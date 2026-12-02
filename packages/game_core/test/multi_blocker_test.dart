import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;

Wagon wagon(Map<String, List<String>> graph) => Wagon(
  id: f.id('wagon'),
  cargo: [for (final name in graph.keys) f.cargo(name)],
  access: [
    for (final e in graph.entries)
      WagonCargoAccess(cargoId: f.id(e.key), blockedBy: e.value.map(f.id)),
  ],
);
GameState state(Map<String, List<String>> graph) {
  final owners = f.transfer(
    trains: TrainYard(
      trains: [
        Train.initial(id: f.id('train'), wagons: [wagon(graph)]),
      ],
    ),
    a: f.ship('ship', units: 50),
  );
  return f.start(
    GameState.initial(
      sessionId: f.id('multi-session'),
      configuration: GameConfiguration(
        id: f.id('multi-level'),
        mode: GameMode.journey,
        matchingCatalog: f.catalog(),
        initialTransfer: owners,
        undoLimit: 3,
        groups: f.independent,
      ),
    ),
  );
}

GameCommandResult send(GameState s, String cargo) => f.engine.execute(
  s,
  f.move(s, cargo, const CargoDestination.ship(), version: s.version),
);
void main() {
  test('Every blocker must be removed; one removal cannot partially unlock a cargo', () {
    final initial = state({
      'a': ['b', 'c'],
      'b': [],
      'c': [],
    });
    expect(f.queries.legalMoves(initial).wagonToShip, 2);
    final b = send(initial, 'b').state;
    expect(f.queries.locate(b, f.id('a'))!.blockingCargoIds, [f.id('c')]);
    expect(f.queries.locate(b, f.id('a'))!.isAccessible, isFalse);
    final reject = send(b, 'a');
    f.unchanged(b, reject);
    final c = send(b, 'c');
    expect(c.transfer!.newlyAccessible.map((x) => x.cargoId), [f.id('a')]);
    expect(f.queries.locate(c.state, f.id('a'))!.isAccessible, isTrue);
    expect(
      initial.transfer.yard
          .sourceOf(f.id('a'))!
          .wagon
          .accessFor(f.id('a'))!
          .blockedBy,
      {f.id('b'), f.id('c')},
    );
  });
  test(
    'Branched dependency graph and shared descendants remain deterministic',
    () {
      var s = state({
        'a': ['b', 'c'],
        'b': ['d'],
        'c': ['e', 'f'],
        'd': [],
        'e': [],
        'f': [],
      });
      for (final name in ['d', 'e', 'f', 'b', 'c']) {
        final r = send(s, name);
        expect(r.isApplied, isTrue);
        s = r.state;
      }
      expect(f.queries.locate(s, f.id('a'))!.isAccessible, isTrue);
      expect(s.transfer.cargoIds.length, 6);
    },
  );
  test(
    'One move can unlock multiple cargo with no duplicate cargoOpened events',
    () {
      final s = state({
        'a': ['c'],
        'b': ['c'],
        'c': [],
      });
      final r = send(s, 'c');
      expect(r.transfer!.newlyAccessible.map((x) => x.cargoId).toSet(), {
        f.id('a'),
        f.id('b'),
      });
      expect(
        r.events
            .where((e) => e.kind == GameEventKind.cargoOpened)
            .map((e) => e.subjectId),
        [f.id('a'), f.id('b')],
      );
    },
  );
  test('Undo restores every blocker, location, legal choice and current undo balance', () {
    final s = state({
      'a': ['b', 'c'],
      'b': [],
      'c': [],
    });
    final b = send(s, 'b').state;
    final c = send(b, 'c').state;
    final undone = f.engine
        .execute(
          c,
          UndoCommand(sessionId: c.sessionId, expectedVersion: c.version),
        )
        .state;
    expect(undone.transfer, same(b.transfer));
    expect(f.queries.locate(undone, f.id('a'))!.isAccessible, isFalse);
    expect(f.queries.legalMoves(undone).wagonToShip, 1);
    expect(undone.undoRemaining, 2);
    expect(undone.version, c.version + 1);
  });
  test('Cycle on a non-first blocker branch is rejected', () {
    expect(
      () => wagon({
        'a': ['b', 'c'],
        'b': [],
        'c': ['a'],
      }),
      throwsA(
        isA<WagonDataException>().having(
          (e) => e.issue,
          'issue',
          WagonDataIssue.cyclicBlocking,
        ),
      ),
    );
  });
  test('Shared diamond dependencies are acyclic, not a false cycle', () {
    expect(
      wagon({
        'a': ['b', 'c'],
        'b': ['d'],
        'c': ['d'],
        'd': [],
      }).cargo.length,
      4,
    );
  });
  test(
    'Self, duplicate, missing and foreign-wagon references remain invalid',
    () {
      for (final (graph, issue)
          in <(Map<String, List<String>>, WagonDataIssue)>[
            (
              {
                'a': ['a'],
              },
              WagonDataIssue.selfBlocking,
            ),
            (
              {
                'a': ['b', 'b'],
                'b': [],
              },
              WagonDataIssue.duplicateRelation,
            ),
            (
              {
                'a': ['b', 'foreign'],
                'b': [],
              },
              WagonDataIssue.unknownReference,
            ),
          ]) {
        expect(
          () => wagon(graph),
          throwsA(
            isA<WagonDataException>().having((e) => e.issue, 'issue', issue),
          ),
        );
      }
    },
  );
  test('Long branched dependency chain validates iteratively without stack recursion', () {
    final graph = <String, List<String>>{
      for (var i = 0; i < 1800; i++)
        'c$i': [if (i > 0) 'c${i - 1}', if (i > 1) 'c${i - 2}'],
    };
    final w = wagon(graph);
    expect(w.cargo.length, 1800);
    expect(w.accessFor(f.id('c1799'))!.blockedBy.length, 2);
  });
  test('Multi-blocker data and exposed sets stay immutable', () {
    final blockers = [f.id('b'), f.id('c')];
    final a = WagonCargoAccess(cargoId: f.id('a'), blockedBy: blockers);
    blockers.clear();
    expect(a.blockedBy, {f.id('b'), f.id('c')});
    expect(() => a.blockedBy.clear(), throwsUnsupportedError);
  });
}
