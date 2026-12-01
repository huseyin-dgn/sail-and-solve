import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

// Arbitrary test data; these numbers are not a size/weight or balancing table.
CargoContainer cargo(
  String id, {
  num weight = 5,
  CargoRotation rotation = CargoRotation.degrees0,
}) => CargoContainer(
  id: EntityId(id),
  size: GridSize(width: 2, height: 3),
  properties: CargoProperties(
    colorId: EntityId('color-a'),
    categoryId: EntityId('category-a'),
  ),
  weight: weight,
  rotation: rotation,
);
Wagon wagon(String id, Iterable<CargoContainer> items) => Wagon(
  id: EntityId(id),
  gridSize: GridSize(width: 6, height: 8),
  cargo: items,
);

void main() {
  group('Identity', () {
    test('IDs preserve valid opaque text and compare by value', () {
      for (final value in ['cargo-1', 'yük-01', '船', 'cargo A']) {
        final id = EntityId(value);
        expect(id.value, value);
        expect(id.toString(), value);
        expect(id, EntityId(value));
        expect(id.hashCode, EntityId(value).hashCode);
      }
      expect({EntityId('a'), EntityId('a'), EntityId('A')}.length, 2);
      expect(EntityId('a'), isNot('a'));
    });
    test('Empty, padded and control-character IDs are rejected', () {
      for (final value in [
        '',
        ' ',
        '\t',
        ' cargo',
        'cargo ',
        'a\nb',
        'a\x00b',
        'a\x7Fb',
      ]) {
        expect(() => EntityId(value), throwsArgumentError, reason: value);
      }
    });
  });

  group('Grid and orientation', () {
    test('Dimensions use positive cell counts and value equality', () {
      final size = GridSize(width: 2, height: 3);
      expect(size, GridSize(width: 2, height: 3));
      expect(size.hashCode, GridSize(width: 2, height: 3).hashCode);
      expect(size, isNot(GridSize(width: 3, height: 2)));
      expect(GridSize(width: 1, height: 1).width, 1);
      for (final invalid in [0, -1, -100]) {
        expect(() => GridSize(width: invalid, height: 1), throwsArgumentError);
        expect(() => GridSize(width: 1, height: invalid), throwsArgumentError);
      }
    });
    test('Coordinates are zero-based, nonnegative local values', () {
      final origin = GridPosition(column: 0, row: 0);
      expect(origin, GridPosition(column: 0, row: 0));
      expect(origin.hashCode, GridPosition(column: 0, row: 0).hashCode);
      expect(origin, isNot(GridPosition(column: 0, row: 1)));
      expect(GridPosition(column: 5, row: 7).row, 7);
      expect(() => GridPosition(column: -1, row: 0), throwsArgumentError);
      expect(() => GridPosition(column: 0, row: -1), throwsArgumentError);
    });
    test(
      'All four orientations preserve base data and swap axes only as needed',
      () {
        final size = GridSize(width: 2, height: 3);
        expect(size.rotated(CargoRotation.degrees0), size);
        expect(
          size.rotated(CargoRotation.degrees90),
          GridSize(width: 3, height: 2),
        );
        expect(size.rotated(CargoRotation.degrees180), size);
        expect(
          size.rotated(CargoRotation.degrees270),
          GridSize(width: 3, height: 2),
        );
        var turned = size;
        for (var i = 0; i < 4; i++) {
          turned = turned.rotated(CargoRotation.degrees90);
        }
        expect(turned, size);
        final item = cargo('a', rotation: CargoRotation.degrees90);
        expect(item.size, size);
        expect(item.rotation, CargoRotation.degrees90);
      },
    );
  });

  test('Cargo properties retain logical IDs and value equality', () {
    const absent = CargoProperties();
    expect(absent.colorId, isNull);
    expect(absent.categoryId, isNull);
    expect(absent, isNot(cargo('a').properties));
    final properties = cargo('a').properties;
    final other = CargoProperties(
      colorId: EntityId('color-a'),
      categoryId: EntityId('category-a'),
    );
    expect(properties, other);
    expect(properties.hashCode, other.hashCode);
    expect(
      properties,
      isNot(
        CargoProperties(
          colorId: EntityId('color-b'),
          categoryId: EntityId('category-a'),
        ),
      ),
    );
  });

  for (final value in [
    0,
    -1,
    double.nan,
    double.infinity,
    double.negativeInfinity,
  ]) {
    test('Invalid weight/capacity $value is rejected at construction', () {
      expect(() => cargo('a', weight: value), throwsArgumentError);
      expect(
        () => ShipCapacity(
          gridSize: GridSize(width: 1, height: 1),
          maxWeight: value,
        ),
        throwsArgumentError,
      );
      expect(
        () => TemporaryStorage(id: EntityId('store'), capacity: value),
        throwsArgumentError,
      );
    });
  }
  test('Positive finite data defines cargo, ship, capacity and fixed-point identity', () {
    for (final value in [1, 2.5, 100]) {
      final item = cargo('a', weight: value);
      final capacity = ShipCapacity(
        gridSize: GridSize(width: 4, height: 5),
        maxWeight: value,
      );
      final ship = Ship(id: EntityId('ship'), capacity: capacity);
      final point = LoadingPoint(id: EntityId('dock-a'));
      expect(item.weight, value);
      expect(ship.id, EntityId('ship'));
      expect(ship.capacity.maxWeight, value);
      expect(ship.capacity.gridSize, GridSize(width: 4, height: 5));
      expect(point.id, EntityId('dock-a'));
      expect(
        TemporaryStorage(id: EntityId('store'), capacity: value).capacity,
        value,
      );
    }
  });

  test('Snapshots detach from input lists and preserve wagon/cargo order', () {
    final first = cargo('a');
    final second = cargo('b');
    final items = [first, second];
    final w = wagon('w1', items);
    final storage = TemporaryStorage(
      id: EntityId('store'),
      capacity: 20,
      cargo: items,
    );
    final wagons = [w, wagon('w2', [])];
    final train = Train(id: EntityId('train'), wagons: wagons);
    items.clear();
    wagons.clear();
    expect(w.cargo.map((c) => c.id.value), ['a', 'b']);
    expect(storage.cargo.map((c) => c.id.value), ['a', 'b']);
    expect(storage.cargo.last.id.value, 'b');
    expect(train.wagons.map((w) => w.id.value), ['w1', 'w2']);
    expect(() => w.cargo.add(first), throwsUnsupportedError);
    expect(() => w.cargo[0] = second, throwsUnsupportedError);
    expect(() => storage.cargo.removeLast(), throwsUnsupportedError);
    expect(() => storage.cargo.clear(), throwsUnsupportedError);
    expect(() => train.wagons.add(w), throwsUnsupportedError);
    expect(() => train.wagons[0] = wagon('new', []), throwsUnsupportedError);
  });

  test('Equal IDs on distinct objects cannot duplicate ownership', () {
    expect(() => wagon('w', [cargo('a'), cargo('a')]), throwsArgumentError);
    expect(
      () => TemporaryStorage(
        id: EntityId('store'),
        capacity: 20,
        cargo: [cargo('a'), cargo('a')],
      ),
      throwsArgumentError,
    );
    expect(
      () => Train(id: EntityId('t'), wagons: [wagon('w', []), wagon('w', [])]),
      throwsArgumentError,
    );
    expect(
      () => Train(
        id: EntityId('t'),
        wagons: [
          wagon('w1', [cargo('a')]),
          wagon('w2', [cargo('a')]),
        ],
      ),
      throwsArgumentError,
    );
    expect(
      Train(
        id: EntityId('t'),
        wagons: [
          wagon('w1', [cargo('a')]),
          wagon('w2', [cargo('b')]),
        ],
      ).wagons.length,
      2,
    );
  });

  test('Model fields and their nested values cannot be reassigned', () {
    final item = cargo('a');
    final w = wagon('w', [item]);
    final t = Train(id: EntityId('t'), wagons: [w]);
    final capacity = ShipCapacity(
      gridSize: GridSize(width: 3, height: 4),
      maxWeight: 20,
    );
    final ship = Ship(id: EntityId('ship'), capacity: capacity);
    final point = LoadingPoint(id: EntityId('point'));
    final storage = TemporaryStorage(
      id: EntityId('store'),
      capacity: 20,
      cargo: [item],
    );
    final position = GridPosition(column: 1, row: 2);
    final attempts = <void Function()>[
      () => (item.id as dynamic).value = 'changed',
      () => (item.size as dynamic).width = 99,
      () => (position as dynamic).row = 99,
      () => (item.properties as dynamic).colorId = EntityId('other'),
      () => (item as dynamic).weight = 99,
      () => (w as dynamic).cargo = <CargoContainer>[],
      () => (t as dynamic).wagons = <Wagon>[],
      () => (capacity as dynamic).maxWeight = 99,
      () => (ship as dynamic).capacity = capacity,
      () => (point as dynamic).id = EntityId('other'),
      () => (storage as dynamic).capacity = 99,
    ];
    for (final attempt in attempts) {
      expect(attempt, throwsA(isA<NoSuchMethodError>()));
    }
    expect(item.weight, 5);
    expect(t.wagons.single.cargo.single.id, EntityId('a'));
  });

  test('Enums expose the agreed modes and difficulty names only', () {
    expect(GameMode.values.map((v) => v.name), ['journey', 'endless']);
    expect(Difficulty.values.map((v) => v.name), [
      'easy',
      'medium',
      'hard',
      'expert',
    ]);
  });
}
