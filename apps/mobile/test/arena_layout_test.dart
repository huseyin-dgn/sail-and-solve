import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/development/arena_layout.dart';
import 'package:mobile/development/dense_arena_levels.dart';

ArenaPlacement copy(
  ArenaPlacement p, {
  GridPosition? anchor,
  int? layer,
  int? order,
  CargoRotation? rotation,
}) => ArenaPlacement(
  cargoId: p.cargoId,
  anchor: anchor ?? p.anchor,
  layer: layer ?? p.layer,
  footprint: p.footprint,
  visualHeight: p.visualHeight,
  rotation: rotation ?? p.rotation,
  drawOrder: order ?? p.drawOrder,
);
GameConfiguration metadata(DenseArenaLevel level, ArenaPlacement changed) {
  final initial = level.configuration.initialTransfer;
  final yard = TrainYard(
    trains: [
      for (final t in initial.yard.trains)
        Train(
          id: t.id,
          flowPolicy: t.flowPolicy,
          wagons: [
            for (final w in t.wagons)
              Wagon(
                id: w.id,
                gridSize: w.gridSize,
                cargo: w.cargo,
                access: [
                  for (final a in w.access)
                    WagonCargoAccess(
                      cargoId: a.cargoId,
                      blockedBy: a.blockedBy,
                      position: a.cargoId == changed.cargoId
                          ? changed.anchor
                          : a.position,
                      layer: a.cargoId == changed.cargoId
                          ? changed.layer
                          : a.layer,
                    ),
                ],
              ),
          ],
        ),
    ],
  );
  return GameConfiguration(
    id: level.configuration.id,
    mode: GameMode.journey,
    matchingCatalog: level.configuration.matching.catalog,
    initialTransfer: CargoTransferState(
      yard: yard,
      fleet: initial.fleet,
      storage: initial.storage,
      remainingRetrievals: initial.remainingRetrievals,
    ),
  );
}

void main() {
  final level = DenseArenaExamples.build(ArenaExample.hard),
      p = level.layout.placements.first;
  Matcher issue(ArenaLayoutIssue value) => throwsA(
    isA<ArenaLayoutException>().having((e) => e.issue, 'issue', value),
  );
  test('Geometry supports four orientations and height without changing cargo capacity', () {
    for (final r in CargoRotation.values) {
      final q = copy(p, rotation: r);
      expect(q.width, r.swapsAxes ? p.footprint.height : p.footprint.width);
      expect(
        q.height,
        (r.swapsAxes ? p.footprint.width : p.footprint.height) + p.visualHeight,
      );
    }
    expect(
      level.configuration.initialTransfer
          .locate(p.cargoId)!
          .cargo
          .capacityUnits,
      1,
    );
  });
  test('Visual lists and index are immutable', () {
    expect(() => level.layout.placements.clear(), throwsUnsupportedError);
    expect(() => level.layout.backToFront.clear(), throwsUnsupportedError);
    expect(() => level.layout.byId.clear(), throwsUnsupportedError);
  });
  test('Duplicate and missing placements are rejected', () {
    expect(
      () => ArenaLayout(
        size: level.layout.size,
        placements: [...level.layout.placements, p],
        configuration: level.configuration,
      ),
      issue(ArenaLayoutIssue.duplicateCargo),
    );
    expect(
      () => ArenaLayout(
        size: level.layout.size,
        placements: level.layout.placements.skip(1),
        configuration: level.configuration,
      ),
      issue(ArenaLayoutIssue.inventoryMismatch),
    );
  });
  test('Layer and anchor must agree with existing source metadata', () {
    final changed = copy(p, layer: p.layer + 1);
    expect(
      () => ArenaLayout(
        size: level.layout.size,
        placements: [changed, ...level.layout.placements.skip(1)],
        configuration: level.configuration,
      ),
      issue(ArenaLayoutIssue.metadataMismatch),
    );
  });
  test('A dependency must paint its blocker in front', () {
    final changed = copy(p, order: -100);
    expect(
      () => ArenaLayout(
        size: level.layout.size,
        placements: [changed, ...level.layout.placements.skip(1)],
        configuration: level.configuration,
      ),
      issue(ArenaLayoutIssue.occlusionOrder),
    );
  });
  test(
    'An unrelated visible overlap is rejected instead of inventing a Core rule',
    () {
      final other = level.layout.placements.firstWhere(
        (q) => q.cargoId == DenseArenaExamples.cargoId(ArenaExample.hard, 0, 3),
      );
      final changed = copy(
        p,
        anchor: GridPosition(
          column: other.anchor.column + 4,
          row: other.anchor.row,
        ),
      );
      expect(
        () => ArenaLayout(
          size: level.layout.size,
          placements: [changed, ...level.layout.placements.skip(1)],
          configuration: metadata(level, changed),
        ),
        issue(ArenaLayoutIssue.unrelatedOverlap),
      );
    },
  );
  test('Visual cross-wagon occlusion is rejected under the current ownership boundary', () {
    final other = level.layout.placements.firstWhere(
      (q) => q.cargoId == DenseArenaExamples.cargoId(ArenaExample.hard, 1, 0),
    );
    final changed = copy(p, anchor: other.anchor);
    expect(
      () => ArenaLayout(
        size: level.layout.size,
        placements: [changed, ...level.layout.placements.skip(1)],
        configuration: metadata(level, changed),
      ),
      issue(ArenaLayoutIssue.unrelatedOverlap),
    );
  });
  test('Out of arena bounds and invalid height are rejected', () {
    final changed = copy(p, anchor: GridPosition(column: 5000, row: 5000));
    expect(
      () => ArenaLayout(
        size: level.layout.size,
        placements: [changed, ...level.layout.placements.skip(1)],
        configuration: level.configuration,
      ),
      issue(ArenaLayoutIssue.outsideArena),
    );
    expect(
      () => ArenaPlacement(
        cargoId: p.cargoId,
        anchor: p.anchor,
        layer: -1,
        footprint: p.footprint,
        visualHeight: 1,
        rotation: p.rotation,
        drawOrder: 0,
      ),
      issue(ArenaLayoutIssue.invalidHeight),
    );
  });
}
