import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;
import 'transformation_test.dart' as recipe;

const advice = TransformationSafetyQueries();
GameState state({
  bool storageSource = false,
  bool hidden = false,
  bool undo = false,
  bool queuedRaw = false,
}) {
  final definition = recipe.recipe(
    'convert',
    TransformationKind.convert,
    ['small-rule'],
    [recipe.output(size: recipe.blue, color: 'blue')],
    sources: {
      TransformationSource.activeWagon,
      if (storageSource) TransformationSource.storage,
    },
    visibility: hidden ? MatchVisibility.hidden : MatchVisibility.visible,
  );
  final transfer = f.transfer(
    items: [recipe.cargo('raw'), recipe.cargo('other')],
    a: f.ship('blue', rule: 'blue-rule'),
    b: f.ship('blue-b', rule: 'blue-rule'),
    waiting: queuedRaw ? [f.ship('red', rule: 'red-rule')] : [],
  );
  return f.start(
    GameState.initial(
      sessionId: f.id('safety'),
      configuration: GameConfiguration(
        id: f.id('safety-level'),
        mode: GameMode.journey,
        initialTransfer: transfer,
        matchingCatalog: recipe.catalog(),
        groups: f.independent,
        undoLimit: undo ? 2 : 0,
        transformation: recipe.config(definitions: [definition]),
      ),
    ),
  );
}

CargoTransferCommand move(GameState s) => CargoTransferCommand(
  cargoId: f.id('raw'),
  source: s.transfer.locate(f.id('raw'))!.address,
  destination: CargoDestination.storage(f.id('storage')),
  confirmStorage: true,
);

void main() {
  test('Advice identifies irreversible raw storage without changing any canonical state', () {
    final s = state(), before = jsonEncode(canonicalGameState(state()));
    expect(advice.beforeTransfer(s, move(s))!.cargoIds, [f.id('raw')]);
    expect(jsonEncode(canonicalGameState(s)), before);
  });
  test('A real supported storage recipe is not described as unreachable', () {
    final s = state(storageSource: true);
    expect(advice.beforeTransfer(s, move(s)), isNull);
    final stored = f.engine
        .execute(
          s,
          TransferCargo(
            sessionId: s.sessionId,
            expectedVersion: s.version,
            transfer: move(s),
          ),
        )
        .state;
    expect(advice.strandedInputs(stored), isEmpty);
    expect(
      const GameQueries()
          .transformations(stored, selectedIds: {f.id('raw')})
          .choices
          .any((c) => c.sources.containsKey(f.id('raw'))),
      isTrue,
    );
  });
  test('A queued ship accepting raw cargo prevents a false warning', () {
    final s = state(queuedRaw: true);
    expect(advice.beforeTransfer(s, move(s)), isNull);
  });
  test('A genuinely available Undo prevents an irreversible-move warning', () {
    final s = state(undo: true);
    final moved = f.engine.execute(
      s,
      TransferCargo(
        sessionId: s.sessionId,
        expectedVersion: s.version,
        transfer: move(s),
      ),
    );
    expect(moved.isApplied, isTrue);
    expect(const GameQueries().canUndo(moved.state), isTrue);
    expect(advice.beforeTransfer(s, move(s)), isNull);
  });
  test('Hidden recipes are not disclosed by an advisory dialog', () {
    final s = state(hidden: true);
    expect(advice.beforeTransfer(s, move(s)), isNull);
  });
  test(
    'An invalid destination is rejected by Core without advisory or mutation',
    () {
      final s = state(), before = jsonEncode(canonicalGameState(state()));
      final invalid = CargoTransferCommand(
        cargoId: f.id('raw'),
        source: s.transfer.locate(f.id('raw'))!.address,
        destination: CargoDestination.storage(f.id('missing')),
        confirmStorage: true,
      );
      expect(advice.beforeTransfer(s, invalid), isNull);
      expect(jsonEncode(canonicalGameState(s)), before);
    },
  );
}
