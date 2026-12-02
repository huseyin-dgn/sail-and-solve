import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

EntityId id(String s) => EntityId(s);
CargoContainer cargo({
  String name = 'cargo',
  String? color,
  String? category,
  String? word,
  Iterable<String> features = const [],
  String size = 'parcel',
  int units = 1,
  num weight = 1,
}) => CargoContainer(
  id: id(name),
  size: CargoSize(id: id(size), capacityUnits: units, weight: weight),
  properties: CargoProperties(
    colorId: color == null ? null : id(color),
    categoryId: category == null ? null : id(category),
    wordId: word == null ? null : id(word),
    featureIds: features.map(id),
  ),
);
Ship ship(
  String name, {
  Iterable<String> rules = const ['rule'],
  MatchCombination? combination,
  int units = 6,
  num weight = 20,
  int? target,
  Iterable<CargoContainer> loaded = const [],
  Iterable<EntityId> departure = const [],
}) => Ship(
  id: id(name),
  capacity: ShipCapacity(
    totalUnits: units,
    maxWeight: weight,
    targetUnits: target,
  ),
  acceptanceConditionIds: rules.map(id),
  acceptanceCombination: combination,
  loadedCargo: loaded,
  departureConditionIds: departure,
);
SemanticRelation edge(String from, String to) =>
    SemanticRelation(cargoConceptId: id(from), targetConceptId: id(to));
MatchingCatalog catalog(
  Iterable<MatchCondition> conditions, {
  Iterable<SemanticRelation>? relations,
}) => MatchingCatalog(
  colorIds: ['red', 'blue', 'green'].map(id),
  categoryIds: [
    'electronics',
    'food',
    'textile',
    'construction',
    'medical',
  ].map(id),
  featureIds: ['cold', 'fragile', 'standard'].map(id),
  sizeIds: ['parcel', 'large'].map(id),
  conceptIds: [
    'fruit',
    'apple',
    'pear',
    'banana',
    'computer',
    'sea',
    'anchor',
    'helm',
    'compass',
    'shoe',
    'thing',
  ].map(id),
  relations:
      relations ??
      [
        edge('apple', 'fruit'),
        edge('pear', 'fruit'),
        edge('banana', 'fruit'),
        edge('anchor', 'sea'),
        edge('helm', 'sea'),
      ],
  conditions: conditions,
);
CargoMatchingEngine engine(MatchExpression expression) => CargoMatchingEngine(
  catalog([MatchCondition(id: id('rule'), expression: expression)]),
);
CargoTransferState state({
  Iterable<CargoContainer> wagon = const [],
  Iterable<CargoContainer> stored = const [],
  Ship? a,
  Ship? b,
  Iterable<Ship> waiting = const [],
  int rights = 2,
}) => CargoTransferState(
  yard: TrainYard(
    trains: [
      Train(
        id: id('train'),
        wagons: [Wagon(id: id('wagon'), cargo: wagon)],
      ),
    ],
  ),
  fleet: ShipFleet(
    loadingPoints: [
      LoadingPoint(id: id('dock-z'), ship: b),
      LoadingPoint(id: id('dock-a'), ship: a),
      LoadingPoint(id: id('dock-m')),
    ],
    queue: ShipQueue(ships: waiting),
  ),
  storage: TemporaryStorage(id: id('storage'), capacity: 6, cargo: stored),
  remainingRetrievals: rights,
);
CargoGroupStatus independent(CargoContainer c) => CargoGroupStatus.independent;
CargoTransferCommand move(
  CargoTransferState s,
  EntityId cargoId,
  CargoDestination to, {
  bool confirm = false,
}) => CargoTransferCommand(
  cargoId: cargoId,
  source: s.locate(cargoId)!.address,
  destination: to,
  confirmStorage: confirm,
);
void preserved(
  CargoTransferState s,
  CargoTransferResult result,
  CargoTransferIssue issue,
) {
  expect(result.issue, issue);
  expect(result.state, same(s));
  expect(result.isExecuted, isFalse);
  expect(result.shipFlow, isNull);
  expect(result.trainFlow, isNull);
  expect(result.newlyAccessible, isEmpty);
  expect(result.retrievalsSpent, 0);
}

