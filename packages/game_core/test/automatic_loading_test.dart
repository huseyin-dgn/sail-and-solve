import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

// Fixture values only; there is no production size or weight table.
CargoSize size(String id, int units, num weight) =>
    CargoSize(id: EntityId(id), capacityUnits: units, weight: weight);
CargoContainer item(
  String id,
  CargoSize size, {
  String? sourceWagon = 'source',
}) => CargoContainer(
  id: EntityId(id),
  size: size,
  properties: CargoProperties(),
  sourceWagonId: sourceWagon == null ? null : EntityId(sourceWagon),
);
Ship ship({
  int units = 6,
  num maxWeight = 20,
  Iterable<CargoContainer> cargo = const [],
  Iterable<EntityId> conditions = const [],
}) => Ship(
  id: EntityId('ship'),
  capacity: ShipCapacity(totalUnits: units, maxWeight: maxWeight),
  loadedCargo: cargo,
  acceptanceConditionIds: conditions,
);
const validator = CargoAcceptanceValidator();
const loading = CargoLoading();

void main() {
  test(
    'An inconsistent candidate pool cannot make an empty ship look eligible',
    () {
      final originalSize = size('shared', 1, 2);
      final loaded = item('loaded', originalSize);
      final first = Ship(
        id: EntityId('first'),
        capacity: ShipCapacity(totalUnits: 6, maxWeight: 20),
        loadedCargo: [loaded],
      );
      final empty = Ship(
        id: EntityId('empty'),
        capacity: ShipCapacity(totalUnits: 6, maxWeight: 20),
      );
      final selected = item('selected', size('shared', 2, 3));
      final results = validator.evaluateCandidates([first, empty], selected);
      expect(
        results.every(
          (result) => result.acceptance.issues.contains(
            CargoAcceptanceIssue.invalidData,
          ),
        ),
        isTrue,
      );
      expect(empty.loadedCargo, isEmpty);
      final duplicate = Ship(
        id: EntityId('duplicate'),
        capacity: first.capacity,
        loadedCargo: [loaded],
      );
      expect(
        () => validator.evaluateCandidates([first, duplicate], selected),
        throwsArgumentError,
      );
      final conflict = Ship(
        id: EntityId('conflict'),
        capacity: first.capacity,
        loadedCargo: [selected],
      );
      expect(
        () => validator.evaluateCandidates([
          first,
          conflict,
        ], item('other', originalSize)),
        throwsArgumentError,
      );
    },
  );

  test('Nonrepresentable aggregate weights are rejected rather than accepted as data', () {
    final a = item('a', size('huge', 1, 1e308));
    final b = item('b', size('huge', 1, 1e308));
    expect(
      () => ship(maxWeight: double.maxFinite, cargo: [a, b]),
      throwsArgumentError,
    );
    final original = ship(maxWeight: double.maxFinite, cargo: [a]);
    expect(loading.tryLoad(original, b).acceptance.issues, [
      CargoAcceptanceIssue.weightLimit,
    ]);
    expect(original.loadedCargo, [a]);
  });
  test(
    'Sizes are level-authored, arbitrary and provide both units and weight',
    () {
      final configured = size('custom-large', 8, 2.5);
      final cargo = item('c', configured);
      expect(cargo.capacityUnits, 8);
      expect(cargo.weight, 2.5);
      expect(cargo.size, size('custom-large', 8, 2.5));
      expect(configured.hashCode, size('custom-large', 8, 2.5).hashCode);
      expect(validator.evaluate(ship(units: 10), cargo).isAccepted, isTrue);
      for (final invalid in [0, -1]) {
        expect(() => size('bad', invalid, 1), throwsArgumentError);
        expect(
          () => ShipCapacity(totalUnits: invalid, maxWeight: 1),
          throwsArgumentError,
        );
        expect(
          () => TemporaryStorage(id: EntityId('store'), capacity: invalid),
          throwsArgumentError,
        );
      }
    },
  );

  test('Used and remaining capacity are derived from mixed sizes', () {
    final a = item('a', size('two', 2, 4));
    final b = item('b', size('one', 1, 2));
    final original = ship(cargo: [a, b]);
    expect(original.totalCapacity, 6);
    expect(original.usedCapacity, 3);
    expect(original.remainingCapacity, 3);
    expect(original.totalWeight, 6);
    expect(original.remainingWeight, 14);
    expect(original.capacityTargetReached, isFalse);
    expect(
      validator.evaluate(original, item('c', size('three', 3, 3))).isAccepted,
      isTrue,
    );
    expect(validator.evaluate(original, item('d', size('four', 4, 1))).issues, [
      CargoAcceptanceIssue.insufficientCapacity,
    ]);
  });

  test(
    'Exact capacity and exact weight are allowed; fullness is not departure',
    () {
      final original = ship(
        units: 6,
        maxWeight: 9,
        cargo: [item('a', size('half', 3, 4))],
      );
      final result = loading.tryLoad(original, item('b', size('other', 3, 5)));
      expect(result.acceptance.isAccepted, isTrue);
      expect(result.ship!.remainingCapacity, 0);
      expect(result.ship!.remainingWeight, 0);
      expect(result.ship!.capacityTargetReached, isTrue);
      expect(original.loadedCargo.length, 1);
      expect(result.ship!.loadedCargo.length, 2);
      expect(result.ship!.loadedCargo.last.sourceWagonId, EntityId('source'));
      final weightOnly = loading
          .tryLoad(ship(units: 8, maxWeight: 4), item('x', size('small', 1, 4)))
          .ship!;
      expect(weightOnly.remainingWeight, 0);
      expect(weightOnly.capacityTargetReached, isFalse);
    },
  );

  test(
    'Capacity and weight fail independently and both reasons are meaningful',
    () {
      final original = ship(units: 3, maxWeight: 5);
      expect(
        validator.evaluate(original, item('a', size('heavy', 1, 6))).issues,
        [CargoAcceptanceIssue.weightLimit],
      );
      expect(
        validator.evaluate(original, item('b', size('big', 4, 1))).issues,
        [CargoAcceptanceIssue.insufficientCapacity],
      );
      expect(
        validator.evaluate(original, item('c', size('both', 4, 6))).issues,
        [
          CargoAcceptanceIssue.insufficientCapacity,
          CargoAcceptanceIssue.weightLimit,
        ],
      );
      expect(
        () => ship(units: 1, cargo: [item('a', size('two', 2, 1))]),
        throwsArgumentError,
      );
      expect(
        () => ship(maxWeight: 1, cargo: [item('a', size('heavy', 1, 2))]),
        throwsArgumentError,
      );
    },
  );

  test(
    'Rejected or unevaluated loading returns the untouched original ship',
    () {
      final original = ship(cargo: [item('a', size('one', 1, 2))]);
      final source = item('b', size('too-large', 7, 1));
      final sourceWagon = Wagon(id: EntityId('source'), cargo: [source]);
      final result = loading.tryLoad(original, source);
      expect(result.ship, same(original));
      expect(original.loadedCargo.single.id, EntityId('a'));
      expect(source.sourceWagonId, EntityId('source'));
      expect(source.capacityUnits, 7);
      expect(sourceWagon.cargo.single, same(source));
      expect(
        validator.evaluate(original, item('a', size('one', 1, 2))).issues,
        [CargoAcceptanceIssue.duplicateCargoId],
      );
      expect(
        () => ship(
          cargo: [item('a', size('one', 1, 2)), item('a', size('one', 1, 2))],
        ),
        throwsArgumentError,
      );
      expect(validator.evaluate(null, source).issues, [
        CargoAcceptanceIssue.invalidData,
      ]);
      expect(validator.evaluate(original, null).issues, [
        CargoAcceptanceIssue.invalidData,
      ]);
    },
  );

  test('Conflicting definitions for a size ID are invalid data', () {
    final a = item('a', size('shared', 1, 2), sourceWagon: null);
    final b = item('b', size('shared', 2, 3), sourceWagon: null);
    expect(() => ship(cargo: [a, b]), throwsArgumentError);
    expect(() => Wagon(id: EntityId('w'), cargo: [a, b]), throwsArgumentError);
    expect(
      () => TemporaryStorage(id: EntityId('s'), capacity: 10, cargo: [a, b]),
      throwsArgumentError,
    );
    expect(
      () => Train(
        id: EntityId('t'),
        wagons: [
          Wagon(id: EntityId('w1'), cargo: [a]),
          Wagon(id: EntityId('w2'), cargo: [b]),
        ],
      ),
      throwsArgumentError,
    );
    final original = ship(cargo: [a]);
    expect(validator.evaluate(original, b).issues, [
      CargoAcceptanceIssue.invalidData,
    ]);
    expect(loading.tryLoad(original, b).ship, same(original));
  });

  test('Matching is explicitly deferred until a real checker is attached', () {
    final rules = [EntityId('authored-composite-rule')];
    final original = ship(conditions: rules);
    final cargo = item('a', size('one', 1, 2));
    final deferred = loading.tryLoad(original, cargo);
    expect(
      deferred.acceptance.decision,
      CargoAcceptanceDecision.requiresMatching,
    );
    expect(deferred.acceptance.issues, [
      CargoAcceptanceIssue.matchingNotEvaluated,
    ]);
    expect(deferred.ship, same(original));
    expect(
      loading
          .tryLoad(
            original,
            cargo,
            matching: (_, _) => CargoMatchingDecision.rejected,
          )
          .acceptance
          .issues,
      [CargoAcceptanceIssue.matchingRejected],
    );
    var calls = 0;
    final accepted = loading.tryLoad(
      original,
      cargo,
      matching: (s, c) {
        calls++;
        expect(s, same(original));
        expect(c, same(cargo));
        return CargoMatchingDecision.accepted;
      },
    );
    expect(calls, 1);
    expect(accepted.ship!.loadedCargo.single, same(cargo));
    expect(accepted.ship!.acceptanceConditionIds, rules);
    expect(
      validator
          .evaluate(
            original,
            cargo,
            matching: (_, _) => CargoMatchingDecision.deferred,
          )
          .decision,
      CargoAcceptanceDecision.requiresMatching,
    );
    validator.evaluate(
      original,
      item('big', size('big', 7, 1)),
      matching: (_, _) {
        fail('Basic failures must not invoke matching.');
      },
    );
  });

  test(
    'Candidate evaluation finds all admissible ships without choosing a target',
    () {
      final cargo = item('a', size('two', 2, 2));
      final first = Ship(
        id: EntityId('z'),
        capacity: ShipCapacity(totalUnits: 3, maxWeight: 5),
      );
      final second = Ship(
        id: EntityId('a'),
        capacity: ShipCapacity(totalUnits: 3, maxWeight: 5),
      );
      final full = Ship(
        id: EntityId('full'),
        capacity: ShipCapacity(totalUnits: 1, maxWeight: 5),
      );
      final candidates = validator.evaluateCandidates([
        first,
        full,
        second,
      ], cargo);
      expect(
        candidates
            .where((c) => c.acceptance.isAccepted)
            .map((c) => c.ship.id.value),
        ['z', 'a'],
      );
      expect(first.loadedCargo, isEmpty);
      expect(second.loadedCargo, isEmpty);
      final reversed = validator.evaluateCandidates([second, first], cargo);
      expect(reversed.map((c) => c.ship.id.value), ['a', 'z']);
      expect(() => candidates.clear(), throwsUnsupportedError);
      expect(
        () => validator.evaluateCandidates([first, first], cargo),
        throwsArgumentError,
      );
    },
  );

  test('Ship, property sets and acceptance results are deeply immutable', () {
    final features = [EntityId('fragile')];
    final properties = CargoProperties(
      wordId: EntityId('semantic-term'),
      featureIds: features,
    );
    features.clear();
    expect(properties.featureIds, {EntityId('fragile')});
    expect(() => properties.featureIds.clear(), throwsUnsupportedError);
    expect(
      properties,
      CargoProperties(
        wordId: EntityId('semantic-term'),
        featureIds: [EntityId('fragile')],
      ),
    );
    expect(
      properties.hashCode,
      CargoProperties(
        wordId: EntityId('semantic-term'),
        featureIds: [EntityId('fragile')],
      ).hashCode,
    );
    final cargo = [item('a', size('one', 1, 1))];
    final rules = [EntityId('rule')];
    final original = ship(cargo: cargo, conditions: rules);
    cargo.clear();
    rules.clear();
    expect(original.usedCapacity, 1);
    expect(original.acceptanceConditionIds.length, 1);
    expect(() => original.loadedCargo.clear(), throwsUnsupportedError);
    expect(
      () => original.acceptanceConditionIds.clear(),
      throwsUnsupportedError,
    );
    final reasons = [CargoAcceptanceIssue.invalidData];
    final result = CargoAcceptanceResult.rejected(reasons);
    reasons.clear();
    expect(result.issues, [CargoAcceptanceIssue.invalidData]);
    expect(() => result.issues.clear(), throwsUnsupportedError);
  });

  test('Storage uses the same units, independent of container count', () {
    final original = TemporaryStorage(
      id: EntityId('s'),
      capacity: 6,
      cargo: [item('a', size('two', 2, 2)), item('b', size('one', 1, 1))],
    );
    expect(original.usedCapacity, 3);
    expect(original.remainingCapacity, 3);
    expect(original.cargo.last.id, EntityId('b'));
    expect(
      () => TemporaryStorage(
        id: EntityId('s'),
        capacity: 2,
        cargo: [item('a', size('three', 3, 1))],
      ),
      throwsArgumentError,
    );
  });

  test('Wagon visibility and blocker declarations remain independent', () {
    final blockedBy = [EntityId('a')];
    final declarations = [
      WagonCargoAccess(
        cargoId: EntityId('b'),
        isVisible: true,
        blockedBy: blockedBy,
      ),
      WagonCargoAccess(cargoId: EntityId('a'), isVisible: true),
    ];
    final w = Wagon(
      id: EntityId('source'),
      cargo: [item('a', size('one', 1, 1)), item('b', size('one', 1, 1))],
      access: declarations,
    );
    declarations.clear();
    blockedBy.clear();
    expect(w.gridSize, isNull);
    expect(w.accessFor(EntityId('b'))!.isVisible, isTrue);
    expect(w.accessFor(EntityId('b'))!.blockedBy, {EntityId('a')});
    expect(w.accessFor(EntityId('a'))!.isVisible, isTrue);
    expect(
      () => w.accessFor(EntityId('b'))!.blockedBy.clear(),
      throwsUnsupportedError,
    );
    expect(() => w.access.clear(), throwsUnsupportedError);
    expect(
      () => WagonCargoAccess(
        cargoId: EntityId('a'),
        isVisible: true,
        blockedBy: [EntityId('a')],
      ),
      throwsArgumentError,
    );
    expect(
      () => Wagon(
        id: EntityId('w'),
        access: [
          WagonCargoAccess(cargoId: EntityId('missing'), isVisible: true),
        ],
      ),
      throwsArgumentError,
    );
  });
}
