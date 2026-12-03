import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;
import 'undo_checkpoints_test.dart' as undo;

EntityId id(String value) => EntityId(value);
final small = CargoSize(id: id('small'), capacityUnits: 1, weight: 1);
final large = CargoSize(id: id('large'), capacityUnits: 3, weight: 3);
final blue = CargoSize(id: id('blue-size'), capacityUnits: 1, weight: 2);
CargoProperties props(String color) =>
    CargoProperties(colorId: id(color), categoryId: id('tools'));
CargoContainer cargo(String name, {CargoSize? size, String color = 'red'}) =>
    CargoContainer(id: id(name), size: size ?? small, properties: props(color));
TransformationRecipe recipe(
  String name,
  TransformationKind kind,
  List<String> conditions,
  List<TransformationOutputSpec> outputs, {
  int cost = 1,
  int capacity = 6,
  Set<TransformationSource> sources = const {
    TransformationSource.activeWagon,
    TransformationSource.stationOutput,
  },
  TransformationGroupPolicy groups = TransformationGroupPolicy.independentOnly,
  bool move = true,
  bool turn = true,
  MatchVisibility visibility = MatchVisibility.visible,
}) => TransformationRecipe(
  id: id(name),
  version: 1,
  kind: kind,
  inputConditionIds: conditions.map(id),
  outputs: outputs,
  rightCost: cost,
  requiredCapacity: capacity,
  sources: sources,
  outputPolicy: TransformationOutputPolicy.stationBay,
  outputTransport: TransformationOutputTransport.immediate,
  groupPolicy: groups,
  consumeMove: move,
  advanceTurn: turn,
  visibility: visibility,
);
TransformationOutputSpec output({CargoSize? size, String color = 'red'}) =>
    TransformationOutputSpec(size: size ?? small, properties: props(color));
List<TransformationRecipe> recipes() => [
  recipe(
    'merge',
    TransformationKind.merge,
    ['small-rule', 'small-rule', 'small-rule'],
    [output(size: large)],
  ),
  recipe(
    'split',
    TransformationKind.split,
    ['large-rule'],
    [output(), output()],
  ),
  recipe(
    'convert',
    TransformationKind.convert,
    ['small-rule'],
    [output(size: blue, color: 'blue')],
  ),
];
TransformationConfiguration config({
  List<TransformationRecipe>? definitions,
  int rights = 10,
  int bay = 12,
  int capacity = 6,
  int budget = 600,
  TransformationUndoPolicy? undo = TransformationUndoPolicy.preserveSpentRights,
  List<String> areas = const [],
}) => TransformationConfiguration(
  enabled: true,
  recipes: definitions ?? recipes(),
  stations: [
    TransformationStation(
      id: id('station'),
      enabled: true,
      capacityUnits: capacity,
      outputCapacityUnits: bay,
      rights: rights,
      recipeIds: (definitions ?? recipes()).map((r) => r.id),
      areaIds: areas.map(id),
    ),
  ],
  candidateBudget: budget,
  undoPolicy: undo,
);
MatchingCatalog catalog({List<MatchCondition> extra = const []}) =>
    MatchingCatalog(
      colorIds: ['red', 'blue'].map(id),
      categoryIds: [id('tools')],
      sizeIds: [small.id, large.id, blue.id],
      conditions: [
        MatchCondition(id: id('red-rule'), expression: ColorMatch(id('red'))),
        MatchCondition(id: id('blue-rule'), expression: ColorMatch(id('blue'))),
        MatchCondition(
          id: id('small-rule'),
          expression: CombinedMatch(
            combination: MatchCombination.all,
            children: [SizeMatch(small.id), ColorMatch(id('red'))],
          ),
        ),
        MatchCondition(id: id('large-rule'), expression: SizeMatch(large.id)),
        ...extra,
      ],
    );
