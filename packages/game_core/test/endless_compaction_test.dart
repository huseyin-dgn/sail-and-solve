import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'endless_engine_test.dart' as flow;
import 'generator_test.dart' as fixtures;

final class NoContent implements EndlessContentProvider {
  const NoContent();
  @override
  String get id => 'no-further-content';
  @override
  int get version => 1;
  @override
  EndlessWave? provide(EndlessRequest request) => null;
}

EndlessJournal load(EndlessJournal journal, String id) =>
    EndlessJournal.restore(
      jsonDecode(jsonEncode(journal.snapshot('owner'))),
      configuration: journal.initialConfiguration,
      owner: 'owner',
      resumedSessionId: EntityId(id),
    );
void resume(EndlessJournal j) => j.execute(
  ResumeGame(sessionId: j.state.sessionId, expectedVersion: j.state.version),
);

void main() {
  test('settled archives preserve five mechanics, counters and next content after replay', () {
    for (final mechanic in GenerationMechanic.values.where(
      (m) => m != GenerationMechanic.ordinary,
    )) {
      final generated = const ProceduralLevelGenerator()
          .generate(
            GenerationConfiguration(
              seed: 6,
              cargoCount: 4,
              profile: fixtures.profile(),
              mechanic: mechanic,
            ),
          )
          .level!;
      final config = EndlessDevelopment.configuration(
        initial: generated.configuration,
        placements: generated.placements,
        checkpointInterval: null,
      );
      final a = EndlessJournal(
        initialConfiguration: config,
        sessionId: EntityId('mechanic'),
      );
      final b = EndlessJournal(
        initialConfiguration: config,
        sessionId: EntityId('mechanic'),
      );
      final remap = <String, String>{};
      Object? rebound(Object? value) {
        if (value is String) return remap[value] ?? value;
        if (value is List) return value.map(rebound).toList();
        if (value is Map)
          return {
            for (final e in value.entries)
              remap[e.key] ?? e.key: rebound(e.value),
          };
        return value;
      }

      for (final step in generated.certificate.steps) {
        final command =
            Map<String, Object?>.from(rebound(step['command']) as Map)
              ..['session'] = a.state.sessionId.value
              ..['version'] = a.state.version;
        final result = a.execute(decodeGameCommand(command, a.state));
        expect(
          result.isApplied,
          true,
          reason: '${mechanic.name}: ${result.issue}',
        );
        expect(b.execute(decodeGameCommand(command, b.state)).isApplied, true);
        if (result.transformation != null) {
          final expected =
              jsonDecode(
                    step['after'] as String,
                  )['transformation']['records'].last['outputs']
                  as List;
          final actual = result.transformation!.record.outputs;
          for (var i = 0; i < actual.length; i++)
            remap[expected[i]['id'] as String] = actual[i].id.value;
        }
      }
      final progressionFacts = playerSessionMetrics(a.state);
      a.compact();
      expect(
        playerSessionMetrics(a.state),
        progressionFacts,
        reason: 'settled mechanic facts: ${mechanic.name}',
      );
      expect(a.state.runtime.archive.goals, 4, reason: mechanic.name);
      expect(EndlessStatistics(a.state).physicalShipped, 4);
      expect(
        endlessSemanticFingerprint(a.state),
        endlessSemanticFingerprint(b.state),
        reason: mechanic.name,
      );
      final loaded = load(a, 'loaded');
      expect(EndlessStatistics(loaded.state).physicalShipped, 4);
      expect(loaded.state.runtime.mechanics, b.state.runtime.mechanics);
      expect(
        playerSessionMetrics(loaded.state),
        progressionFacts,
        reason: 'restored player facts: ${mechanic.name}',
      );
      // Retry the initial geometry-boundary content issue after the arena has
      // safely emptied. Both paths receive the exact same next provider batch.
      for (final j in [a, b])
        j.execute(
          RetryEndlessContent(
            sessionId: j.state.sessionId,
            expectedVersion: j.state.version,
          ),
        );
      expect(a.state.runtime.endlessIssue, isNull, reason: mechanic.name);
      expect(
        endlessSemanticFingerprint(a.state),
        endlessSemanticFingerprint(b.state),
        reason: mechanic.name,
      );
      for (var i = 0; i < 2; i++) {
        a.execute(enumerateLegalActions(a.state).commands.first);
        b.execute(enumerateLegalActions(b.state).commands.first);
        expect(
          endlessSemanticFingerprint(a.state),
          endlessSemanticFingerprint(b.state),
          reason: mechanic.name,
        );
      }
    }
  });
  test('multiple archive checkpoints preserve deterministic cargo flow and bounded live history', () {
    final compacted = EndlessJournal(
      initialConfiguration: EndlessDevelopment.configuration(
        checkpointInterval: 16,
      ),
      sessionId: EntityId('flow'),
    );
    final reference = EndlessJournal(
      initialConfiguration: EndlessDevelopment.configuration(
        checkpointInterval: null,
      ),
      sessionId: EntityId('flow'),
    );
    final sizes = <int>[];
    final clock = Stopwatch()..start();
    for (var i = 0; i < 240; i++) {
      expect(flow.shipOne(compacted).isApplied, true, reason: 'compact $i');
      expect(flow.shipOne(reference).isApplied, true, reason: 'reference $i');
      expect(
        endlessSemanticFingerprint(compacted.state),
        endlessSemanticFingerprint(reference.state),
        reason: 'step $i',
      );
      expect(compacted.state.transfer.fleet.departedShips.length, lessThan(20));
      expect(compacted.entryCount, lessThan(16));
      if (i % 32 == 0)
        sizes.add(jsonEncode(compacted.snapshot('owner')).length);
    }
    expect(compacted.state.runtime.archive.shipped, greaterThan(200));
    expect(EndlessStatistics(compacted.state).physicalShipped, 240);
    final restored = load(compacted, 'final-resume');
    expect(EndlessStatistics(restored.state).physicalShipped, 240);
    // ignore: avoid_print
    print(
      '240 cargo commands archives: ${clock.elapsedMicroseconds}us sizes=$sizes journal=${compacted.entryCount} archived=${compacted.state.runtime.archive.toJson()}',
    );
  });
  test('canonical checkpoint and legacy replay produce equal resume and subsequent commands', () {
    final config = EndlessDevelopment.configuration(
      assistance: EndlessDevelopment.assistance(),
    );
    final original = EndlessJournal(
      initialConfiguration: config,
      sessionId: EntityId('run'),
    );
    original.execute(
      UseAssistance(
        sessionId: original.state.sessionId,
        expectedVersion: original.state.version,
        kind: AssistanceKind.storageCapacity,
      ),
    );
    original.execute(
      enumerateLegalActions(original.state).commands
          .whereType<TransferCargo>()
          .first,
    );
    final legacy = original.snapshot('owner');
    final bytes = original.compact();
    expect(original.entryCount, 0);
    expect(original.compactionCount, 1);
    expect(original.state.runtime.used[AssistanceKind.storageCapacity], 1);
    final a = load(original, 'resume');
    final b = EndlessJournal.restore(
      legacy,
      configuration: config,
      owner: 'owner',
      resumedSessionId: EntityId('resume'),
    );
    expect(canonicalGameState(a.state), canonicalGameState(b.state));
    resume(a);
    resume(b);
    for (var i = 0; i < 18; i++) {
      final ca = enumerateLegalActions(a.state).commands
          .whereType<TransferCargo>()
          .first;
      final cb = enumerateLegalActions(b.state).commands
          .whereType<TransferCargo>()
          .first;
      expect(a.execute(ca).isApplied, true);
      expect(b.execute(cb).isApplied, true);
      expect(canonicalGameState(a.state), canonicalGameState(b.state));
    }
    // ignore: avoid_print
    print('checkpoint bytes=$bytes');
  });
  test('failed compaction is atomic and corrupt/future/wrong owner checkpoints reject', () {
    final j = EndlessJournal(
      initialConfiguration: EndlessDevelopment.configuration(),
      sessionId: EntityId('run'),
    );
    final before = j.snapshot('owner');
    expect(
      () => j.compact(commitCheck: (_) => false),
      throwsA(isA<EndlessSnapshotException>()),
    );
    expect(j.snapshot('owner'), before);
    j.compact();
    for (final field in ['schema', 'owner', 'checkpoint']) {
      final save = jsonDecode(jsonEncode(j.snapshot('owner'))) as Map;
      save[field] = field == 'schema' ? 99 : 'bad';
      expect(
        () => EndlessJournal.restore(
          save,
          configuration: j.initialConfiguration,
          owner: 'owner',
          resumedSessionId: EntityId('next'),
        ),
        throwsA(isA<EndlessSnapshotException>()),
      );
    }
  });
  test('checkpoint restores five mechanics, pending reservations, rights and lineage', () {
    for (final mechanic in GenerationMechanic.values.where(
      (m) => m != GenerationMechanic.ordinary,
    )) {
      final generated = const ProceduralLevelGenerator()
          .generate(
            GenerationConfiguration(
              seed: 6,
              cargoCount: 4,
              profile: fixtures.profile(),
              mechanic: mechanic,
            ),
          )
          .level!;
      final config = EndlessDevelopment.configuration(
        initial: generated.configuration,
        placements: generated.placements,
        provider: const NoContent(),
      );
      final j = EndlessJournal(
        initialConfiguration: config,
        sessionId: EntityId('run'),
      );
      final actions = enumerateLegalActions(j.state).commands;
      final action = mechanic == GenerationMechanic.transformation
          ? actions.whereType<TransformCargo>().first
          : mechanic == GenerationMechanic.linked ||
                mechanic == GenerationMechanic.linkedFuture
          ? actions.whereType<TransferCargoGroup>().first
          : actions.whereType<TransferCargo>().first;
      expect(j.execute(action).isApplied, true);
      final legacy = j.snapshot('owner');
      j.compact();
      final a = load(j, 'same');
      final b = EndlessJournal.restore(
        legacy,
        configuration: config,
        owner: 'owner',
        resumedSessionId: EntityId('same'),
      );
      expect(
        canonicalGameState(a.state),
        canonicalGameState(b.state),
        reason: mechanic.name,
      );
      resume(a);
      resume(b);
      for (var i = 0; i < 2; i++) {
        final aa = enumerateLegalActions(a.state).commands.first;
        final bb = enumerateLegalActions(b.state).commands.first;
        expect(a.execute(aa).isApplied, b.execute(bb).isApplied);
        expect(
          canonicalGameState(a.state),
          canonicalGameState(b.state),
          reason: mechanic.name,
        );
      }
    }
  });
  test('accelerated actual clock commands pass 20,000 with bounded journal and multiple restores', () {
    var j = EndlessJournal(
      initialConfiguration: EndlessDevelopment.configuration(),
      sessionId: EntityId('long'),
    );
    final legacy = EndlessJournal(
      initialConfiguration: EndlessDevelopment.configuration(
        checkpointInterval: null,
      ),
      sessionId: EntityId('legacy'),
    );
    final watch = Stopwatch()..start();
    for (var i = 1; i <= 20100; i++) {
      if (i < 20000)
        expect(
          legacy
              .execute(
                AdvanceGameTime(
                  sessionId: legacy.state.sessionId,
                  expectedVersion: legacy.state.version,
                  activeMilliseconds: i,
                ),
              )
              .isApplied,
          true,
        );
      final r = j.execute(
        AdvanceGameTime(
          sessionId: j.state.sessionId,
          expectedVersion: j.state.version,
          activeMilliseconds: i,
        ),
      );
      expect(r.isApplied, true, reason: '$i ${r.issue}');
      expect(j.entryCount, lessThan(128));
      if (i == 10000 || i == 20000) {
        j = load(j, 'resume-$i');
        resume(j);
      }
    }
    expect(j.compactionCount, greaterThan(100));
    expect(j.state.activeElapsedMilliseconds, 20100);
    expect(j.state.movesUsed, 0);
    final watchRestore = Stopwatch()..start();
    final restored = load(j, 'last');
    watchRestore.stop();
    expect(restored.state.activeElapsedMilliseconds, 20100);
    expect(legacy.entryCount, 20000);
    final migrated = EndlessJournal.restore(
      legacy.snapshot('owner'),
      configuration: EndlessDevelopment.configuration(),
      owner: 'owner',
      resumedSessionId: EntityId('migrated'),
    );
    expect(migrated.compactionCount, 1);
    expect(migrated.entryCount, 0);
    expect(migrated.state.activeElapsedMilliseconds, 19999);
    resume(migrated);
    expect(
      migrated
          .execute(
            AdvanceGameTime(
              sessionId: migrated.state.sessionId,
              expectedVersion: migrated.state.version,
              activeMilliseconds: 20001,
            ),
          )
          .isApplied,
      true,
    );
    // ignore: avoid_print
    print(
      '20100 clock commands: ${watch.elapsedMicroseconds}us bytes=${jsonEncode(j.snapshot('owner')).length} journal=${j.entryCount} compactions=${j.compactionCount} restore=${watchRestore.elapsedMicroseconds}us',
    );
  });
}
