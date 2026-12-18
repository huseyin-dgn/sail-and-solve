import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;
import 'transformation_test.dart' as t;
import 'future_move_test.dart' as future;
import 'consequence_test.dart' as areas;

GameState deadEnd({
  bool matching = false,
  bool pendingFeature = false,
  int undo = 0,
}) {
  final items = [t.cargo('stranded', color: matching ? 'red' : 'blue')];
  final configuration = GameConfiguration(
    id: f.id('verified-dead-end'),
    mode: GameMode.journey,
    initialTransfer: f.transfer(
      items: items,
      stored: List.generate(20, (i) => t.cargo('stored-$i', color: 'blue')),
      a: f.ship('red-ship'),
      rights: 0,
    ),
    matchingCatalog: t.catalog(),
    groups: f.independent,
    undoLimit: undo,
    transformation: t.config(
      rights: 1,
      definitions: [
        t.recipe(
          'convert',
          TransformationKind.convert,
          ['small-rule'],
          [t.output(color: 'blue')],
        ),
      ],
    ),
    futureMove: pendingFeature
        ? FutureMoveConfiguration(
            enabled: true,
            delays: {},
            maxPending: 2,
            cancellationLimit: 1,
            cancellationConsumesMove: true,
          )
        : null,
  );
  return f.start(
    GameState.initial(
      configuration: configuration,
      sessionId: f.id('dead-end-session'),
    ),
  );
}

void main() {
  test('One transformation right without matching inputs cannot keep an actual dead end active', () {
    final state = deadEnd();
    expect(state.transfer.transformation!.remainingRights.values.single, 1);
    expect(state.outcome!.legalMoves.count, 0);
    expect(state.outcome!.kind, GameOutcomeKind.lost);
    expect(state.outcome!.reason, GameOutcomeReason.noLegalMoves);
  });
  test('A real matching transformation or ship route keeps play active', () {
    final state = deadEnd(matching: true);
    expect(state.outcome!.legalMoves.transformations, greaterThan(0));
    expect(state.outcome!.kind, GameOutcomeKind.canContinue);
  });
  test('Feature flags, unused undo rights and empty pending queues are not recovery', () {
    final state = deadEnd(pendingFeature: true, undo: 2);
    expect(state.historyLength, 0);
    expect(state.outcome!.recovery.isAvailable, isFalse);
    expect(state.outcome!.kind, GameOutcomeKind.lost);
  });
  test('Unsupported ownership is pruned before bounded search can hide a real choice', () {
    final owners = f.transfer(
      items: [t.cargo('zzz-input')],
      rights: 0,
      a: f.ship(
        'large-red-ship',
        units: 200,
        weight: 200,
        loaded: List.generate(100, (i) => t.cargo('aaa-loaded-$i')),
      ),
    );
    final state = t.setup(
      transfer: owners,
      transformation: t.config(
        budget: 4,
        definitions: [
          t.recipe(
            'convert',
            TransformationKind.convert,
            ['small-rule'],
            [t.output(color: 'blue')],
          ),
        ],
      ),
    );
    final choices = const GameEngine().transformationOptions(state);
    expect(choices.isIncomplete, isFalse);
    expect(choices.choices.single.sources.keys.single, f.id('zzz-input'));
    expect(
      const GameEngine()
          .prepareTransformation(
            state,
            t.command(state, 'convert', [f.id('zzz-input')]),
          )
          .isValid,
      isTrue,
    );
  });
  test('Impossible ship-owned inputs cannot manufacture an incomplete continuation at a true dead end', () {
    final owners = f.transfer(
      items: [t.cargo('stranded-blue', color: 'blue')],
      rights: 0,
      stored: List.generate(
        20,
        (i) => t.cargo('stored-blue-$i', color: 'blue'),
      ),
      a: f.ship(
        'underfilled-red-ship',
        units: 200,
        weight: 200,
        loaded: List.generate(100, (i) => t.cargo('loaded-red-$i')),
      ),
    );
    final state = t.setup(
      transfer: owners,
      transformation: t.config(
        rights: 1,
        budget: 4,
        definitions: [
          t.recipe(
            'convert',
            TransformationKind.convert,
            ['small-rule'],
            [t.output(color: 'blue')],
          ),
        ],
      ),
    );
    expect(state.outcome!.legalMoves.count, 0);
    expect(state.outcome!.legalMoves.isIncomplete, isFalse);
    expect(state.outcome!.kind, GameOutcomeKind.lost);
    expect(state.outcome!.reason, GameOutcomeReason.noLegalMoves);
    expect(state.transfer.transformation!.remainingRights.values.single, 1);
  });
  test('Actual pending Future Move can wait and does not lose early', () {
    final state = future.setup(
      items: [f.cargo('a')],
      ship: f.ship('s', units: 1),
    );
    final scheduled = future.send(state, 'a').state;
    expect(scheduled.futureMoves.pending, isNotEmpty);
    expect(scheduled.outcome!.legalMoves.futureWait, 1);
    expect(scheduled.outcome!.kind, GameOutcomeKind.canContinue);
    expect(
      future.wait(scheduled, next: true).state.outcome!.kind,
      GameOutcomeKind.won,
    );
  });
  test('Legal operations in another area and unresolved policies retain their contracts', () {
    final state = areas.setup(a: [], b: [f.cargo('b')]);
    expect(state.outcome!.legalMoves.hasLegalMove, isTrue);
    expect(state.outcome!.kind, GameOutcomeKind.canContinue);
    final unresolved = areas.setup(configured: false);
    expect(unresolved.outcome!.kind, isNot(GameOutcomeKind.lost));
    expect(unresolved.configuration.consequence!.hasUnresolvedPolicy, isTrue);
  });
}