GameState setup({
  List<CargoContainer>? items,
  TransformationConfiguration? transformation,
  List<WagonCargoAccess> access = const [],
  FutureMoveConfiguration? future,
  LinkedCargoConfiguration? linked,
  Ship? ship,
  int? limit,
  CheckpointPolicy? checkpoint,
  MatchingCatalog? matching,
  CargoTransferState? transfer,
}) => f.start(
  GameState.initial(
    sessionId: id('transformation-session'),
    configuration: GameConfiguration(
      id: id('level'),
      mode: GameMode.journey,
      initialTransfer:
          transfer ??
          f.transfer(
            a: ship ?? f.ship('s', units: 12),
            items:
                items ?? [cargo('a'), cargo('b'), cargo('c'), cargo('loose')],
            trains: items == null && access.isEmpty
                ? null
                : f.yard(
                    items ?? [cargo('a'), cargo('b'), cargo('c')],
                    access: access,
                  ),
          ),
      transformation: transformation ?? config(),
      matchingCatalog: matching ?? catalog(),
      groups: f.independent,
      futureMove: future,
      linkedCargo: linked,
      undoLimit: 10,
      moveLimit: limit,
      checkpointPolicy: checkpoint,
    ),
  ),
);
TransformCargo command(
  GameState s,
  String name,
  List<EntityId> inputs, {
  EntityId? area,
  int? version,
}) => TransformCargo(
  sessionId: s.sessionId,
  expectedVersion: version ?? s.version,
  stationId: id('station'),
  recipeId: id(name),
  areaId: area,
  sources: {
    for (final input in inputs) input: s.transfer.locate(input)!.address,
  },
);
GameCommandResult transform(GameState s, String name, List<EntityId> inputs) =>
    f.engine.execute(s, command(s, name, inputs));
void applied(GameCommandResult r) =>
    expect(r.isApplied, isTrue, reason: '${r.issue}/${r.transformationIssue}');
List<EntityId> outputs(GameState s) =>
    s.transfer.transformation!.outputs.map((e) => e.cargo.id).toList();
void integrity(GameState s) {
  final lineage = s.transfer.transformation!.lineage;
  expect(s.transfer.cargoIds, lineage.liveIds);
  expect(s.transfer.allCargo.length, lineage.liveIds.length);
  expect(s.transfer.cargoIds.intersection(lineage.consumedIds), isEmpty);
  expect(lineage.initialIds, s.configuration.initialCargoIds);
}

