import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;
import 'physical_arena_test.dart' as g;
import 'physical_endless_test.dart' as e;

EndlessWave wave({int count = 3, int x = 10, String ns = 'endless/17/0/'}) {
  final batch = e.batch(ns, count: count, x: x);
  return EndlessWave(
    configuration: batch,
    placements: const [],
    physicalCertificate: e.proof(batch),
  );
}

EndlessJournal partial() {
  final r = e.run(e.configuration(interval: 30));
  e.load(r, 2);
  return r;
}

EndlessJournal lateralRun() {
  final placements = [g.box('a', 10, 10, 10, 10), g.box('b', 10, 20, 10, 10)];
  final yard = TrainYard(
    physicalIndex: PhysicalObstructionIndex(g.validate(placements)),
    trains: [
      Train.initial(
        id: f.id('train'),
        wagons: [
          Wagon(id: f.id('wagon'), cargo: [f.cargo('a'), f.cargo('b')]),
        ],
      ),
    ],
  );
  final batch = GameConfiguration(
    id: f.id('lateral-initial'),
    mode: GameMode.journey,
    arenaProfile: g.profile,
    initialTransfer: f.transfer(trains: yard, a: f.ship('ship', units: 2)),
    matchingCatalog: f.catalog(),
    groups: f.independent,
  );
  return e.run(
    GameConfiguration(
      id: batch.id,
      mode: GameMode.endless,
      arenaProfile: g.profile,
      initialTransfer: batch.initialTransfer,
      matchingCatalog: f.catalog(),
      groups: f.independent,
      endless: EndlessConfiguration(
        id: 'lateral-planner',
        version: 1,
        seed: 17,
        provider: const e.FixtureProvider(),
        measure: EndlessRefillMeasure.clearedWave,
        refillThreshold: 0,
        refillAmount: 4,
        activeCargoLimit: 4,
        arenaCapacityUnits: 4,
        queueMinimum: 0,
        queueLimit: 3,
        stages: [EndlessStage(id: 'first', shipped: 0)],
        initialPlacements: const [],
        historyPolicy: EndlessHistoryPolicy.barrierOnRefillAndResume,
        maxJournalEntries: 40,
        maxUndoHistory: 4,
        checkpointEvery: 30,
        archivePolicy: EndlessArchivePolicy.settledPrefixWaves,
        initialPhysicalCertificate: e.proof(batch),
      ),
    ),
  );
}

