import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

final profile = ArenaProfile(
  size: GridSize(width: 100, height: 100),
  layerLimit: 5,
  difficultyKey: 'physical-test',
);

PhysicalCargoPlacement box(
  String id,
  int x,
  int y,
  int w,
  int h, {
  int layer = 0,
}) => PhysicalCargoPlacement(
  cargoId: EntityId(id),
  layer: layer,
  footprint: PhysicalFootprint(
    origin: PhysicalPoint(x, y),
    longAxis: PhysicalPoint(w, 0),
    sideAxis: PhysicalPoint(0, h),
  ),
);

PhysicalCargoPlacement diagonal(String id, {int layer = 0}) =>
    PhysicalCargoPlacement(
      cargoId: EntityId(id),
      layer: layer,
      footprint: PhysicalFootprint(
        origin: const PhysicalPoint(20, 10),
        longAxis: const PhysicalPoint(10, 10),
        sideAxis: const PhysicalPoint(-10, 10),
      ),
    );

PhysicalArenaGeometry validate(List<PhysicalCargoPlacement> items) =>
    PhysicalArenaGeometry(profile: profile, placements: items);

Matcher issue(PhysicalArenaIssue issue) => throwsA(
  isA<PhysicalArenaException>().having((e) => e.issue, 'issue', issue),
);

void main() {
  test('two supports cover a larger upper footprint exactly', () {
    final g = validate([
      box('upper', 10, 10, 20, 10, layer: 1),
      box('right', 20, 10, 10, 10),
      box('left', 10, 10, 10, 10),
    ]);
    expect(g.supports[EntityId('upper')], [
      EntityId('left'),
      EntityId('right'),
    ]);
    expect(g.supports[EntityId('left')], isEmpty);
  });

  test('one-unit unsupported strip rejects upper cargo', () {
    expect(
      () => validate([
        box('lower', 10, 10, 19, 10),
        box('upper', 10, 10, 20, 10, layer: 1),
      ]),
      issue(PhysicalArenaIssue.unsupportedFootprint),
    );
  });

  test('interior support gap is rejected', () {
    expect(
      () => validate([
        box('left', 10, 10, 9, 10),
        box('right', 20, 10, 10, 10),
        box('upper', 10, 10, 20, 10, layer: 1),
      ]),
      issue(PhysicalArenaIssue.unsupportedFootprint),
    );
  });

  test('floating or skipped layer rejected', () {
    expect(
      () => validate([box('upper', 10, 10, 10, 10, layer: 1)]),
      issue(PhysicalArenaIssue.unsupportedFootprint),
    );
    expect(
      () => validate([
        box('lower', 10, 10, 10, 10),
        box('upper', 10, 10, 10, 10, layer: 2),
      ]),
      issue(PhysicalArenaIssue.unsupportedFootprint),
    );
  });

  test('edge and corner contact legal, positive overlap rejected', () {
    validate([
      box('a', 0, 0, 10, 10),
      box('b', 10, 0, 10, 10),
      box('c', 20, 10, 10, 10),
    ]);
    expect(
      () => validate([box('a', 0, 0, 10, 10), box('b', 9, 0, 10, 10)]),
      issue(PhysicalArenaIssue.sameLayerOverlap),
    );
  });

  test('diagonal footprint is covered by union of axis-aligned supports', () {
    final g = validate([
      box('left', 10, 10, 10, 20),
      box('right', 20, 10, 10, 20),
      diagonal('upper', layer: 1),
    ]);
    expect(g.supports[EntityId('upper')], hasLength(2));
  });

  test('diagonal clipping detects unsupported corner', () {
    expect(
      () =>
          validate([box('lower', 11, 10, 19, 20), diagonal('upper', layer: 1)]),
      issue(PhysicalArenaIssue.unsupportedFootprint),
    );
  });

  test('diagonal support with fractional intersection area', () {
    final g = validate([
      box('left', 16, 10, 3, 11),
      box('right', 19, 10, 7, 11),
      PhysicalCargoPlacement(
        cargoId: EntityId('upper'),
        layer: 1,
        footprint: PhysicalFootprint(
          origin: const PhysicalPoint(20, 10),
          longAxis: const PhysicalPoint(6, 8),
          sideAxis: const PhysicalPoint(-4, 3),
        ),
      ),
    ]);
    expect(g.supports[EntityId('upper')], hasLength(2));
  });

  test('axis-aligned cargo supported by diagonal footprint', () {
    final g = validate([
      diagonal('lower'),
      box('upper', 17, 17, 6, 6, layer: 1),
    ]);
    expect(g.supports[EntityId('upper')], [EntityId('lower')]);
  });

  test('diagonal bounding boxes can overlap without physical overlap', () {
    validate([diagonal('a'), box('b', 10, 10, 3, 3)]);
    expect(
      () => validate([diagonal('a'), box('b', 19, 19, 2, 2)]),
      issue(PhysicalArenaIssue.sameLayerOverlap),
    );
  });

  test('full footprint must be within usable region', () {
    final narrow = ArenaProfile(
      size: GridSize(width: 100, height: 100),
      layerLimit: 5,
      difficultyKey: 'narrow',
      usableRegions: [
        const ArenaRegion(column: 0, row: 0, width: 20, length: 50),
        const ArenaRegion(column: 20, row: 0, width: 20, length: 50),
      ],
    );
    expect(
      () => PhysicalArenaGeometry(profile: narrow, placements: [diagonal('a')]),
      issue(PhysicalArenaIssue.outsideArena),
    );
  });

  test('rejects duplicate identities and invalid layers', () {
    expect(
      () => validate([box('a', 0, 0, 5, 5), box('a', 10, 0, 5, 5)]),
      issue(PhysicalArenaIssue.duplicateCargo),
    );
    expect(
      () => validate([box('a', 0, 0, 5, 5, layer: 5)]),
      issue(PhysicalArenaIssue.invalidLayer),
    );
  });

  test('rejects malformed axes and excessive coordinates', () {
    expect(
      () => PhysicalFootprint(
        origin: const PhysicalPoint(0, 0),
        longAxis: const PhysicalPoint(10, 0),
        sideAxis: const PhysicalPoint(1, 10),
      ),
      throwsArgumentError,
    );
    expect(() => box('a', 100001, 0, 5, 5), throwsArgumentError);
  });

  test('result immutable and support order independent of input', () {
    final items = [
      box('b', 20, 10, 10, 10),
      box('a', 10, 10, 10, 10),
      box('c', 10, 10, 20, 10, layer: 1),
    ];
    final g = validate(items);
    expect(g.supports, validate(items.reversed.toList()).supports);
    expect(() => g.placements.clear(), throwsUnsupportedError);
    expect(() => g.supports[EntityId('c')]!.clear(), throwsUnsupportedError);
  });

  test(
    'safety ceiling rejects excess input without validating all entries',
    () {
      expect(
        () => PhysicalArenaGeometry(
          profile: profile,
          placements: List.generate(
            PhysicalArenaGeometry.maximumPlacements + 1,
            (i) => box('a$i', 0, 0, 1, 1),
          ),
        ),
        issue(PhysicalArenaIssue.placementBudget),
      );
    },
  );
}
