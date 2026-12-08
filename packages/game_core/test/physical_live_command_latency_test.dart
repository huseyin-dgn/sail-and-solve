import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_advanced_endless_test.dart' as advanced;
import 'physical_advanced_live_renewal_test.dart' as live;

void main() {
  test('manual rolling actual command latency and archive bounds', () {
    final configuration =
        PhysicalAdvancedDynamicEndlessDevelopment.configuration(
          variedWaves: true,
          manualBalance: true,
        );
    final journal = EndlessJournal(
      initialConfiguration: configuration,
      sessionId: EntityId('latency-manual-rolling'),
    );
    const planner = PhysicalAdvancedRenewalPlanner();
    final timings = <int>[];
    final ordinary = <int>[], renewal = <int>[], archive = <int>[];
    var transitions = 0;
    for (
      var pass = 0;
      pass < 28 && journal.state.runtime.archive.waves < 4;
      pass++
    ) {
      final before = journal.state;
      final proposed = planner.certifyRetained(before);
      expect(proposed, isNotNull);
      final (initial, proof) = proposed!;
      expect(proof.verify(initial), isTrue);
      var changed = false;
      for (final step in proof.steps) {
        final prior = journal.state;
        final command = live.rebase(step['command'] as Map, prior);
        final watch = Stopwatch()..start();
        final result = advanced.apply(journal, command);
        watch.stop();
        timings.add(watch.elapsedMicroseconds);
        final state = journal.state;
        if (state.runtime.sequence != prior.runtime.sequence) {
          renewal.add(watch.elapsedMicroseconds);
        } else if (state.runtime.archive.waves != prior.runtime.archive.waves) {
          archive.add(watch.elapsedMicroseconds);
        } else {
          ordinary.add(watch.elapsedMicroseconds);
        }
        expect(
          result.events.any((e) => e.kind == GameEventKind.futureMoveFailed),
          isFalse,
        );
        expect(state.runtime.waveRoots.length, lessThanOrEqualTo(2));
        expect(
          state.transfer.yard.physicalIndex!.geometry.placements.length,
          lessThanOrEqualTo(38),
        );
        if (state.runtime.sequence != prior.runtime.sequence ||
            state.runtime.archive.waves != prior.runtime.archive.waves) {
          transitions++;
          changed = true;
          break;
        }
      }
      expect(changed, isTrue);
    }
    expect(journal.state.runtime.archive.waves, greaterThanOrEqualTo(4));
    expect(transitions, greaterThanOrEqualTo(4));
    journal.compact();
    expect(journal.lastCompactionError, isNull);
    final bytes = utf8.encode(jsonEncode(journal.snapshot('owner'))).length;
    expect(bytes, lessThan(1024 * 1024));
    timings.sort();
    int percentile(int n) => timings[((timings.length * n + 99) ~/ 100) - 1];
    String summary(List<int> values) {
      if (values.isEmpty) return 'n=0';
      values.sort();
      final p95 = values[((values.length * 95 + 99) ~/ 100) - 1];
      return 'n=${values.length} p95Us=$p95 maxUs=${values.last}';
    }

    expect(ordinary.length + renewal.length + archive.length, timings.length);
    expect(renewal, isNotEmpty);
    // ignore: avoid_print
    print(
      'live commands=${timings.length} p50Us=${percentile(50)} '
      'p95Us=${percentile(95)} maxUs=${timings.last} snapshotBytes=$bytes',
    );
    // ignore: avoid_print
    print(
      'ordinary ${summary(ordinary)}; renewal ${summary(renewal)}; '
      'archive-only ${summary(archive)}',
    );
  }, timeout: const Timeout(Duration(minutes: 5)));
}