void main() {
  const planner = PhysicalRenewalPlanner();
  test('partial merge preserves old loaded cargo, receipts and rights; proves both waves', () {
    final run = partial(), old = run.state;
    final before = canonicalGameState(old);
    final plan = planner.plan(old, wave(x: 40))!;
    expect(plan.isCurrent(old), isTrue);
    expect(run.state, same(old));
    expect(canonicalGameState(old), before);
    expect(plan.transfer.yard.remainingCargoCount, 4);
    expect(plan.transfer.yard.physicalIndex!.geometry.placements.length, 6);
    expect(
      plan.transfer.yard.trains.first,
      same(old.transfer.yard.trains.first),
    );
    expect(
      plan.transfer.fleet.shipById(old.transfer.fleet.activeShips.single.id),
      same(old.transfer.fleet.activeShips.single),
    );
    expect(plan.transfer.storage, same(old.transfer.storage));
    expect(plan.transfer.remainingRetrievals, old.transfer.remainingRetrievals);
    expect(plan.transfer.cargoIds, containsAll(old.transfer.cargoIds));
    expect(plan.certificate.steps, hasLength(4));
    expect(
      plan.certificate.verify(physicalEndlessProofState(plan.configuration)),
      isTrue,
    );
    expect(plan.arrivals, hasLength(1));
    expect(old.runtime.sequence, 0);
  });

  test('retained footprint cannot be reused even with removed upper cargo', () {
    final old = partial().state;
    expect(old.transfer.yard.remainingCargoCount, 1);
    expect(planner.plan(old, wave()), isNull);
    final p = planner.plan(
      old,
      wave(),
      offsets: const [
        PhysicalPoint(0, 0),
        PhysicalPoint(200, 0),
        PhysicalPoint(30, 0),
      ],
    )!;
    expect(p.offset.x, 30);
    expect(p.offset.y, 0);
    expect(
      p
          .transfer
          .yard
          .physicalIndex!
          .geometry
          .placements[f.id('endless/17/0/cargo-0')]!
          .footprint
          .origin
          .x,
      40,
    );
  });

  test('removed-only ground footprint stays reserved until archive', () {
    final run = lateralRun();
    e.load(run, 1);
    final old = run.state;
    final geometry = old.transfer.yard.physicalIndex!.geometry;
    final removed = geometry.placements.values.singleWhere(
      (p) => old.transfer.yard.sourceOf(p.cargoId)!.isRemoved,
    );
    final origin = removed.footprint.origin;
    expect(old.transfer.yard.remainingCargoCount, 1);
    expect(old.transfer.yard.physicalAccessFor(removed.cargoId), isNull);
    expect(
      planner.plan(
        old,
        wave(count: 1),
        offsets: [PhysicalPoint(origin.x - 10, origin.y - 10)],
      ),
      isNull,
    );
  });

  test(
    'new side relation rejected by default and evaluated exactly when opted in',
    () {
      final old = lateralRun().state;
      final id = f.id('b');
      expect(old.transfer.yard.physicalAccessFor(id)!.isAccessible, isTrue);
      final incoming = wave(count: 1);
      const offset = [PhysicalPoint(0, 20)];
      expect(planner.plan(old, incoming, offsets: offset), isNull);
      final p = planner.plan(
        old,
        incoming,
        offsets: offset,
        allowAdditionalBlockers: true,
      )!;
      final view = p.transfer.yard.physicalAccessFor(id)!;
      expect(view.isAccessible, isFalse);
      expect(view.negativeSide, contains(f.id('a')));
      expect(view.positiveSide, contains(f.id('endless/17/0/cargo-0')));
      expect(
        p.certificate.verify(physicalEndlessProofState(p.configuration)),
        isTrue,
      );
    },
  );

  test(
    'wrong namespace, absent certificate and mismatched proof publish nothing',
    () {
      final run = partial(), old = run.state;
      final good = wave(x: 40);
      expect(planner.plan(old, wave(x: 40, ns: 'wrong/')), isNull);
      expect(
        planner.plan(
          old,
          EndlessWave(configuration: good.configuration, placements: const []),
        ),
        isNull,
      );
      expect(
        planner.plan(
          old,
          EndlessWave(
            configuration: good.configuration,
            placements: const [],
            physicalCertificate: wave(x: 60).physicalCertificate,
          ),
        ),
        isNull,
      );
      expect(run.state, same(old));
      expect(old.runtime.endlessIssue, isNull);
    },
  );

  test('capacity and offset attempt ceilings fail closed', () {
    final old = partial().state;
    expect(planner.plan(old, wave(count: 4, x: 40)), isNull);
    expect(planner.plan(old, wave(x: 40), offsets: const []), isNull);
    expect(
      planner.plan(
        old,
        wave(x: 40),
        offsets: List.filled(
          PhysicalRenewalPlanner.maximumOffsets + 1,
          const PhysicalPoint(0, 0),
        ),
      ),
      isNull,
    );
  });

  test('candidate and proof deterministic on identical immutable state', () {
    final old = partial().state;
    final a = planner.plan(old, wave(x: 40))!;
    final b = planner.plan(old, wave(x: 40))!;
    expect(
      a.transfer.yard.physicalLayoutData,
      b.transfer.yard.physicalLayoutData,
    );
    expect(a.certificate.toJson(), b.certificate.toJson());
  });

  test('proposal is fenced against a subsequent real command', () {
    final run = partial();
    final old = run.state;
    final p = planner.plan(old, wave(x: 40))!;
    e.load(run, 1);
    expect(run.state.runtime.sequence, 1);
    expect(p.isCurrent(run.state), isFalse);
    expect(p.isCurrent(old), isTrue);
  });

  test('paused session cannot plan a new wave', () {
    final run = partial();
    final result = run.execute(
      PauseGame(
        sessionId: run.state.sessionId,
        expectedVersion: run.state.version,
      ),
    );
    expect(result.isApplied, isTrue);
    expect(planner.plan(run.state, wave(x: 40)), isNull);
  });
}
