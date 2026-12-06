import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_arena_test.dart' as fixture;

EntityId id(String value) => EntityId(value);

PhysicalObstructionIndex index(List<PhysicalCargoPlacement> placements) =>
    PhysicalObstructionIndex(fixture.validate(placements));

Map<EntityId, PhysicalAccessView> all(PhysicalObstructionIndex i) =>
    i.snapshot(i.geometry.placements.keys);

PhysicalCargoPlacement target() => fixture.box('target', 30, 30, 20, 10);
PhysicalCargoPlacement negative() => fixture.box('negative', 30, 20, 20, 10);
PhysicalCargoPlacement positive() => fixture.box('positive', 30, 40, 20, 10);

void main() {
  test('isolated cargo is accessible and all clear', () {
    final view = all(index([target()]))[id('target')]!;
    expect(view.isAccessible, isTrue);
    expect(view.hasClearSide, isTrue);
    expect(view.allClear, isTrue);
  });

  test('one obstructed side still permits normal access but not all clear', () {
    final view = all(index([target(), negative()]))[id('target')]!;
    expect(view.negativeSide, [id('negative')]);
    expect(view.positiveSide, isEmpty);
    expect(view.isAccessible, isTrue);
    expect(view.allClear, isFalse);
  });

  test('both sides obstructed until one side is cleared', () {
    final i = index([target(), negative(), positive()]);
    final before = all(i)[id('target')]!;
    expect(before.isAccessible, isFalse);
    expect(before.negativeSide, [id('negative')]);
    expect(before.positiveSide, [id('positive')]);
    final after = i.snapshot([id('target'), id('positive')])[id('target')]!;
    expect(after.isAccessible, isTrue);
    expect(after.allClear, isFalse);
    expect(i.snapshot([id('target')])[id('target')]!.allClear, isTrue);
    expect(before.isAccessible, isFalse);
  });

  test('multiple obstructions on one side must all be removed', () {
    final i = index([
      target(),
      fixture.box('a', 30, 20, 10, 10),
      fixture.box('b', 40, 20, 10, 10),
      positive(),
    ]);
    expect(all(i)[id('target')]!.negativeSide, [id('a'), id('b')]);
    expect(
      i.snapshot([id('target'), id('b'), id('positive')])[id(
        'target',
      )]!.isAccessible,
      isFalse,
    );
    expect(
      i.snapshot([id('target'), id('positive')])[id('target')]!.isAccessible,
      isTrue,
    );
  });

  test('reciprocal side relations are legal and need no DAG', () {
    final views = all(index([target(), positive()]));
    expect(views[id('target')]!.positiveSide, [id('positive')]);
    expect(views[id('positive')]!.negativeSide, [id('target')]);
    expect(views.values.every((v) => v.isAccessible), isTrue);
  });

  test('overhead cargo blocks even when both sides are open', () {
    final i = index([target(), fixture.box('top', 30, 30, 20, 10, layer: 1)]);
    final views = all(i);
    expect(views[id('target')]!.overhead, [id('top')]);
    expect(views[id('target')]!.hasClearSide, isTrue);
    expect(views[id('target')]!.isAccessible, isFalse);
    expect(views[id('top')]!.isAccessible, isTrue);
    expect(i.snapshot([id('target')])[id('target')]!.isAccessible, isTrue);
  });

  test('all overlapping higher layers are reported, not lower supports', () {
    final i = index([
      target(),
      fixture.box('middle', 30, 30, 20, 10, layer: 1),
      fixture.box('top', 30, 30, 20, 10, layer: 2),
    ]);
    expect(all(i)[id('target')]!.overhead, [id('middle'), id('top')]);
    expect(all(i)[id('top')]!.allClear, isTrue);
    expect(i.snapshot([id('target'), id('middle')])[id('target')]!.overhead, [
      id('middle'),
    ]);
  });

  test('shared supporting cargo cannot disappear under a live upper cargo', () {
    final i = index([
      fixture.box('left', 30, 30, 10, 10),
      fixture.box('right', 40, 30, 10, 10),
      fixture.box('top', 30, 30, 20, 10, layer: 1),
    ]);
    expect(all(i)[id('left')]!.overhead, [id('top')]);
    expect(all(i)[id('right')]!.overhead, [id('top')]);
    expect(() => i.snapshot([id('left'), id('top')]), throwsArgumentError);
    expect(i.snapshot([id('left')])[id('left')]!.isAccessible, isTrue);
  });

  test('diagonal neighbor intersects a lateral band', () {
    final diagonal = PhysicalCargoPlacement(
      cargoId: id('diagonal'),
      layer: 0,
      footprint: PhysicalFootprint(
        origin: const PhysicalPoint(40, 40),
        longAxis: const PhysicalPoint(6, 6),
        sideAxis: const PhysicalPoint(-4, 4),
      ),
    );
    final view = all(index([target(), diagonal, negative()]))[id('target')]!;
    expect(view.positiveSide, [id('diagonal')]);
    expect(view.isAccessible, isFalse);
  });

  test('diagonal target uses its own lateral axes', () {
    final i = index([
      fixture.diagonal('target'),
      PhysicalCargoPlacement(
        cargoId: id('diagonal-side'),
        layer: 0,
        footprint: PhysicalFootprint(
          origin: const PhysicalPoint(10, 20),
          longAxis: const PhysicalPoint(10, 10),
          sideAxis: const PhysicalPoint(-10, 10),
        ),
      ),
    ]);
    final view = all(i)[id('target')]!;
    expect(view.positiveSide, [id('diagonal-side')]);
    expect(view.negativeSide, isEmpty);
    expect(view.isAccessible, isTrue);
  });

  test('diagonal bounding-box intersection alone does not block', () {
    final i = index([
      fixture.diagonal('target'),
      fixture.box('corner', 1, 11, 3, 3),
    ]);
    // AABB of the positive band is x=0..20, y=20..40; use a
    // corner inside that AABB but outside the rotated band below.
    expect(all(i)[id('target')]!.allClear, isTrue);
    final corner = index([
      fixture.diagonal('target'),
      fixture.box('corner', 1, 21, 3, 3),
    ]);
    expect(all(corner)[id('target')]!.allClear, isTrue);
  });

  test('end contact, band boundary and distant cargo do not obstruct', () {
    final view = all(
      index([
        target(),
        fixture.box('end', 50, 30, 10, 10),
        fixture.box('boundary', 30, 50, 20, 10),
        fixture.box('distant', 30, 5, 20, 10),
      ]),
    )[id('target')]!;
    expect(view.allClear, isTrue);
  });

  test('a gap smaller than one side width is insufficient clearance', () {
    final view = all(
      index([target(), fixture.box('near', 30, 45, 20, 10)]),
    )[id('target')]!;
    expect(view.positiveSide, [id('near')]);
  });

  test('higher cargo beside target is not a same-layer side obstruction', () {
    final views = all(
      index([
        target(),
        fixture.box('base', 30, 40, 20, 10),
        fixture.box('upper', 30, 40, 20, 10, layer: 1),
      ]),
    );
    expect(views[id('target')]!.positiveSide, [id('base')]);
    expect(views[id('target')]!.overhead, isEmpty);
  });

  test('clearance band beyond arena edge does not create a wall blocker', () {
    final view = all(index([fixture.box('edge', 0, 0, 20, 10)]))[id('edge')]!;
    expect(view.allClear, isTrue);
  });

  test('input order independent and output immutable', () {
    final i = index([positive(), target(), negative()]);
    final forward = all(i);
    final reverse = i.snapshot(i.geometry.placements.keys.toList().reversed);
    expect(forward.keys.toList(), reverse.keys.toList());
    expect(
      forward[id('target')]!.positiveSide,
      reverse[id('target')]!.positiveSide,
    );
    expect(() => forward.clear(), throwsUnsupportedError);
    expect(
      () => forward[id('target')]!.positiveSide.clear(),
      throwsUnsupportedError,
    );
  });

  test('duplicate and unknown live identities fail closed; empty valid', () {
    final i = index([target()]);
    expect(() => i.snapshot([id('target'), id('target')]), throwsArgumentError);
    expect(() => i.snapshot([id('unknown')]), throwsArgumentError);
    expect(i.snapshot([]), isEmpty);
  });
}
