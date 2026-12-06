import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;
import 'physical_arena_test.dart' as g;
import 'physical_engine_integration_test.dart' as integration;

const codec = PhysicalLayoutCodec();

Map<String, dynamic> encoded(TrainYard yard) => Map<String, dynamic>.from(
  jsonDecode(jsonEncode(yard.physicalLayoutData)) as Map,
);

GameState start(TrainYard yard) => f.start(
  f.initial(f.transfer(trains: yard, a: f.ship('s', units: 3)), limit: 3),
);

void main() {
  test('versioned layout round trip keeps canonical geometry and access', () {
    final original = integration.physicalYard(integration.row());
    final data = encoded(original);
    final restored = codec.restoreYard(data, trustedTrains: original.trains);
    expect(restored.physicalLayoutData, original.physicalLayoutData);
    expect(restored.blockingCargoIds(f.id('b')), [f.id('a'), f.id('c')]);
    expect(restored.physicalAccessFor(f.id('a'))!.allClear, isFalse);
    expect(
      gameStateFingerprint(start(restored)),
      gameStateFingerprint(start(original)),
    );
  });

  test('diagonal and shared support survive JSON round trip', () {
    final original = integration.physicalYard([
      g.box('left', 10, 10, 10, 20),
      g.box('right', 20, 10, 10, 20),
      g.diagonal('upper', layer: 1),
    ], separateWagons: true);
    final restored = codec.restoreYard(
      encoded(original),
      trustedTrains: original.trains,
    );
    expect(restored.physicalLayoutData, original.physicalLayoutData);
    expect(restored.physicalIndex!.geometry.supports[f.id('upper')], [
      f.id('left'),
      f.id('right'),
    ]);
    expect(restored.blockingCargoIds(f.id('left')), contains(f.id('upper')));
  });

  test(
    'removal receipts retain original layout but never create live cargo',
    () {
      final initial = start(integration.physicalYard(integration.row()));
      final moved = integration.send(initial, 'a');
      expect(moved.isApplied, isTrue);
      final yard = moved.state.transfer.yard;
      final restored = codec.restoreYard(
        encoded(yard),
        trustedTrains: yard.trains,
      );
      expect(restored.physicalIndex!.geometry.placements.length, 3);
      expect(restored.activeCargoCount, 2);
      expect(restored.sourceOf(f.id('a'))!.isRemoved, isTrue);
      expect(restored.physicalAccessFor(f.id('a')), isNull);
      expect(restored.blockingCargoIds(f.id('b')), isEmpty);
    },
  );

  test('unknown geometry and policy versions fail closed', () {
    final yard = integration.physicalYard(integration.row());
    for (final field in ['geometryVersion', 'policyVersion']) {
      final data = encoded(yard)..[field] = 2;
      expect(() => codec.decode(data), throwsFormatException);
    }
  });

  test('malformed, missing and extra fields are rejected', () {
    final yard = integration.physicalYard(integration.row());
    expect(() => codec.decode(null), throwsFormatException);
    expect(
      () => codec.decode(encoded(yard)..remove('profile')),
      throwsFormatException,
    );
    expect(
      () => codec.decode(encoded(yard)..['unknown'] = true),
      throwsFormatException,
    );
    final data = encoded(yard);
    (data['placements'][0] as List).removeLast();
    expect(() => codec.decode(data), throwsFormatException);
  });

  test(
    'unsafe dimensions, noninteger coordinates and excess lists fail closed',
    () {
      final yard = integration.physicalYard(integration.row());
      final width = encoded(yard);
      width['profile']['width'] = PhysicalLayoutCodec.maximumDimension + 1;
      expect(() => codec.decode(width), throwsFormatException);
      final point = encoded(yard);
      point['placements'][0][2] = 1.5;
      expect(() => codec.decode(point), throwsFormatException);
      final many = encoded(yard);
      many['placements'] = List.filled(
        PhysicalArenaGeometry.maximumPlacements + 1,
        [],
      );
      expect(() => codec.decode(many), throwsFormatException);
      final regions = encoded(yard);
      regions['profile']['regions'] = List.filled(
        PhysicalLayoutCodec.maximumRegions + 1,
        [],
      );
      expect(() => codec.decode(regions), throwsFormatException);
    },
  );

  test('duplicate cargo and overlap are rejected by geometry validation', () {
    final yard = integration.physicalYard(integration.row());
    final duplicate = encoded(yard);
    duplicate['placements'][1][0] = 'a';
    expect(() => codec.decode(duplicate), throwsFormatException);
    final overlap = encoded(yard);
    overlap['placements'][1][3] = 10;
    expect(() => codec.decode(overlap), throwsFormatException);
  });

  test('unsupported upper cargo cannot enter through decoded layout', () {
    final yard = integration.physicalYard(integration.row());
    final data = encoded(yard);
    data['placements'][1][1] = 1;
    expect(() => codec.decode(data), throwsFormatException);
  });

  test('layout cannot be bound to mismatched wagon inventory', () {
    final yard = integration.physicalYard(integration.row());
    expect(
      () => codec.restoreYard(encoded(yard), trustedTrains: []),
      throwsArgumentError,
    );
    final wrong = f.yard([f.cargo('a'), f.cargo('b'), f.cargo('different')]);
    expect(
      () => codec.restoreYard(encoded(yard), trustedTrains: wrong.trains),
      throwsArgumentError,
    );
  });

  test('solver certificate replays decoded physical content, rejects changed geometry', () {
    final yard = integration.physicalYard(integration.row());
    final original = start(yard);
    final solved = const PuzzleSolver().solve(original);
    expect(solved.status, SolverStatus.solved);
    final proof = jsonDecode(jsonEncode(solved.certificate!.toJson()));
    final restored = codec.restoreYard(
      encoded(yard),
      trustedTrains: yard.trains,
    );
    expect(verifySolutionCertificate(proof, start(restored)), isTrue);
    final changed = integration.physicalYard(integration.row(x: 15));
    expect(verifySolutionCertificate(proof, start(changed)), isFalse);
  });
}
