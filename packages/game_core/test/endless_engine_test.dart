import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

GameCommandResult shipOne(EndlessJournal run) {
  final s = run.state;
  final cargo = const CargoAccessibility()
      .accessibleCargo(s.transfer.yard)
      .firstWhere(
        (c) => const GameQueries().selectCargo(s, c.cargoId).targets.isNotEmpty,
      )
      .cargoId;
  final selection = const GameQueries().selectCargo(s, cargo);
  return run.execute(
    TransferCargo(
      sessionId: s.sessionId,
      expectedVersion: s.version,
      transfer: CargoTransferCommand(
        cargoId: cargo,
        source: s.transfer.locate(cargo)!.address,
        destination: CargoDestination.ship(selection.targets.first.shipId),
      ),
    ),
  );
}

void main() {
  test('short deterministic serialization and replay capacity measurement', () {
    final c = EndlessDevelopment.configuration();
    final run = EndlessJournal(
      initialConfiguration: c,
      sessionId: EntityId('measured'),
    );
    final clock = Stopwatch()..start();
    for (var i = 0; i < 100; i++) {
      expect(shipOne(run).isApplied, isTrue);
    }
    final commands = clock.elapsedMicroseconds;
    clock.reset();
    final raw = jsonEncode(run.snapshot('owner'));
    final encode = clock.elapsedMicroseconds;
    clock.reset();
    final loaded = EndlessJournal.restore(
      jsonDecode(raw),
      configuration: c,
      owner: 'owner',
      resumedSessionId: EntityId('measured-resume'),
    );
    final replay = clock.elapsedMicroseconds;
    expect(loaded.state.movesUsed, 100);
    expect(loaded.state.transfer.fleet.loadingPoints, hasLength(3));
    expect(loaded.state.transfer.yard.activeCargoCount, lessThanOrEqualTo(96));
    // Desktop debug/JIT smoke evidence, not a device FPS guarantee.
    // ignore: avoid_print
    print(
      'Endless smoke: commands100=$commands us; encode=$encode us; replay=$replay us; bytes=${utf8.encode(raw).length}; records=${run.entryCount}',
    );
  });
  test(
    'provider failure is a technical state, not a fake loss or partial batch',
    () {
      final c = EndlessDevelopment.configuration(
        provider: const BrokenProvider(),
      );
      final run = EndlessJournal(
        initialConfiguration: c,
        sessionId: EntityId('run'),
      );
      GameCommandResult? failed;
      for (var i = 0; i < 6 && run.state.runtime.endlessIssue == null; i++) {
        failed = shipOne(run);
      }
      expect(
        run.state.runtime.endlessIssue,
        EndlessContentIssue.providerFailed,
      );
      expect(run.state.outcome!.kind, GameOutcomeKind.incomplete);
      expect(run.state.isTerminal, isFalse);
      expect(failed!.state.transfer, same(failed.transfer!.state));
      final restored = EndlessJournal.restore(
        run.snapshot('owner'),
        configuration: c,
        owner: 'owner',
        resumedSessionId: EntityId('restored'),
      );
      expect(
        restored.state.runtime.endlessIssue,
        EndlessContentIssue.providerFailed,
      );
      expect(restored.state.movesUsed, run.state.movesUsed);
    },
  );
  test('over-capacity provider queue is atomically rejected', () {
    final run = EndlessJournal(
      initialConfiguration: EndlessDevelopment.configuration(
        provider: const OversizedProvider(),
      ),
      sessionId: EntityId('run'),
    );
    GameCommandResult? result;
    for (var i = 0; i < 6 && run.state.runtime.endlessIssue == null; i++) {
      result = shipOne(run);
    }
    expect(run.state.runtime.endlessIssue, EndlessContentIssue.invalidContent);
    expect(run.state.transfer, same(result!.transfer!.state));
    expect(run.state.transfer.fleet.queue.ships.length, lessThanOrEqualTo(6));
  });
  test('explicit record budget preserves the last valid state and never invents a result', () {
    final run = EndlessJournal(
      initialConfiguration: EndlessDevelopment.configuration(journalLimit: 3),
      sessionId: EntityId('run'),
    );
    shipOne(run);
    shipOne(run);
    final before = run.state;
    final result = shipOne(run);
    expect(result.isApplied, isFalse);
    expect(result.issue, GameCommandIssue.persistenceBudgetReached);
    expect(run.state, same(before));
    expect(run.state.isTerminal, isFalse);
    expect(run.snapshot('owner')['canonical'], isA<Map>());
  });
  test('ending is distinct from loss and cannot be resumed or duplicated', () {
    final c = EndlessDevelopment.configuration();
    final run = EndlessJournal(
      initialConfiguration: c,
      sessionId: EntityId('run'),
    );
    final before = run.state;
    expect(
      run
          .execute(
            EndEndlessRun(
              sessionId: before.sessionId,
              expectedVersion: before.version,
            ),
          )
          .isApplied,
      isTrue,
    );
    expect(run.state.runtime.ended, isTrue);
    expect(run.state.isTerminal, isFalse);
    expect(
      run
          .execute(
            ResumeGame(
              sessionId: run.state.sessionId,
              expectedVersion: run.state.version,
            ),
          )
          .isApplied,
      isFalse,
    );
    final resumed = EndlessJournal.restore(
      run.snapshot('owner'),
      configuration: c,
      owner: 'owner',
      resumedSessionId: EntityId('new-incarnation'),
    );
    expect(resumed.state.runtime.ended, isTrue);
    expect(
      resumed
          .execute(
            ResumeGame(
              sessionId: resumed.state.sessionId,
              expectedVersion: resumed.state.version,
            ),
          )
          .isApplied,
      isFalse,
    );
  });
  test('real repeated waves, FIFO, stages, bounded active arena, deterministic seed', () {
    final config = EndlessDevelopment.configuration();
    final a = EndlessJournal(
      initialConfiguration: config,
      sessionId: EntityId('run'),
    );
    final b = EndlessJournal(
      initialConfiguration: config,
      sessionId: EntityId('run'),
    );
    for (var i = 0; i < 42; i++) {
      final ar = shipOne(a), br = shipOne(b);
      expect(
        ar.isApplied,
        isTrue,
        reason:
            '${ar.issue}/${ar.transfer?.issue}/${a.state.runtime.endlessIssue}',
      );
      expect(br.isApplied, isTrue);
      expect(a.state.runtime.endlessIssue, isNull);
      expect(a.state.status, GameSessionStatus.active);
      expect(a.state.transfer.yard.activeCargoCount, lessThanOrEqualTo(96));
      expect(a.state.transfer.fleet.loadingPoints, hasLength(3));
      expect(a.state.transfer.fleet.queue.ships.length, lessThanOrEqualTo(6));
      expect(
        jsonEncode(canonicalGameState(a.state)),
        jsonEncode(canonicalGameState(b.state)),
      );
    }
    expect(a.state.runtime.stage, 2);
    expect(a.state.runtime.waveRoots.length, greaterThan(3));
    expect(a.state.transfer.fleet.departedShips.length, greaterThan(10));
    expect(a.state.isTerminal, isFalse);
  });
  test('real save, JSON reload, pause, resume and stale callbacks', () {
    final config = EndlessDevelopment.configuration();
    final run = EndlessJournal(
      initialConfiguration: config,
      sessionId: EntityId('run'),
    );
    for (var i = 0; i < 9; i++) {
      expect(shipOne(run).isApplied, isTrue);
    }
    final snapshot = jsonDecode(jsonEncode(run.snapshot('guest/one')));
    final loaded = EndlessJournal.restore(
      snapshot,
      configuration: config,
      owner: 'guest/one',
      resumedSessionId: EntityId('resumed'),
    );
    expect(loaded.state.status, GameSessionStatus.paused);
    expect(loaded.state.movesUsed, run.state.movesUsed);
    expect(loaded.state.runtime.stage, run.state.runtime.stage);
    expect(loaded.state.transfer.cargoIds, run.state.transfer.cargoIds);
    expect(
      loaded
          .execute(
            ResumeGame(
              sessionId: EntityId('run'),
              expectedVersion: run.state.version,
            ),
          )
          .isApplied,
      isFalse,
    );
    expect(
      loaded
          .execute(
            ResumeGame(
              sessionId: loaded.state.sessionId,
              expectedVersion: loaded.state.version,
            ),
          )
          .isApplied,
      isTrue,
    );
    expect(shipOne(loaded).isApplied, isTrue);
    final again = EndlessJournal.restore(
      jsonDecode(jsonEncode(loaded.snapshot('guest/one'))),
      configuration: config,
      owner: 'guest/one',
      resumedSessionId: EntityId('again'),
    );
    expect(again.state.movesUsed, loaded.state.movesUsed);
  });
  test(
    'corrupt, future schema, foreign owner and changed provider are rejected',
    () {
      final config = EndlessDevelopment.configuration();
      final run = EndlessJournal(
        initialConfiguration: config,
        sessionId: EntityId('run'),
      );
      for (final field in [
        'schema',
        'owner',
        'providerVersion',
        'canonical',
        'commands',
      ]) {
        final data = jsonDecode(jsonEncode(run.snapshot('guest/one'))) as Map;
        data[field] = field == 'schema' ? 99 : 'bad';
        expect(
          () => EndlessJournal.restore(
            data,
            configuration: config,
            owner: 'guest/one',
            resumedSessionId: EntityId('resume'),
          ),
          throwsA(isA<EndlessSnapshotException>()),
        );
      }
    },
  );
}

final class BrokenProvider implements EndlessContentProvider {
  const BrokenProvider();
  @override
  String get id => 'broken';
  @override
  int get version => 1;
  @override
  EndlessWave provide(EndlessRequest r) =>
      throw StateError('unavailable content service');
}

final class OversizedProvider implements EndlessContentProvider {
  const OversizedProvider();
  @override
  String get id => 'invalid-capacity';
  @override
  int get version => 1;
  @override
  EndlessWave provide(EndlessRequest r) => DevelopmentEndlessProvider.batch(
    namespace: r.namespace,
    seed: r.seed,
    stage: r.stage,
    shipCount: r.shipSlots + 1,
    cargoRequested: r.cargoRequested,
  );
}
