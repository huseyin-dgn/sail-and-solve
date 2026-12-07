import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'endless_engine_test.dart' as old;

const provider = ProceduralPhysicalEndlessProvider();

EndlessWave wave(int seed, int sequence, int stage) {
  final result = provider.waveFor(seed: seed, sequence: sequence, stage: stage);
  expect(
    result,
    isNotNull,
    reason: 'seed=$seed sequence=$sequence stage=$stage',
  );
  return result!;
}

TrainYard yard(EndlessWave w) => w.configuration.initialTransfer.yard;

Object layout(EndlessWave w) => yard(w).physicalLayoutData!;

List<List<int>> shapeLayout(EndlessWave w) => [
  for (final p in yard(w).physicalIndex!.geometry.placements.values)
    [
      p.layer,
      p.footprint.origin.x,
      p.footprint.origin.y,
      p.footprint.longAxis.x,
      p.footprint.longAxis.y,
      p.footprint.sideAxis.x,
      p.footprint.sideAxis.y,
    ],
];

void ship(EndlessJournal journal, int count) {
  for (var i = 0; i < count; i++) {
    final result = old.shipOne(journal);
    expect(result.isApplied, isTrue, reason: '${result.issue}');
    expect(journal.state.runtime.endlessIssue, isNull);
  }
}

EndlessJournal run(
  GameConfiguration c, [
  String id = 'generated-endless-run',
]) => EndlessJournal(initialConfiguration: c, sessionId: EntityId(id));

void resume(EndlessJournal r) {
  expect(r.state.status, GameSessionStatus.paused);
  expect(
    r
        .execute(
          ResumeGame(
            sessionId: r.state.sessionId,
            expectedVersion: r.state.version,
          ),
        )
        .isApplied,
    isTrue,
  );
}

