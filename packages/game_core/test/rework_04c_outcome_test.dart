import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;
import 'rework_04b_retrieval_test.dart' as balance;
import 'transformation_test.dart' as t;

const engine = GameEngine();

GameState storedRaw({
  bool storageRecipe = false,
  bool queuedRescue = false,
  bool pendingWagon = false,
  bool rawInWagon = false,
  OutcomeContinuationCheck? continuation,
  CheckpointPolicy? checkpoint,
  int undo = 0,
}) {
  final raw = t.cargo('raw');
  final next = t.cargo('next', color: 'blue');
  return f.start(
    GameState.initial(
      sessionId: f.id('04c-stored'),
      configuration: GameConfiguration(
        id: f.id('04c-finite'),
        mode: GameMode.journey,
        initialTransfer: f.transfer(
          trains: f.yard(
            rawInWagon
                ? [raw]
                : pendingWagon
                ? [next]
                : const [],
            next: pendingWagon
                ? [
                    Wagon(id: f.id('next-wagon'), cargo: [t.cargo('future')]),
                  ]
                : const [],
          ),
          stored: [if (!rawInWagon) raw, if (queuedRescue) next],
          a: f.ship('blue-ship', rule: 'blue-rule', units: 1),
          waiting: queuedRescue ? [f.ship('red-ship', units: 1)] : const [],
        ),
        groups: f.independent,
        matchingCatalog: t.catalog(),
        undoLimit: undo,
        outcomeContinuation: continuation,
        checkpointPolicy: checkpoint,
        transformation: t.config(
          definitions: [
            t.recipe(
              'rescue',
              TransformationKind.convert,
              ['small-rule'],
              [t.output(color: 'blue')],
              sources: {
                TransformationSource.activeWagon,
                if (storageRecipe) TransformationSource.storage,
              },
            ),
          ],
        ),
      ),
    ),
  );
}

GameCommandResult load(GameState s, EntityId cargo) => engine.execute(
  s,
  TransferCargo(
    sessionId: s.sessionId,
    expectedVersion: s.version,
    transfer: CargoTransferCommand(
      cargoId: cargo,
      source: s.transfer.locate(cargo)!.address,
      destination: const CargoDestination.ship(),
    ),
  ),
);

void main() {
  test(
    'Actual undo/checkpoint recovery overrides permanent-source obstruction',
    () {
      var s = storedRaw(
        rawInWagon: true,
        undo: 1,
        checkpoint: CheckpointPolicy(
          restoreLimit: 1,
          authorize: (_, _, moves) => moves,
        ),
      );
      final saved = engine.execute(
        s,
        CreateCheckpoint(sessionId: s.sessionId, expectedVersion: s.version),
      );
      expect(saved.isApplied, isTrue);
      s = saved.state;
      final stored = engine.execute(
        s,
        TransferCargo(
          sessionId: s.sessionId,
          expectedVersion: s.version,
          transfer: CargoTransferCommand(
            cargoId: f.id('raw'),
            source: s.transfer.locate(f.id('raw'))!.address,
            destination: CargoDestination.storage(s.transfer.storage.id),
            confirmStorage: true,
          ),
        ),
      );
      expect(stored.isApplied, isTrue);
      s = stored.state;
      expect(s.outcome!.kind, GameOutcomeKind.recoveryAvailable);
      expect(s.outcome!.recovery.undo, isTrue);
      expect(s.outcome!.recovery.checkpoint, isTrue);
      final restored = engine.execute(
        s,
        RestoreCheckpoint(
          sessionId: s.sessionId,
          expectedVersion: s.version,
          checkpoint: s.checkpoint!,
        ),
      );
      expect(restored.isApplied, isTrue);
      final changed = t.transform(restored.state, 'rescue', [f.id('raw')]);
      t.applied(changed);
      expect(
        load(changed.state, t.outputs(changed.state).single).state.status,
        GameSessionStatus.won,
      );
    },
  );
  test('Empty wagon sources plus permanent matching rejection prove loss', () {
    final s = storedRaw(undo: 5);
    expect(s.status, GameSessionStatus.lost);
    expect(s.outcome!.reason, GameOutcomeReason.remainingCargoUnshippable);
    expect(s.outcome!.recovery.undo, isFalse); // unused rights have no history
    expect(s.transfer.transformation!.remainingRights.values.single, 10);
  });

  test('Alternative storage recipe actually transforms and wins', () {
    final s = storedRaw(storageRecipe: true);
    expect(s.outcome!.kind, GameOutcomeKind.canContinue);
    final changed = t.transform(s, 'rescue', [f.id('raw')]);
    t.applied(changed);
    final shipped = load(changed.state, t.outputs(changed.state).single);
    expect(shipped.isApplied, isTrue);
    expect(shipped.state.status, GameSessionStatus.won);
  });

  test('LIFO release and a queued matching ship actually win', () {
    var s = storedRaw(queuedRescue: true);
    expect(s.outcome!.kind, GameOutcomeKind.canContinue);
    for (final name in ['next', 'raw']) {
      final r = load(s, f.id(name));
      expect(r.isApplied, isTrue);
      s = r.state;
    }
    expect(s.status, GameSessionStatus.won);
  });

  test(
    'Not-yet-arrived wagon and external unknown/pending defer the proof',
    () {
      for (final s in [
        storedRaw(pendingWagon: true),
        storedRaw(continuation: (_) => OutcomeContinuation.pending),
        storedRaw(continuation: (_) => OutcomeContinuation.incomplete),
        storedRaw(continuation: (_) => OutcomeContinuation.recoveryAvailable),
      ]) {
        expect(s.outcome!.isTerminal, isFalse);
      }
    },
  );

  test(
    'Full mandatory unbalanced ship loses; real retrieval still repairs it',
    () {
      final dead = balance.loaded(rights: 0);
      expect(dead.status, GameSessionStatus.lost);
      expect(dead.outcome!.reason, GameOutcomeReason.irrecoverableShipBalance);
      expect(balance.loaded().outcome!.isTerminal, isFalse);
      expect(balance.loaded(balanced: true).status, GameSessionStatus.won);
      final command = load(dead, f.id('a'));
      expect(command.isApplied, isFalse);
      expect(command.state, same(dead));
      expect(const GameOutcomeEvaluator().evaluate(dead), same(dead.outcome));
    },
  );
}
