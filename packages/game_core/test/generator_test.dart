import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

ArenaProfile profile({bool narrow = false, bool irregular = false}) =>
    ArenaProfile(
      size: GridSize(width: narrow ? 190 : 620, height: 560),
      layerLimit: 4,
      difficultyKey: narrow ? 'narrow' : 'normal',
      narrow: narrow,
      allowFullyCoveredCargo: true,
      usableRegions: !irregular
          ? null
          : [
              const ArenaRegion(column: 0, row: 0, width: 300, length: 560),
              const ArenaRegion(column: 300, row: 0, width: 320, length: 280),
            ],
    );

GameState started(GeneratedLevel l) {
  final s = GameState.initial(
    configuration: l.configuration,
    sessionId: EntityId('generated-${l.seed}'),
  );
  return const GameEngine().execute(s, StartGame(sessionId: s.sessionId)).state;
}

void main() {
  const generator = ProceduralLevelGenerator();
  test('typed count range, shape weights, orientation, graph and FIFO capacity policies apply', () {
    final result = generator.generate(
      GenerationConfiguration(
        seed: 4,
        cargoCount: 4,
        maximumCargoCount: 6,
        profile: profile(),
        layers: 3,
        verticalPercent: 100,
        maximumDirectBlockers: 1,
        minimumGraphDepth: 2,
        maximumShipUnits: 2,
        shapes: [
          GenerationShape(
            size: CargoSize(
              id: EntityId('custom'),
              capacityUnits: 1,
              weight: 1,
            ),
            width: 40,
            length: 24,
            weight: 1,
          ),
        ],
      ),
    );
    expect(result.status, GenerationStatus.verified, reason: result.detail);
    final l = result.level!;
    expect(l.difficulty['cargo'], 5);
    expect(
      l.placements.every((p) => p.vertical && p.width == 40 && p.length == 24),
      true,
    );
    expect(l.difficulty['maxDirectBlockers'], 1);
    expect(
      l.configuration.initialTransfer.fleet.knownShips.every(
        (s) => s.totalCapacity <= 2,
      ),
      true,
    );
    expect(l.certificate.verify(started(l)), true);
    final rejected = generator.generate(
      GenerationConfiguration(
        seed: 1,
        cargoCount: 4,
        profile: profile(),
        minimumFillRatio: 10,
        maxAttempts: 1,
      ),
    );
    expect(rejected.level, isNull);
  });
  test(
    'seed repeats exact output; another seed changes geometry not only colors',
    () {
      GenerationConfiguration config(int seed) => GenerationConfiguration(
        seed: seed,
        cargoCount: 6,
        profile: profile(),
        layers: 3,
      );
      final a = generator.generate(config(4)),
          b = generator.generate(config(4)),
          c = generator.generate(config(5));
      expect(a.status, GenerationStatus.verified, reason: a.detail);
      expect(b.level!.toJson(), a.level!.toJson());
      expect(c.status, GenerationStatus.verified, reason: c.detail);
      expect(
        c.level!.structuralFingerprint,
        isNot(a.level!.structuralFingerprint),
      );
      expect(a.level!.certificate.verify(started(a.level!)), isTrue);
      expect(a.level!.difficulty['maxDirectBlockers'], 2);
      expect(a.level!.difficulty['criticalDecisions'], isNull);
      expect(jsonEncode(a.level!.toJson()), isNotEmpty);
    },
  );
  test('all five mechanic profiles and combined Linked/Future replay real wins', () {
    for (final mechanic in GenerationMechanic.values) {
      final r = generator.generate(
        GenerationConfiguration(
          seed: 6,
          cargoCount: 4,
          profile: profile(),
          mechanic: mechanic,
        ),
      );
      expect(
        r.status,
        GenerationStatus.verified,
        reason: '${mechanic.name}: ${r.detail}',
      );
      expect(
        r.level!.certificate.verify(started(r.level!)),
        isTrue,
        reason: mechanic.name,
      );
      // ignore: avoid_print
      print(
        '${mechanic.name}: generation=${r.microseconds}us states=${r.solver!.visited} commands=${r.level!.certificate.steps.length}',
      );
    }
  });
  test('narrow, irregular and large profiles use actual geometry and bounded search', () {
    for (final (count, arena, layers) in [
      (6, profile(narrow: true), 3),
      (6, profile(irregular: true), 3),
      (30, profile(), 3),
      (48, profile(), 4),
      (96, profile(), 4),
    ]) {
      final r = generator.generate(
        GenerationConfiguration(
          seed: 2,
          cargoCount: count,
          profile: arena,
          layers: layers,
          maxAttempts: 1,
          solverBudget: SolverBudget(
            strategy: SolverStrategy.greedy,
            maxVisited: 2500,
            maxExpanded: 500,
            maxDepth: 120,
            maxBytes: 64000000,
          ),
        ),
      );
      // ignore: avoid_print
      print(
        'cargo=$count status=${r.status.name} us=${r.microseconds} states=${r.solver?.visited} bytes=${r.solver?.bytes}',
      );
      expect(
        [GenerationStatus.verified, GenerationStatus.budgetExhausted],
        contains(r.status),
        reason: r.detail,
      );
      if (r.level != null)
        expect(r.level!.certificate.verify(started(r.level!)), isTrue);
    }
  });
  test(
    'invalid policies, impossible geometry and search limits reject safely',
    () {
      expect(
        () => GenerationConfiguration(
          seed: -1,
          cargoCount: 6,
          profile: profile(),
        ),
        throwsArgumentError,
      );
      expect(
        () =>
            GenerationConfiguration(seed: 1, cargoCount: 0, profile: profile()),
        throwsArgumentError,
      );
      final tooMany = generator.generate(
        GenerationConfiguration(
          seed: 1,
          cargoCount: 1000,
          profile: profile(),
          maxAttempts: 1,
        ),
      );
      expect(tooMany.status, GenerationStatus.rejected);
      expect(tooMany.level, isNull);
      final budget = generator.generate(
        GenerationConfiguration(
          seed: 1,
          cargoCount: 6,
          profile: profile(),
          maxAttempts: 1,
          solverBudget: SolverBudget(maxVisited: 1),
        ),
      );
      expect(budget.status, GenerationStatus.budgetExhausted);
      expect(budget.level, isNull);
    },
  );
  test(
    'tactical generated content proves both a winning and a wrong-ship route',
    () {
      final r = generator.generate(
        GenerationConfiguration(
          seed: 7,
          cargoCount: 3,
          profile: profile(),
          layers: 2,
          tactical: true,
          colors: 2,
          retrievals: 0,
        ),
      );
      expect(r.status, GenerationStatus.verified, reason: r.detail);
      final state = started(r.level!);
      final branches = enumerateLegalActions(state).commands
          .whereType<TransferCargo>()
          .toList();
      final statuses = <SolverStatus>[];
      for (final c in branches) {
        final next = const GameEngine().execute(state, c).state;
        statuses.add(
          const PuzzleSolver()
              .solve(next, budget: SolverBudget(maxExpanded: 1000))
              .status,
        );
      }
      expect(
        statuses,
        containsAll([SolverStatus.solved, SolverStatus.unsolvable]),
      );
    },
  );
  test('generated Endless adapter preserves the old state and validates the merged finite horizon', () {
    final config = EndlessDevelopment.configuration(
      provider: const VerifiedGeneratedEndlessProvider(
        fallback: DevelopmentEndlessProvider(),
      ),
    );
    final journal = EndlessJournal(
      initialConfiguration: config,
      sessionId: EntityId('generated-run'),
    );
    for (var i = 0; i < 6; i++) {
      final hint = const AssistanceQueries().hint(journal.state)!;
      final command = TransferCargo(
        sessionId: journal.state.sessionId,
        expectedVersion: journal.state.version,
        transfer: CargoTransferCommand(
          cargoId: hint.cargoId!,
          source: journal.state.transfer.locate(hint.cargoId!)!.address,
          destination: hint.destination!,
        ),
      );
      expect(journal.execute(command).isApplied, isTrue);
    }
    expect(journal.state.movesUsed, 6);
    expect(journal.state.runtime.endlessIssue, isNull);
    expect(journal.state.runtime.sequence, greaterThan(0));
    expect(journal.state.transfer.yard.activeCargoCount, greaterThan(0));
    final save = journal.snapshot('owner');
    final loaded = EndlessJournal.restore(
      save,
      configuration: config,
      owner: 'owner',
      resumedSessionId: EntityId('continued'),
    );
    expect(loaded.state.movesUsed, 6);
    expect(
      EndlessStatistics(loaded.state).physicalShipped,
      EndlessStatistics(journal.state).physicalShipped,
    );
  });
}