void main() {
  test(
    'M01 compares opaque color identities, never translated text or RGB',
    () {
      final e = engine(ColorMatch(id('red')));
      expect(
        e.evaluate(ship('s'), cargo(color: 'red')).status,
        CargoMatchStatus.matched,
      );
      expect(
        e.evaluate(ship('s'), cargo(color: 'blue')).status,
        CargoMatchStatus.notMatched,
      );
      expect(
        e.evaluate(ship('s'), cargo(color: 'Kırmızı')).status,
        CargoMatchStatus.invalid,
      );
    },
  );

  test('M02 supports arbitrary level-authored category identities', () {
    for (final category in [
      'electronics',
      'food',
      'textile',
      'construction',
      'medical',
    ]) {
      final e = engine(CategoryMatch(id(category)));
      expect(
        e.check(ship('s'), cargo(category: category)),
        CargoMatchingDecision.accepted,
      );
      expect(
        e.check(
          ship('s'),
          cargo(category: category == 'food' ? 'textile' : 'food'),
        ),
        CargoMatchingDecision.rejected,
      );
    }
  });

  test('M03 uses only explicit offline fruit and maritime relationships', () {
    final fruit = engine(ConceptMatch(id('fruit')));
    for (final word in ['apple', 'pear', 'banana'])
      expect(
        fruit.check(ship('s'), cargo(word: word)),
        CargoMatchingDecision.accepted,
      );
    expect(
      fruit.check(ship('s'), cargo(word: 'computer')),
      CargoMatchingDecision.rejected,
    );
    final sea = engine(ConceptMatch(id('sea')));
    for (final word in ['anchor', 'helm'])
      expect(
        sea.check(ship('s'), cargo(word: word)),
        CargoMatchingDecision.accepted,
      );
    for (final word in ['compass', 'shoe'])
      expect(
        sea.check(ship('s'), cargo(word: word)),
        CargoMatchingDecision.rejected,
      );
    final explicitCompass = CargoMatchingEngine(
      catalog(
        [MatchCondition(id: id('rule'), expression: ConceptMatch(id('sea')))],
        relations: [edge('compass', 'sea')],
      ),
    );
    expect(
      explicitCompass.check(ship('s'), cargo(word: 'compass')),
      CargoMatchingDecision.accepted,
    );
  });

  test('Semantic relations are neither reflexive, symmetric nor transitive by default', () {
    final data = catalog(
      [MatchCondition(id: id('rule'), expression: ConceptMatch(id('thing')))],
      relations: [edge('apple', 'fruit'), edge('fruit', 'thing')],
    );
    final e = CargoMatchingEngine(data);
    expect(
      e.check(ship('s'), cargo(word: 'apple')),
      CargoMatchingDecision.rejected,
    );
    expect(
      e.check(ship('s'), cargo(word: 'fruit')),
      CargoMatchingDecision.accepted,
    );
    expect(
      e.check(ship('s'), cargo(word: 'thing')),
      CargoMatchingDecision.rejected,
    );
    expect(data.relates(id('fruit'), id('apple')), isFalse);
    expect(data.relates(id('apple'), id('apple')), isFalse);
    final tr = {'fruit.apple': 'Elma'};
    final en = {'fruit.apple': 'Apple'};
    final translatedId = id('fruit.apple');
    final local = CargoMatchingEngine(
      MatchingCatalog(
        sizeIds: [id('parcel')],
        conceptIds: [translatedId, id('fruit')],
        relations: [
          SemanticRelation(
            cargoConceptId: translatedId,
            targetConceptId: id('fruit'),
          ),
        ],
        conditions: [
          MatchCondition(id: id('rule'), expression: ConceptMatch(id('fruit'))),
        ],
      ),
    );
    for (final labels in [tr, en]) {
      expect(labels.containsKey(translatedId.value), isTrue);
      expect(
        local.check(ship('s'), cargo(word: translatedId.value)),
        CargoMatchingDecision.accepted,
      );
    }
  });

  test('M04 matches declared feature membership and CargoSize identity', () {
    final cold = engine(FeatureMatch(id('cold')));
    expect(
      cold.check(ship('s'), cargo(features: ['cold', 'fragile'])),
      CargoMatchingDecision.accepted,
    );
    expect(
      cold.check(ship('s'), cargo(features: ['standard'])),
      CargoMatchingDecision.rejected,
    );
    expect(cold.check(ship('s'), cargo()), CargoMatchingDecision.rejected);
    final size = engine(SizeMatch(id('large')));
    expect(
      size.check(ship('s'), cargo(size: 'large', units: 4)),
      CargoMatchingDecision.accepted,
    );
    expect(size.check(ship('s'), cargo()), CargoMatchingDecision.rejected);
  });

  test(
    'Weight comparisons have inclusive equality, lower, upper and range bounds',
    () {
      final expressions = [
        WeightMatch(minimum: 2, maximum: 2),
        WeightMatch(minimum: 2),
        WeightMatch(maximum: 2),
        WeightMatch(minimum: 2, maximum: 5),
      ];
      final expected = [
        [false, true, false, false],
        [false, true, true, true],
        [true, true, false, false],
        [false, true, true, false],
      ];
      for (var i = 0; i < expressions.length; i++) {
        final e = engine(expressions[i]);
        for (var j = 0; j < 4; j++)
          expect(
            e.check(ship('s'), cargo(weight: [1, 2, 5, 6][j])),
            expected[i][j]
                ? CargoMatchingDecision.accepted
                : CargoMatchingDecision.rejected,
          );
      }
      expect(
        engine(WeightMatch(minimum: 0.5, maximum: 0.5))
            .check(ship('s'), cargo(weight: 0.5)),
        CargoMatchingDecision.accepted,
      );
    },
  );

  test('Capacity-unit feature bounds are integer, inclusive and independent of total ship capacity', () {
    final e = engine(CapacityUnitsMatch(minimum: 2, maximum: 4));
    for (var units = 1; units <= 5; units++)
      expect(
        e.check(ship('s'), cargo(units: units)),
        units >= 2 && units <= 4
            ? CargoMatchingDecision.accepted
            : CargoMatchingDecision.rejected,
      );
    expect(
      engine(CapacityUnitsMatch(minimum: 3, maximum: 3))
          .check(ship('s'), cargo(units: 3)),
      CargoMatchingDecision.accepted,
    );
    expect(
      engine(CapacityUnitsMatch(minimum: 3)).check(ship('s'), cargo(units: 4)),
      CargoMatchingDecision.accepted,
    );
    expect(
      engine(CapacityUnitsMatch(maximum: 3)).check(ship('s'), cargo(units: 4)),
      CargoMatchingDecision.rejected,
    );
  });

  test('Invalid numeric bounds and incompatible property value types cannot become matches', () {
    for (final build in <MatchExpression Function()>[
      () => WeightMatch(),
      () => WeightMatch(minimum: double.nan),
      () => WeightMatch(maximum: double.infinity),
      () => WeightMatch(minimum: -1),
      () => WeightMatch(minimum: 4, maximum: 2),
      () => CapacityUnitsMatch(),
      () => CapacityUnitsMatch(maximum: -1),
      () => CapacityUnitsMatch(minimum: 3, maximum: 2),
    ])
      expect(
        build,
        throwsA(
          isA<MatchingDataException>().having(
            (e) => e.issue,
            'issue',
            MatchingDataIssue.invalidRange,
          ),
        ),
      );
    dynamic wrong = 'heavy';
    expect(() => WeightMatch(minimum: wrong), throwsA(isA<TypeError>()));
    wrong = 1.5;
    expect(() => CapacityUnitsMatch(minimum: wrong), throwsA(isA<TypeError>()));
  });

  test('Catalog rejects unknown expected IDs, invalid edges and duplicate definitions', () {
    for (final expression in <MatchExpression>[
      ColorMatch(id('unknown')),
      CategoryMatch(id('unknown')),
      ConceptMatch(id('unknown')),
      FeatureMatch(id('unknown')),
      SizeMatch(id('unknown')),
    ])
      expect(() => engine(expression), throwsA(isA<MatchingDataException>()));
    expect(
      () => MatchingCatalog(colorIds: [id('a'), id('a')]),
      throwsArgumentError,
    );
    final condition = MatchCondition(
      id: id('rule'),
      expression: WeightMatch(maximum: 10),
    );
    expect(() => catalog([condition, condition]), throwsArgumentError);
    expect(
      () => catalog([condition], relations: [edge('apple', 'unknown')]),
      throwsArgumentError,
    );
    expect(
      () => catalog(
        [condition],
        relations: [edge('apple', 'fruit'), edge('apple', 'fruit')],
      ),
      throwsArgumentError,
    );
    expect(
      () => MatchCondition(
        id: id('hinted'),
        expression: condition.expression,
        visibility: MatchVisibility.hinted,
      ),
      throwsArgumentError,
    );
  });

  test('M05 nested AND/OR evaluates every required condition', () {
    final e = engine(
      CombinedMatch(
        combination: MatchCombination.all,
        children: [
          CombinedMatch(
            combination: MatchCombination.any,
            children: [ColorMatch(id('red')), ColorMatch(id('blue'))],
          ),
          FeatureMatch(id('cold')),
          WeightMatch(maximum: 10),
        ],
      ),
    );
    expect(
      e.check(ship('s'), cargo(color: 'red', features: ['cold'], weight: 10)),
      CargoMatchingDecision.accepted,
    );
    expect(
      e.check(ship('s'), cargo(color: 'blue', features: ['cold'], weight: 10)),
      CargoMatchingDecision.accepted,
    );
    expect(
      e.check(ship('s'), cargo(color: 'green', features: ['cold'])),
      CargoMatchingDecision.rejected,
    );
    expect(
      e.check(ship('s'), cargo(color: 'red')),
      CargoMatchingDecision.rejected,
    );
    expect(
      e.check(ship('s'), cargo(color: 'red', features: ['cold'], weight: 11)),
      CargoMatchingDecision.rejected,
    );
  });

  test('Multiple ship references require explicit AND/OR; loading preserves the relationship', () {
    final e = CargoMatchingEngine(
      catalog([
        MatchCondition(id: id('red'), expression: ColorMatch(id('red'))),
        MatchCondition(id: id('blue'), expression: ColorMatch(id('blue'))),
      ]),
    );
    final selected = cargo(color: 'red');
    expect(e.evaluate(ship('s', rules: ['red', 'blue']), selected).issues, [
      CargoMatchIssue.missingCombination,
    ]);
    expect(
      e.check(
        ship('s', rules: ['red', 'blue'], combination: MatchCombination.all),
        selected,
      ),
      CargoMatchingDecision.rejected,
    );
    final any = ship(
      's',
      rules: ['red', 'blue'],
      combination: MatchCombination.any,
    );
    expect(e.check(any, selected), CargoMatchingDecision.accepted);
    final loaded = const CargoLoading()
        .tryLoad(any, selected, matching: e.check)
        .ship!;
    expect(loaded.acceptanceCombination, MatchCombination.any);
    expect(loaded.acceptanceConditionIds, any.acceptanceConditionIds);
    expect(
      e.check(loaded, cargo(name: 'new', color: 'blue')),
      CargoMatchingDecision.accepted,
    );
  });

  test('Empty expressions, missing ship configuration and unknown references are distinct', () {
    for (final combination in MatchCombination.values)
      expect(
        () => CombinedMatch(combination: combination, children: []),
        throwsArgumentError,
      );
    final e = engine(ColorMatch(id('red')));
    expect(
      e.evaluate(ship('s', rules: []), cargo(color: 'red')).status,
      CargoMatchStatus.incomplete,
    );
    final unknown = e.evaluate(
      ship('s', rules: ['missing']),
      cargo(color: 'red'),
    );
    expect(unknown.status, CargoMatchStatus.invalid);
    expect(unknown.issues, [CargoMatchIssue.unknownCondition]);
    expect(unknown.decision, CargoMatchingDecision.deferred);
    expect(
      e.check(
        ship(
          's',
          rules: ['rule', 'missing'],
          combination: MatchCombination.any,
        ),
        cargo(color: 'red'),
      ),
      CargoMatchingDecision.deferred,
    );
  });

  test('Missing fields and unknown supplied identities never produce false positive OR matches', () {
    final e = engine(ColorMatch(id('red')));
    expect(e.evaluate(ship('s'), cargo()).status, CargoMatchStatus.incomplete);
    final cases = [
      (cargo(color: 'unknown'), CargoMatchIssue.unknownColor),
      (
        cargo(color: 'red', category: 'unknown'),
        CargoMatchIssue.unknownCategory,
      ),
      (cargo(color: 'red', word: 'unknown'), CargoMatchIssue.unknownConcept),
      (
        cargo(color: 'red', features: ['unknown']),
        CargoMatchIssue.unknownFeature,
      ),
      (cargo(color: 'red', size: 'unknown'), CargoMatchIssue.unknownSize),
    ];
    for (final (value, issue) in cases) {
      final result = e.evaluate(ship('s'), value);
      expect(result.status, CargoMatchStatus.invalid);
      expect(result.issues, contains(issue));
    }
    for (final combination in MatchCombination.values) {
      final mixed = engine(
        CombinedMatch(
          combination: combination,
          children: [ColorMatch(id('red')), CategoryMatch(id('food'))],
        ),
      );
      expect(
        mixed.check(
          ship('s'),
          cargo(color: combination == MatchCombination.any ? 'red' : 'blue'),
        ),
        CargoMatchingDecision.deferred,
      );
    }
    expect(
      engine(ConceptMatch(id('fruit'))).evaluate(ship('s'), cargo()).status,
      CargoMatchStatus.incomplete,
    );
    expect(
      engine(CategoryMatch(id('food'))).evaluate(ship('s'), cargo()).status,
      CargoMatchStatus.incomplete,
    );
  });

  test('Hidden rules still reject and safe player projections reveal only authorized data', () {
    final visible = ColorMatch(id('red'));
    final secret = CategoryMatch(id('medical'));
    final e = CargoMatchingEngine(
      catalog([
        MatchCondition(id: id('visible'), expression: visible),
        MatchCondition(
          id: id('secret'),
          expression: secret,
          visibility: MatchVisibility.hidden,
          hintId: id('hint.special'),
        ),
        MatchCondition(
          id: id('hinted'),
          expression: FeatureMatch(id('cold')),
          visibility: MatchVisibility.hinted,
          hintId: id('hint.cold'),
        ),
      ]),
    );
    final s = ship(
      's',
      rules: ['visible', 'secret', 'hinted'],
      combination: MatchCombination.all,
    );
    final result = e.evaluate(
      s,
      cargo(color: 'red', category: 'food', features: ['cold']),
    );
    expect(result.status, CargoMatchStatus.notMatched);
    expect(result.playerResult.hintIds, [id('hint.special')]);
    final view = e.playerView(s);
    expect(view.visibleConditions, [same(visible)]);
    expect(view.visibleConditions, isNot(contains(secret)));
    expect(view.hintIds, [id('hint.special'), id('hint.cold')]);
    expect(
      () => (result.playerResult as dynamic).issues,
      throwsNoSuchMethodError,
    );
    expect(
      () => (result.playerResult as dynamic).expression,
      throwsNoSuchMethodError,
    );
    expect(
      () => (view as dynamic).acceptanceConditionIds,
      throwsNoSuchMethodError,
    );
    expect(
      e
          .evaluate(
            s,
            cargo(color: 'red', category: 'medical', features: ['cold']),
          )
          .hintIds,
      isEmpty,
    );
    final noHint = CargoMatchingEngine(
      catalog([
        MatchCondition(
          id: id('rule'),
          expression: secret,
          visibility: MatchVisibility.hidden,
        ),
      ]),
    );
    expect(
      noHint.evaluate(ship('s'), cargo(category: 'food')).playerResult.hintIds,
      isEmpty,
    );
    expect(noHint.playerView(ship('s')).visibleConditions, isEmpty);
  });

  test('Catalog, expression, rule views and results are detached immutable snapshots', () {
    final colors = [id('red')];
    final children = <MatchExpression>[ColorMatch(id('red'))];
    final expression = CombinedMatch(
      combination: MatchCombination.all,
      children: children,
    );
    final conditions = [
      MatchCondition(
        id: id('rule'),
        expression: expression,
        hintId: id('hint'),
      ),
    ];
    final relations = [edge('apple', 'fruit')];
    final data = MatchingCatalog(
      colorIds: colors,
      sizeIds: [id('parcel')],
      conceptIds: [id('apple'), id('fruit')],
      relations: relations,
      conditions: conditions,
    );
    colors.clear();
    children.clear();
    conditions.clear();
    relations.clear();
    final e = CargoMatchingEngine(data);
    final result = e.evaluate(ship('s'), cargo(color: 'red'));
    expect(result.status, CargoMatchStatus.matched);
    expect(data.relates(id('apple'), id('fruit')), isTrue);
    expect(() => data.conditions.clear(), throwsUnsupportedError);
    expect(() => data.colorIds.clear(), throwsUnsupportedError);
    expect(() => data.relations.clear(), throwsUnsupportedError);
    for (final list in <List<dynamic>>[
      expression.children,
      result.issues,
      result.hintIds,
      result.playerResult.hintIds,
      e.playerView(ship('s')).visibleConditions,
      e.playerView(ship('s')).hintIds,
    ])
      expect(() => list.clear(), throwsUnsupportedError);
    MatchExpression nested = ColorMatch(id('red'));
    for (var i = 0; i < 1000; i++)
      nested = CombinedMatch(
        combination: MatchCombination.all,
        children: [nested],
      );
    expect(
      engine(nested).check(ship('s'), cargo(color: 'red')),
      CargoMatchingDecision.accepted,
    );
  });

  test('Real engine drives single, multiple, no-target and incomplete fleet decisions', () {
    final e = CargoMatchingEngine(
      catalog([
        MatchCondition(id: id('red'), expression: ColorMatch(id('red'))),
        MatchCondition(id: id('blue'), expression: ColorMatch(id('blue'))),
      ]),
    );
    final s = state(
      a: ship('red-ship', rules: ['red']),
      b: ship('blue-ship', rules: ['blue']),
    );
    final single = const ShipTargets().evaluate(
      s.fleet,
      cargo(color: 'red'),
      matching: e.check,
    );
    expect(single.decision, ShipTargetDecision.automatic);
    expect(single.automaticTarget!.ship.id, id('red-ship'));
    final multiple = state(
      a: ship('z', rules: ['red']),
      b: ship('a', rules: ['red']),
    );
    final choice = const ShipTargets().evaluate(
      multiple.fleet,
      cargo(color: 'red'),
      matching: e.check,
    );
    expect(choice.decision, ShipTargetDecision.playerChoice);
    expect(choice.validTargets.map((c) => c.ship.id.value), ['z', 'a']);
    expect(
      const ShipTargets()
          .evaluate(s.fleet, cargo(color: 'green'), matching: e.check)
          .decision,
      ShipTargetDecision.noTarget,
    );
    expect(
      const ShipTargets()
          .evaluate(s.fleet, cargo(), matching: e.check)
          .decision,
      ShipTargetDecision.incomplete,
    );
    final unknown = state(
      a: ship('red-ship', rules: ['red']),
      b: ship('unknown', rules: ['missing']),
    );
    expect(
      const ShipTargets()
          .evaluate(unknown.fleet, cargo(color: 'red'), matching: e.check)
          .decision,
      ShipTargetDecision.incomplete,
    );
  });

  test('A matching OR expression cannot override physical capacity, weight or open target policy', () {
    final e = engine(
      CombinedMatch(
        combination: MatchCombination.any,
        children: [ColorMatch(id('red')), CategoryMatch(id('medical'))],
      ),
    );
    for (final (target, selected, issue) in [
      (
        ship('s', units: 1),
        cargo(color: 'red', category: 'food', units: 2),
        CargoAcceptanceIssue.insufficientCapacity,
      ),
      (
        ship('s', weight: 1),
        cargo(color: 'red', category: 'food', weight: 2),
        CargoAcceptanceIssue.weightLimit,
      ),
    ]) {
      expect(e.check(target, selected), CargoMatchingDecision.accepted);
      final result = const CargoAcceptanceValidator().evaluate(
        target,
        selected,
        matching: e.check,
      );
      expect(result.issues, contains(issue));
      expect(result.isAccepted, isFalse);
    }
    final exact = const CargoAcceptanceValidator().evaluate(
      ship('s', weight: 2),
      cargo(color: 'red', category: 'food', weight: 2),
      matching: e.check,
    );
    expect(exact.isAccepted, isTrue);
    final over = ship(
      's',
      units: 6,
      target: 3,
      loaded: [cargo(name: 'loaded', color: 'red', category: 'food', units: 2)],
    );
    expect(
      const CargoAcceptanceValidator()
          .evaluate(
            over,
            cargo(color: 'red', category: 'food', units: 2),
            matching: e.check,
          )
          .decision,
      CargoAcceptanceDecision.requiresPolicy,
    );
  });

  test('Real matching commits wagon/ship flow atomically and preserves FIFO manifest and depot', () {
    final e = engine(ColorMatch(id('red')));
    final selected = cargo(color: 'red');
    final s = state(
      wagon: [selected],
      stored: [cargo(name: 'stored', color: 'red')],
      a: ship('s', units: 1),
      waiting: [ship('incoming')],
    );
    final service = CargoTransfers(matching: e.check, groups: independent);
    final result = service.execute(
      s,
      move(s, selected.id, const CargoDestination.ship()),
    );
    expect(result.isExecuted, isTrue);
    expect(result.state.cargoIds, s.cargoIds);
    expect(result.after!.isShipped, isTrue);
    expect(result.preventsUndo, isTrue);
    expect(
      result.shipFlow!.departures.single.ship.loadedCargo.single,
      same(selected),
    );
    expect(result.shipFlow!.arrivals.single.ship.id, id('incoming'));
    expect(result.trainFlow!.departedWagonIds, [id('wagon')]);
    expect(result.state.storage, same(s.storage));
    expect(result.state.fleet.activeShips.single.loadedCargo, isEmpty);
    expect(s.yard.sourceOf(selected.id)!.cargo, same(selected));
  });

  test('Real mismatch and invalid metadata preserve all transfer state and cannot create false depot permission', () {
    final e = engine(ColorMatch(id('red')));
    final service = CargoTransfers(matching: e.check, groups: independent);
    final s = state(
      wagon: [cargo(color: 'blue')],
      stored: [cargo(name: 'stored')],
      a: ship('s'),
      waiting: [ship('incoming')],
    );
    preserved(
      s,
      service.execute(s, move(s, id('cargo'), CargoDestination.ship(id('s')))),
      CargoTransferIssue.targetInvalid,
    );
    for (final selected in [cargo(), cargo(color: 'unknown')]) {
      final invalid = state(wagon: [selected], a: ship('s'));
      for (final destination in [
        const CargoDestination.ship(),
        CargoDestination.storage(id('storage')),
      ])
        preserved(
          invalid,
          service.execute(
            invalid,
            move(invalid, selected.id, destination, confirm: true),
          ),
          CargoTransferIssue.acceptanceIncomplete,
        );
    }
  });

  test('Real engine retains depot confirmation, GS03, LIFO and successful stored cargo loading', () {
    final e = engine(ColorMatch(id('red')));
    final service = CargoTransfers(matching: e.check, groups: independent);
    final s = state(
      wagon: [cargo(color: 'blue')],
      a: ship('s'),
    );
    expect(
      service.options(s, id('cargo')).decision,
      CargoMoveDecision.storageConfirmation,
    );
    preserved(
      s,
      service.execute(
        s,
        move(s, id('cargo'), CargoDestination.storage(id('storage'))),
      ),
      CargoTransferIssue.storageConfirmationRequired,
    );
    final stored = service.execute(
      s,
      move(
        s,
        id('cargo'),
        CargoDestination.storage(id('storage')),
        confirm: true,
      ),
    );
    expect(stored.isExecuted, isTrue);
    expect(stored.state.cargoIds, s.cargoIds);
    final good = state(
      wagon: [cargo(color: 'red')],
      a: ship('s'),
    );
    preserved(
      good,
      service.execute(
        good,
        move(
          good,
          id('cargo'),
          CargoDestination.storage(id('storage')),
          confirm: true,
        ),
      ),
      CargoTransferIssue.shipTargetAvailable,
    );
    final stack = state(
      stored: [
        cargo(name: 'bottom', color: 'red'),
        cargo(name: 'top', color: 'red'),
      ],
      a: ship('s'),
    );
    preserved(
      stack,
      service.execute(
        stack,
        move(stack, id('bottom'), const CargoDestination.ship()),
      ),
      CargoTransferIssue.storageNotTop,
    );
    final sent = service.execute(
      stack,
      move(stack, id('top'), const CargoDestination.ship()),
    );
    expect(sent.isExecuted, isTrue);
    expect(sent.state.storage.top!.id, id('bottom'));
    expect(sent.state.cargoIds, stack.cargoIds);
    final incompatible = state(
      stored: [cargo(color: 'blue')],
      a: ship('s'),
    );
    preserved(
      incompatible,
      service.execute(
        incompatible,
        move(incompatible, id('cargo'), const CargoDestination.ship()),
      ),
      CargoTransferIssue.noShipTarget,
    );
  });

  test('Real engine rechecks stale target and preserves explicit acceptance combination on atomic load', () {
    final e = engine(ColorMatch(id('red')));
    final service = CargoTransfers(matching: e.check, groups: independent);
    final s = state(
      wagon: [
        cargo(name: 'x', color: 'red'),
        cargo(name: 'y', color: 'red'),
      ],
      a: ship('s', units: 1, departure: [id('balance')]),
    );
    final stale = move(s, id('y'), CargoDestination.ship(id('s')));
    expect(
      service.options(s, id('y')).decision,
      CargoMoveDecision.automaticShip,
    );
    final first = service.execute(
      s,
      move(s, id('x'), const CargoDestination.ship()),
    );
    expect(first.isExecuted, isTrue);
    preserved(
      first.state,
      service.execute(first.state, stale),
      CargoTransferIssue.targetInvalid,
    );
    final both = CargoMatchingEngine(
      catalog([
        MatchCondition(id: id('red'), expression: ColorMatch(id('red'))),
        MatchCondition(id: id('blue'), expression: ColorMatch(id('blue'))),
      ]),
    );
    final any = state(
      wagon: [cargo(color: 'red')],
      a: ship('s', rules: ['red', 'blue'], combination: MatchCombination.any),
    );
    final loaded = CargoTransfers(
      matching: both.check,
      groups: independent,
    ).execute(any, move(any, id('cargo'), const CargoDestination.ship()));
    expect(loaded.isExecuted, isTrue);
    expect(
      loaded.state.fleet.activeShips.single.acceptanceCombination,
      MatchCombination.any,
    );
  });

  test('Ship retrieval remains separate from matching and cannot bypass group safety or rights', () {
    final e = engine(ColorMatch(id('red')));
    final s = state(
      a: ship('s', loaded: [cargo(color: 'blue')]),
    );
    final command = move(
      s,
      id('cargo'),
      CargoDestination.storage(id('storage')),
    );
    final service = CargoTransfers(matching: e.check, groups: independent);
    final retrieved = service.execute(s, command);
    expect(retrieved.isExecuted, isTrue);
    expect(retrieved.retrievalsSpent, 1);
    expect(retrieved.state.cargoIds, s.cargoIds);
    preserved(
      s,
      CargoTransfers(matching: e.check).execute(s, command),
      CargoTransferIssue.groupNotEvaluated,
    );
    preserved(
      s,
      CargoTransfers(
        matching: e.check,
        groups: (c) => CargoGroupStatus.linked,
      ).execute(s, command),
      CargoTransferIssue.linkedCargoNotRetrievable,
    );
    final noRights = state(
      a: ship('s', loaded: [cargo(color: 'blue')]),
      rights: 0,
    );
    preserved(
      noRights,
      service.execute(
        noRights,
        move(noRights, id('cargo'), CargoDestination.storage(id('storage'))),
      ),
      CargoTransferIssue.noRetrievalRights,
    );
  });
}