void main() {
  test('initial generated wave uses D1 direct proof and three color ships', () {
    final w = wave(17, -1, 0);
    expect(yard(w).remainingCargoCount, 6);
    expect(w.configuration.initialTransfer.fleet.activeShips, hasLength(3));
    expect(w.placements, isEmpty);
    expect(w.physicalCertificate!.steps, hasLength(6));
    expect(w.physicalCertificate!.optimal, isFalse);
    expect(
      w.physicalCertificate!.verify(physicalEndlessProofState(w.configuration)),
      isTrue,
    );
    final c = PhysicalEndlessDevelopment.configuration();
    expect(c.endless!.provider.id, provider.id);
    expect(c.initialTransfer.yard.physicalLayoutData, layout(w));
    expect(run(c).state.runtime.sequence, 0);
  });

  test(
    'same seed sequence stage produces identical geometry and certificate',
    () {
      final a = wave(41, 7, 2), b = wave(41, 7, 2);
      expect(layout(a), layout(b));
      expect(a.physicalCertificate!.toJson(), b.physicalCertificate!.toJson());
      final different = [wave(42, 7, 2), wave(41, 8, 2), wave(43, 7, 2)];
      expect(
        different.any(
          (w) => jsonEncode(shapeLayout(w)) != jsonEncode(shapeLayout(a)),
        ),
        isTrue,
      );
    },
  );

  test(
    'each stage grows count and supported depth with stable rule catalog',
    () {
      final first = wave(17, -1, 0);
      final catalog = first.configuration.matching.catalog;
      for (var stage = 0; stage < 4; stage++) {
        final w = wave(17, stage, stage), y = yard(w);
        expect(y.remainingCargoCount, [6, 12, 18, 24][stage]);
        expect(y.trains.single.wagons.length, [2, 3, 4, 5][stage]);
        final g = y.physicalIndex!.geometry;
        expect(
          g.placements.values
              .map((p) => p.layer)
              .reduce((a, b) => a > b ? a : b),
          stage + 1,
        );
        expect(g.profile.size, first.configuration.arenaProfile!.size);
        expect(w.configuration.matching.catalog.sizeIds, catalog.sizeIds);
        expect(
          w.configuration.matching.catalog.conditions.keys,
          catalog.conditions.keys,
        );
        expect(
          w.physicalCertificate!.verify(
            physicalEndlessProofState(w.configuration),
          ),
          isTrue,
        );
      }
    },
  );

  test(
    'mixed shapes weight and exact ship obligations agree across stages',
    () {
      final sizes = <EntityId>{}, weights = <num>{};
      var diagonal = false;
      for (var i = 0; i < 4; i++) {
        final w = wave(17 + i, i, 3), t = w.configuration.initialTransfer;
        for (final cargo in t.allCargo) {
          final p = t.yard.physicalIndex!.geometry.placements[cargo.id]!;
          expect(p.footprint.area, cargo.capacityUnits * 100);
          sizes.add(cargo.size.id);
          weights.add(cargo.weight);
          diagonal |=
              p.footprint.longAxis.x != 0 && p.footprint.longAxis.y != 0;
        }
        for (final sh in t.fleet.activeShips) {
          final assigned = t.allCargo.where(
            (c) => sh.acceptanceConditionIds.single.value.endsWith(
              '/rule-${c.properties.colorId!.value}',
            ),
          );
          expect(
            sh.capacity.targetUnits,
            assigned.fold<int>(0, (n, c) => n + c.capacityUnits),
          );
          expect(
            sh.capacity.maxWeight,
            assigned.fold<num>(0, (n, c) => n + c.weight),
          );
        }
      }
      expect(sizes.length, greaterThan(1));
      expect(weights.length, greaterThan(1));
      expect(diagonal, isTrue);
    },
  );

  test(
    'direct certificate rejects another wave and never includes helper actions',
    () {
      final a = wave(17, 1, 1), b = wave(17, 2, 1);
      expect(
        a.physicalCertificate!.verify(
          physicalEndlessProofState(b.configuration),
        ),
        isFalse,
      );
      for (final step in a.physicalCertificate!.steps) {
        final command = step['command'] as Map;
        expect(command['kind'], 'transfer');
        expect(command['source']['kind'], 'activeWagon');
        expect(command['target']['kind'], 'ship');
      }
      expect(a.physicalCertificate!.costs['storage'], 0);
      expect(a.physicalCertificate!.costs['assistance'], 0);
      expect(a.physicalCertificate!.costs['transfers'], 12);
    },
  );

  test('out of budget or unsupported requests publish no wave', () {
    expect(provider.waveFor(seed: -1, sequence: 0, stage: 0), isNull);
    expect(provider.waveFor(seed: 2147483647, sequence: 0, stage: 0), isNull);
    expect(provider.waveFor(seed: 17, sequence: -2, stage: 0), isNull);
    expect(provider.waveFor(seed: 17, sequence: 2147483646, stage: 0), isNull);
    expect(provider.waveFor(seed: 17, sequence: -1, stage: 1), isNull);
    expect(provider.waveFor(seed: 17, sequence: 0, stage: 4), isNull);
    final r = run(PhysicalEndlessDevelopment.configuration());
    expect(
      provider.provide(EndlessRequest(r.state, 17, 0, 0, false, 3)),
      isNull,
    );
    expect(
      provider.provide(EndlessRequest(r.state, 17, 0, 0, true, 2)),
      isNull,
    );
    expect(
      () => PhysicalEndlessDevelopment.configuration(seed: -1),
      throwsArgumentError,
    );
  });

  test(
    'real Endless commands cross all stages with bounded layouts and counters',
    () {
      final r = run(
        PhysicalEndlessDevelopment.configuration(checkpointInterval: 20),
      );
      ship(r, 6);
      expect(r.state.runtime.stage, 1);
      expect(r.state.transfer.yard.remainingCargoCount, 12);
      ship(r, 24);
      expect(r.state.runtime.stage, 2);
      expect(r.state.transfer.yard.remainingCargoCount, 18);
      ship(r, 54);
      expect(r.state.runtime.stage, 3);
      expect(r.state.transfer.yard.remainingCargoCount, 24);
      expect(r.state.runtime.archive.shipped, 84);
      expect(r.state.runtime.sequence, 6);
      expect(
        r.state.transfer.yard.physicalIndex!.geometry.placements,
        hasLength(24),
      );
      expect(r.state.configuration.initialCargoIds, hasLength(24));
      expect(r.state.transfer.fleet.departedShips, isEmpty);
      expect(r.lastCompactionError, isNull);
      expect(r.compactionCount, greaterThan(0));
    },
  );

  test('schema 1 replay and schema 2 compact restore continue same waves', () {
    final config = PhysicalEndlessDevelopment.configuration(
      checkpointInterval: 80,
    );
    final original = run(config);
    ship(original, 8);
    final raw = jsonDecode(jsonEncode(original.snapshot('owner')));
    expect(raw['schema'], 1);
    final replay = EndlessJournal.restore(
      raw,
      configuration: config,
      owner: 'owner',
      resumedSessionId: EntityId('resume-1'),
    );
    original.compact();
    final compacted = jsonDecode(jsonEncode(original.snapshot('owner')));
    expect(compacted['schema'], 2);
    final restored = EndlessJournal.restore(
      compacted,
      configuration: config,
      owner: 'owner',
      resumedSessionId: EntityId('resume-2'),
    );
    resume(replay);
    resume(restored);
    ship(original, 24);
    ship(replay, 24);
    ship(restored, 24);
    for (final candidate in [replay, restored]) {
      expect(
        candidate.state.transfer.yard.physicalLayoutData,
        original.state.transfer.yard.physicalLayoutData,
      );
      expect(
        candidate.state.runtime.archive.toJson(),
        original.state.runtime.archive.toJson(),
      );
      expect(candidate.state.runtime.sequence, original.state.runtime.sequence);
      expect(candidate.state.movesUsed, original.state.movesUsed);
      expect(candidate.lastCompactionError, isNull);
    }
  });

  test(
    'old development provider is unchanged and separate from physical preset',
    () {
      final legacy = EndlessDevelopment.configuration();
      final physical = PhysicalEndlessDevelopment.configuration();
      expect(legacy.initialTransfer.yard.physicalIndex, isNull);
      expect(legacy.endless!.provider.id, isNot(physical.endless!.provider.id));
      final r = run(legacy);
      ship(r, 8);
      expect(r.state.transfer.yard.physicalIndex, isNull);
    },
  );
}