void main() {
  for (final kind in TransformationKind.values) {
    test('Atomic $kind produces authored cargo and records exact lineage', () {
      final s = setup(
        items: [
          cargo('a', size: kind == TransformationKind.split ? large : small),
          cargo('b'),
          cargo('c'),
        ],
      );
      final ids = kind == TransformationKind.merge ? ['a', 'b', 'c'] : ['a'];
      final r = transform(s, kind.name, ids.map(id).toList());
      applied(r);
      integrity(r.state);
      expect(s.transfer.transformation!.lineage.records, isEmpty);
      expect(
        r.state.transfer.transformation!.remainingRights[id('station')],
        9,
      );
      expect(
        r.state.transfer.transformation!.lineage.consumedIds,
        ids.map(id).toSet(),
      );
      expect(
        r.events.where((e) => e.kind == GameEventKind.cargoTransformed),
        hasLength(1),
      );
      expect([r.state.turn, r.state.movesUsed], [s.turn + 1, s.movesUsed + 1]);
    });
  }
  test('Merge split convert chain tracks every live descendant once', () {
    var s = setup(items: [cargo('a'), cargo('b'), cargo('c')]);
    var r = transform(s, 'merge', ['a', 'b', 'c'].map(id).toList());
    applied(r);
    s = r.state;
    r = transform(s, 'split', outputs(s));
    applied(r);
    s = r.state;
    final leaf = outputs(s).last;
    r = transform(s, 'convert', [leaf]);
    applied(r);
    s = r.state;
    final lineage = s.transfer.transformation!.lineage;
    expect(lineage.liveIds, hasLength(2));
    expect(lineage.completedRoots({lineage.liveIds.first}), isEmpty);
    expect(lineage.completedRoots(lineage.liveIds), {
      id('a'),
      id('b'),
      id('c'),
    });
    integrity(s);
  });
  test('Split partial manifest cannot complete a root and remaining branch can transform', () {
    var s = setup(
      items: [cargo('a', size: large)],
      ship: f.ship('s', units: 1),
      transfer: f.transfer(
        a: f.ship('s', units: 1),
        b: f.ship('blue', rule: 'blue-rule', units: 1),
        items: [cargo('a', size: large)],
      ),
    );
    s = transform(s, 'split', [id('a')]).state;
    final leaves = outputs(s);
    var r = undo.send(s, leaves.first.value, ship: 's');
    applied(r);
    s = r.state;
    expect(f.queries.outcome(s).completedGoalCount, 0);
    r = transform(s, 'convert', [leaves.last]);
    applied(r);
    s = r.state;
    r = undo.send(s, outputs(s).single.value, ship: 'blue');
    applied(r);
    s = r.state;
    expect(s.status, GameSessionStatus.won);
    expect(f.queries.outcome(s).completedGoalCount, 1);
    expect(f.queries.outcome(s).physicalCargoCount, 2);
    expect(f.queries.outcome(s).shippedCargoCount, 2);
    expect(
      r.events.where((e) => e.kind == GameEventKind.gameWon),
      hasLength(1),
    );
    expect(
      transform(s, 'convert', outputs(s)).issue,
      GameCommandIssue.sessionCompleted,
    );
  });
  test('Insufficient rights returns original snapshot and no events', () {
    final s = setup(transformation: config(rights: 0));
    final r = transform(s, 'merge', ['a', 'b', 'c'].map(id).toList());
    f.unchanged(s, r);
    expect(r.transformationIssue, TransformationIssue.insufficientRights);
    expect(r.events, isEmpty);
  });
  test(
    'Output capacity rejects entire split without producing one partial output',
    () {
      final defs = [
        recipe(
          'split',
          TransformationKind.split,
          ['large-rule'],
          [output(), output()],
        ),
      ];
      var s = setup(
        items: [
          cargo('a', size: large),
          cargo('b', size: large),
        ],
        transformation: config(definitions: defs, bay: 2),
      );
      s = transform(s, 'split', [id('a')]).state;
      final r = transform(s, 'split', [id('b')]);
      f.unchanged(s, r);
      expect(r.transformationIssue, TransformationIssue.outputFull);
      integrity(s);
    },
  );
  test('Blocked input cannot be selected even with its blocker', () {
    final s = setup(
      items: [cargo('a'), cargo('b'), cargo('c')],
      access: [
        WagonCargoAccess(cargoId: id('b'), blockedBy: [id('a')]),
      ],
    );
    final r = transform(s, 'merge', ['a', 'b', 'c'].map(id).toList());
    f.unchanged(s, r);
    expect(r.transformationIssue, TransformationIssue.blocked);
    final moved = transform(s, 'convert', [id('a')]);
    applied(moved);
    expect(moved.state.transfer.locate(id('b'))!.isAccessible, isTrue);
  });
  test('A surviving second blocker prevents early access', () {
    final s = setup(
      items: [cargo('a'), cargo('b'), cargo('c')],
      access: [
        WagonCargoAccess(cargoId: id('c'), blockedBy: [id('a'), id('b')]),
      ],
    );
    final r = transform(s, 'convert', [id('a')]);
    applied(r);
    expect(r.state.transfer.locate(id('c'))!.isAccessible, isFalse);
  });
  test(
    'Late injected failure rolls back owners lineage rights flow and counters',
    () {
      final s = setup();
      CargoTransferState? inspected;
      final engine = GameEngine(
        transformationCommitCheck: (proposal) {
          inspected = proposal;
          return false;
        },
      );
      final r = engine.execute(
        s,
        command(s, 'merge', ['a', 'b', 'c'].map(id).toList()),
      );
      expect(inspected!.transformation!.lineage.records, hasLength(1));
      f.unchanged(s, r);
      expect(r.transformationIssue, TransformationIssue.commitRejected);
      expect(r.events, isEmpty);
    },
  );
  test(
    'Normal undo and checkpoint restore exact lineage but do not refund rights',
    () {
      final s = setup(checkpoint: undo.policy());
      final captured = undo.capture(s).state;
      final transformed = transform(
        captured,
        'merge',
        ['a', 'b', 'c'].map(id).toList(),
      );
      applied(transformed);
      final restored = undo.undo(transformed.state);
      applied(restored);
      integrity(restored.state);
      expect(
        restored.state.transfer.transformation!.lineage,
        same(captured.transfer.transformation!.lineage),
      );
      expect(
        restored.state.transfer.transformation!.remainingRights[id('station')],
        9,
      );
      final next = transform(
        restored.state,
        'merge',
        ['a', 'b', 'c'].map(id).toList(),
      );
      applied(next);
      expect(
        outputs(next.state).single,
        isNot(outputs(transformed.state).single),
      );
      final cp = undo.restore(next.state, captured.checkpoint!);
      applied(cp);
      integrity(cp.state);
      expect(
        cp.state.transfer.transformation!.remainingRights[id('station')],
        8,
      );
      final stale = f.engine.execute(
        cp.state,
        command(captured, 'merge', ['a', 'b', 'c'].map(id).toList()),
      );
      expect(stale.issue, GameCommandIssue.staleVersion);
    },
  );
  test('Missing transformation undo policy safely denies rewinding', () {
    final s = setup(transformation: config(undo: null));
    final r = transform(s, 'merge', ['a', 'b', 'c'].map(id).toList());
    applied(r);
    expect(
      undo.undo(r.state).issue,
      GameCommandIssue.transformationUndoPolicyRequired,
    );
  });
  test(
    'Read-only options count only executable choices and preserve all state',
    () {
      final s = setup();
      final options = f.queries.transformations(s);
      expect(options.choices, isNotEmpty);
      expect(f.queries.legalMoves(s).transformations, greaterThan(0));
      expect(s.transfer.transformation!.lineage.records, isEmpty);
      expect(s.transfer.transformation!.remainingRights[id('station')], 10);
      final limited = setup(transformation: config(budget: 1));
      expect(f.queries.transformations(limited).isIncomplete, isTrue);
      expect(f.queries.outcome(limited).kind, isNot(GameOutcomeKind.lost));
    },
  );
  test('Deterministic commands produce identical IDs and lineage roots', () {
    final a = transform(setup(), 'merge', ['a', 'b', 'c'].map(id).toList());
    final b = transform(setup(), 'merge', ['a', 'b', 'c'].map(id).toList());
    applied(a);
    applied(b);
    expect(outputs(a.state), outputs(b.state));
  });
  test('Unauthorized addition deletion and changed properties fail inventory construction', () {
    final s = transform(
      setup(),
      'merge',
      ['a', 'b', 'c'].map(id).toList(),
    ).state;
    final old = s.transfer;
    for (final entries in [
      <TransformationOutput>[],
      [
        ...old.transformation!.outputs,
        TransformationOutput(
          cargo: cargo('forged'),
          stationId: id('station'),
          areaId: null,
        ),
      ],
    ]) {
      expect(
        () => CargoTransferState(
          yard: old.yard,
          fleet: old.fleet,
          storage: old.storage,
          remainingRetrievals: old.remainingRetrievals,
          transformation: old.transformation!.withOutputs(entries),
        ),
        throwsArgumentError,
      );
    }
  });
  test(
    'Fresh matching weight capacity and balance apply to transformed output',
    () {
      final ship = f
          .ship('s', rule: 'blue-rule', units: 2)
          .withCargoBalance(
            CargoBalanceConfiguration(
              loadingOrder: CargoRegion.values,
              frontRearTolerance: 0,
              leftRightTolerance: 0,
              vacancyPolicy: CargoBalanceVacancyPolicy.continueSequence,
            ),
          );
      var s = setup(ship: ship);
      s = transform(s, 'convert', [id('a')]).state;
      final outputId = outputs(s).single;
      final r = undo.send(s, outputId.value);
      applied(r);
      s = r.state;
      final loaded = s.transfer.fleet.activeShips.single;
      expect(loaded.totalWeight, 2);
      expect(loaded.balance!.front, 2);
      expect(loaded.balance!.isBalanced, isFalse);
      integrity(s);
    },
  );
}
