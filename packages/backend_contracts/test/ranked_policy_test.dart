import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/ranked_policy.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

Map<String, Object?> winningSubmission(String run, int seed) {
  final journal = RankedPolicy.journal(run, seed),
      commands = <Map<String, Object?>>[];
  for (var n = 0; n < RankedPolicy.goal; n++) {
    final hint = const AssistanceQueries().hint(journal.state)!;
    final c = TransferCargo(
      sessionId: journal.state.sessionId,
      expectedVersion: journal.state.version,
      transfer: CargoTransferCommand(
        cargoId: hint.cargoId!,
        source: journal.state.transfer.locate(hint.cargoId!)!.address,
        destination: hint.destination!,
      ),
    );
    if (!journal.execute(c).isApplied)
      throw StateError('Fixture command rejected');
    commands.add(encodeGameCommand(c));
  }
  final end = EndEndlessRun(
    sessionId: journal.state.sessionId,
    expectedVersion: journal.state.version,
  );
  if (!journal.execute(end).isApplied) throw StateError('Fixture end rejected');
  commands.add(encodeGameCommand(end));
  return {
    'protocol': 1,
    'run': run,
    'operation': operationUuid(),
    'policy': RankedPolicy.id,
    'initialFingerprint': RankedPolicy.issued(
      run,
      seed,
      DateTime.utc(2026),
      DateTime.utc(2027),
    )['initialFingerprint'],
    'commands': commands,
  };
}

void main() {
  const run = 'aaaaaaaa-aaaa-4aaa-aaaa-aaaaaaaaaaaa', seed = 817;
  test('real two-wave finite replay computes score from existing engine', () {
    final result = RankedPolicy.replay(run, seed, winningSubmission(run, seed));
    expect(result.score, greaterThan(0));
    expect(result.metrics['physicalCargo'], 12);
    expect(result.metrics['assistance'], 0);
    expect(result.metrics['activeMilliseconds'], 0);
  });
  test('ranked configuration disables all helpers and clock advantage', () {
    final c = RankedPolicy.configuration(seed);
    expect(c.assistance, isNull);
    expect(c.undoLimit, 0);
    expect(c.checkpointPolicy, isNull);
    expect(c.timePolicy, isNull);
    expect(c.futureMove, isNull);
    expect(c.linkedCargo, isNull);
    expect(c.transformation, isNull);
  });
  test('client score/state/wallet and seed spoofing are rejected', () {
    final value = winningSubmission(run, seed);
    for (final extra in ['score', 'state', 'wallet', 'seed', 'checkpoint']) {
      expect(
        () => RankedPolicy.replay(run, seed, {...value, extra: 999999}),
        throwsFormatException,
      );
    }
    expect(
      () => RankedPolicy.replay(run, seed + 1, value),
      throwsFormatException,
    );
  });
  test('missing/reordered/foreign and extra-field commands fail closed', () {
    final value = winningSubmission(run, seed),
        original = value['commands'] as List;
    expect(
      () => RankedPolicy.replay(run, seed, {
        ...value,
        'commands': original.take(2).toList(),
      }),
      throwsFormatException,
    );
    final reverse = original.reversed.toList();
    expect(
      () => RankedPolicy.replay(run, seed, {...value, 'commands': reverse}),
      throwsFormatException,
    );
    final changed = [
      {...(original.first as Map), 'session': 'other'},
      ...original.skip(1),
    ];
    expect(
      () => RankedPolicy.replay(run, seed, {...value, 'commands': changed}),
      throwsFormatException,
    );
    final extra = [
      {...(original.first as Map), 'clock': 999999},
      ...original.skip(1),
    ];
    expect(
      () => RankedPolicy.replay(run, seed, {...value, 'commands': extra}),
      throwsFormatException,
    );
  });
  test(
    'bounded JSON and unsupported command policies reject before replay',
    () {
      var deep = <String, Object?>{};
      for (var n = 0; n < 20; n++) {
        deep = {'next': deep};
      }
      expect(boundedJsonTree(deep), isFalse);
      final value = winningSubmission(run, seed),
          first = (value['commands'] as List).first as Map;
      expect(
        () => RankedPolicy.replay(run, seed, value, milliseconds: -1),
        throwsFormatException,
      );
      expect(
        () => RankedPolicy.replay(run, seed, {
          ...value,
          'commands': List.filled(129, first),
        }),
        throwsFormatException,
      );
      for (final kind in [
        'undo',
        'restore',
        'clock',
        'future',
        'transform',
        'checkpoint',
      ]) {
        expect(
          () => RankedPolicy.replay(run, seed, {
            ...value,
            'commands': [
              {...first, 'kind': kind},
            ],
          }),
          throwsFormatException,
        );
      }
    },
  );
}
