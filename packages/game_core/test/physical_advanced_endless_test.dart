import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_balance_endless_test.dart' as helpers;

EntityId stable(String name) => EntityId('physical-advanced-v1/$name');
EntityId initial(String name) => EntityId('endless/17/initial/$name');

EndlessJournal run({
  bool areas = true,
  bool transformations = true,
  bool holding = true,
  bool separate = false,
  bool reverse = false,
  int interval = 128,
}) => EndlessJournal(
  initialConfiguration: PhysicalAdvancedEndlessDevelopment.configuration(
    areas: areas,
    transformations: transformations,
    holding: holding,
    separateStorage: separate,
    bidirectional: reverse,
    checkpointInterval: interval,
  ),
  sessionId: EntityId('advanced-run'),
);

GameCommand next(GameState s) {
  final legal = enumerateLegalActions(
    s,
    assistance: false,
    rewinds: false,
  ).commands;
  bool allowed(GameCommand cmd) =>
      cmd is TransformCargo ||
      cmd is TransferCargo &&
          (cmd.transfer.destination.kind == CargoDestinationKind.ship &&
                  [
                    CargoLocationKind.activeWagon,
                    CargoLocationKind.transferPoint,
                    CargoLocationKind.stationOutput,
                  ].contains(cmd.transfer.source.kind) ||
              cmd.transfer.destination.kind ==
                      CargoDestinationKind.areaTransfer &&
                  cmd.transfer.source.kind == CargoLocationKind.activeWagon &&
                  cmd.transfer.cargoId.value.endsWith('/cross-blue'));
  int priority(GameCommand cmd) => cmd is TransformCargo
      ? 0
      : cmd is TransferCargo &&
            cmd.transfer.source.kind == CargoLocationKind.stationOutput
      ? 1
      : cmd is TransferCargo &&
            cmd.transfer.destination.kind == CargoDestinationKind.ship
      ? 2
      : 3;
  final items = legal.where(allowed).toList();
  expect(items, isNotEmpty);
  var result = items.first;
  for (final c in items.skip(1)) {
    if (priority(c) < priority(result)) result = c;
  }
  return result;
}

GameCommandResult apply(EndlessJournal r, GameCommand command) {
  final result = r.execute(command);
  expect(
    result.isApplied,
    isTrue,
    reason:
        '${result.issue}/${result.transformationIssue}/${result.transfer?.issue}',
  );
  expect(r.state.runtime.endlessIssue, isNull);
  expect(r.lastCompactionError, isNull);
  return result;
}

TransferCargo cross(GameState s, {EntityId? ship}) => TransferCargo(
  sessionId: s.sessionId,
  expectedVersion: s.version,
  transfer: CargoTransferCommand(
    cargoId: initial('cross-blue'),
    source: s.transfer.locate(initial('cross-blue'))!.address,
    destination: CargoDestination.areaTransfer(
      pointId: stable('bridge'),
      targetAreaId: stable('area-b'),
      directShipId: ship,
    ),
    areaId: stable('area-a'),
  ),
);

TransformCargo split(GameState s) => TransformCargo(
  sessionId: s.sessionId,
  expectedVersion: s.version,
  stationId: stable('station'),
  recipeId: stable('split'),
  sources: {initial('blue'): s.transfer.locate(initial('blue'))!.address},
  areaId: s.configuration.consequence == null ? null : stable('area-b'),
);

void main() {
  test('certified direct, holding, transformation and combined profiles', () {
    for (final provider in [
      const PhysicalAdvancedEndlessProvider(
        transformations: false,
        holding: false,
      ),
      const PhysicalAdvancedEndlessProvider(
        transformations: false,
        separateStorage: true,
        bidirectional: true,
      ),
      const PhysicalAdvancedEndlessProvider(areas: false),
      const PhysicalAdvancedEndlessProvider(),
      const PhysicalAdvancedEndlessProvider(
        holding: false,
        separateStorage: true,
        bidirectional: true,
      ),
    ]) {
      final wave = provider.waveFor(seed: 17, sequence: 0)!;
      final proof = wave.physicalCertificate!;
      final c = wave.configuration;
      expect(c.initialCargoIds, hasLength(5));
      expect(c.initialTransfer.fleet.activeShips, hasLength(3));
      expect(
        c.initialTransfer.yard.physicalIndex!.geometry.placements,
        hasLength(5),
      );
      expect(proof.verify(physicalEndlessProofState(c)), isTrue);
      expect(
        proof.costs['transformationRights'],
        provider.transformations ? 3 : 0,
      );
      expect(
        proof.steps.any(
          (step) =>
              (step['command'] as Map)['kind'] == 'transfer' &&
              ((step['command'] as Map)['target'] as Map)['kind'] ==
                  'areaTransfer',
        ),
        provider.areas,
      );
      expect(
        provider.waveFor(seed: 17, sequence: 0)!.physicalCertificate!.toJson(),
        proof.toJson(),
      );
    }
  });

  test('holding transfer removes real blocker but preserves the same cargo owner identity', () {
    final r = run(separate: true);
    final t = r.state.transfer;
    final red = initial('red-a'), blue = initial('cross-blue');
    expect(t.locate(red)!.isAccessible, isFalse);
    final source = t.locate(blue)!.cargo;
    apply(r, cross(r.state));
    final after = r.state.transfer;
    expect(after.locate(red)!.isAccessible, isTrue);
    expect(after.locate(blue)!.kind, CargoLocationKind.transferPoint);
    expect(after.locate(blue)!.areaId, stable('area-b'));
    expect(identical(after.locate(blue)!.cargo, source), isTrue);
    expect(after.yard.sourceOf(blue)!.isRemoved, isTrue);
    expect(after.consequence!.cargo, hasLength(1));
    expect(after.storages, hasLength(2));
    expect(r.state.runtime.sequence, 0);
    final cmd = TransferCargo(
      sessionId: r.state.sessionId,
      expectedVersion: r.state.version,
      transfer: CargoTransferCommand(
        cargoId: blue,
        source: after.locate(blue)!.address,
        destination: CargoDestination.ship(initial('ship-blue')),
        areaId: stable('area-b'),
      ),
    );
    apply(r, cmd);
    expect(r.state.transfer.consequence!.cargo, isEmpty);
    expect(r.state.transfer.locate(blue)!.kind, CargoLocationKind.activeShip);
  });

  test(
    'direct transfer to the other area consumes one move without holding cargo',
    () {
      final r = run(transformations: false, holding: false);
      final before = r.state.movesUsed;
      apply(r, cross(r.state, ship: initial('ship-blue')));
      expect(r.state.movesUsed, before + 1);
      expect(r.state.transfer.consequence!.cargo, isEmpty);
      expect(
        r.state.transfer.locate(initial('cross-blue'))!.kind,
        CargoLocationKind.activeShip,
      );
    },
  );

  test('physical area ownership rejects cross-area lateral relations', () {
    const p = PhysicalAdvancedEndlessProvider(transformations: false);
    final t = p.waveFor(seed: 17, sequence: -1)!.configuration.initialTransfer;
    final old = t.yard.physicalIndex!.geometry;
    final base = old.placements[initial('red-a')]!;
    final blue = old.placements[initial('blue')]!;
    final index = PhysicalObstructionIndex(
      PhysicalArenaGeometry(
        profile: old.profile,
        placements: old.placements.values.map(
          (item) => item.cargoId == blue.cargoId
              ? PhysicalCargoPlacement(
                  cargoId: item.cargoId,
                  layer: 0,
                  footprint: PhysicalFootprint(
                    origin: base.footprint.origin + const PhysicalPoint(0, 10),
                    longAxis: item.footprint.longAxis,
                    sideAxis: item.footprint.sideAxis,
                  ),
                )
              : item,
        ),
      ),
    );
    final yard = TrainYard(trains: t.yard.trains, physicalIndex: index);
    expect(
      () => CargoTransferState(
        yard: yard,
        fleet: t.fleet,
        storage: t.storage,
        remainingRetrievals: 0,
        consequence: t.consequence,
      ),
      throwsArgumentError,
    );
  });

  test('merge, split and convert retain roots, consumed receipts and station ownership', () {
    final r = run();
    final s = r.state;
    final merge = TransformCargo(
      sessionId: s.sessionId,
      expectedVersion: s.version,
      stationId: stable('station'),
      recipeId: stable('merge'),
      areaId: stable('area-a'),
      sources: {
        for (final name in ['red-a', 'red-b'])
          initial(name): s.transfer.locate(initial(name))!.address,
      },
    );
    final rejected = r.execute(merge);
    expect(rejected.isApplied, isFalse);
    expect(identical(r.state.transfer, s.transfer), isTrue);
    apply(r, cross(r.state));
    apply(
      r,
      TransformCargo(
        sessionId: r.state.sessionId,
        expectedVersion: r.state.version,
        stationId: merge.stationId,
        recipeId: merge.recipeId,
        areaId: merge.areaId,
        sources: merge.sources,
      ),
    );
    final tf = r.state.transfer.transformation!;
    expect(
      tf.lineage.consumedIds,
      containsAll([initial('red-a'), initial('red-b')]),
    );
    expect(tf.outputs.single.cargo.capacityUnits, 2);
    expect(tf.lineage.rootsById[tf.outputs.single.cargo.id], {
      initial('red-a'),
      initial('red-b'),
    });
    expect(r.state.transfer.yard.sourceOf(initial('red-a'))!.isRemoved, isTrue);
    expect(
      r.state.transfer.yard.physicalIndex!.geometry.placements,
      hasLength(5),
    );
    expect(tf.remainingRights[stable('station')], 2);
    apply(r, split(r.state));
    expect(r.state.transfer.transformation!.outputs, hasLength(3));
  });

  test(
    'held cargo and station output survive replay and materialized checkpoint',
    () {
      final r = run(separate: true);
      apply(r, cross(r.state));
      apply(r, split(r.state));
      final replay = helpers.restore(
        r,
        jsonDecode(jsonEncode(r.snapshot('owner'))),
      );
      r.compact();
      final materialized = helpers.restore(
        r,
        jsonDecode(jsonEncode(r.snapshot('owner'))),
      );
      for (final copy in [replay, materialized]) {
        expect(
          copy.state.transfer.consequence!.cargo.single.cargo.id,
          initial('cross-blue'),
        );
        expect(copy.state.transfer.transformation!.outputs, hasLength(2));
        expect(
          copy.state.transfer.transformation!.remainingRights[stable(
            'station',
          )],
          2,
        );
        expect(
          copy.state.transfer.yard.physicalLayoutData,
          r.state.transfer.yard.physicalLayoutData,
        );
        var guard = 0;
        while (copy.state.runtime.sequence == 0 && guard++ < 16) {
          apply(copy, next(copy.state));
        }
        expect(copy.state.runtime.sequence, 1);
        expect(copy.state.transfer.transformation!.lineage.archivedRecords, 3);
        expect(
          copy.state.transfer.transformation!.remainingRights[stable(
            'station',
          )],
          3,
        );
      }
    },
  );

  test(
    'checkpoint rejects altered area policy, recipe record and station rights',
    () {
      final r = run();
      apply(r, cross(r.state));
      apply(r, split(r.state));
      r.compact();
      for (final field in ['direction', 'recipe', 'rights']) {
        final raw = jsonDecode(jsonEncode(r.snapshot('owner')));
        if (field == 'direction') {
          raw['checkpoint']['policy']['consequence']['points'][0]['direction'] =
              'bidirectional';
        } else if (field == 'recipe') {
          raw['checkpoint']['state']['transformation']['records'][0]['recipe'] =
              stable('convert').value;
        } else {
          raw['checkpoint']['state']['transformation']['rights'][stable(
                'station',
              ).value] =
              3;
        }
        expect(
          () => EndlessJournal.restore(
            raw,
            configuration: r.initialConfiguration,
            owner: 'owner',
            resumedSessionId: EntityId('bad'),
          ),
          throwsA(isA<EndlessSnapshotException>()),
        );
      }
    },
  );

  test('settled combined waves archive lineage, reuse geometry and retain three docks', () {
    for (final options in [
      (true, true, true),
      (true, false, false),
      (false, true, true),
    ]) {
      final r = run(
        areas: options.$1,
        transformations: options.$2,
        holding: options.$3,
        interval: 5,
      );
      final docks = r.state.transfer.fleet.loadingPoints
          .map((p) => p.id)
          .toList();
      var guard = 0;
      while (r.state.runtime.sequence < 4 && guard++ < 80) {
        apply(r, next(r.state));
        expect(r.state.runtime.waveRoots, hasLength(1));
        expect(
          r.state.transfer.yard.physicalIndex!.geometry.placements,
          hasLength(5),
        );
        expect(
          r.state.transfer.fleet.loadingPoints.map((p) => p.id).toList(),
          docks,
        );
        expect(r.state.transfer.fleet.knownShips, hasLength(3));
      }
      expect(r.state.runtime.sequence, 4);
      expect(r.state.runtime.archive.waves, 4);
      expect(EndlessStatistics(r.state).completedGoals, 20);
      expect(EndlessStatistics(r.state).physicalShipped, 20);
      expect(r.state.transfer.yard.remainingCargoCount, 5);
      if (options.$2) {
        expect(r.state.transfer.transformation!.lineage.archivedRecords, 12);
        expect(r.state.transfer.transformation!.lineage.records, isEmpty);
        expect(
          r.state.transfer.transformation!.remainingRights[stable('station')],
          3,
        );
      }
      r.compact();
      final copy = helpers.restore(
        r,
        jsonDecode(jsonEncode(r.snapshot('owner'))),
      );
      expect(
        copy.state.transfer.yard.physicalLayoutData,
        r.state.transfer.yard.physicalLayoutData,
      );
      expect(
        copy.state.runtime.archive.toJson(),
        r.state.runtime.archive.toJson(),
      );
      apply(copy, next(copy.state));
    }
  });
}
