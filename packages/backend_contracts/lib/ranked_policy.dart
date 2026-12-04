import 'dart:convert';

import 'package:game_core/game_core.dart';

import 'backend_contracts.dart';

/// Deliberately finite, ordinary-mechanic beta policy. Offline Endless retains
/// its existing time, assistance, compaction and personal-reward behavior.
abstract final class RankedPolicy {
  static const id = 'ranked-endless-beta-v1';
  static const goal = 12, maximumCommands = 128, maximumBytes = 262144;
  static final score = EndlessScorePolicy(
    id: id,
    version: 1,
    weights: {
      PlayerMetric.obligations: 10,
      PlayerMetric.ships: 20,
      PlayerMetric.waves: 50,
    },
    penalties: {PlayerMetric.moves: 1},
  );
  static GameConfiguration configuration(int seed) {
    final base = EndlessDevelopment.configuration(
      seed: seed,
      journalLimit: maximumCommands + 2,
      checkpointInterval: null,
    );
    return GameConfiguration(
      id: EntityId(id),
      mode: GameMode.endless,
      initialTransfer: base.initialTransfer,
      matchingCatalog: base.matching.catalog,
      arenaProfile: base.arenaProfile,
      groups: base.groups,
      endless: base.endless,
      undoLimit: 0,
    ); // No clock policy, assistance, undo or checkpoint.
  }

  static EndlessJournal journal(String run, int seed) => EndlessJournal(
    initialConfiguration: configuration(seed),
    sessionId: EntityId('ranked/$run'),
  );
  static Map<String, Object?> issued(
    String run,
    int seed,
    DateTime issued,
    DateTime expires,
  ) {
    final initial = journal(run, seed).state;
    return {
      'protocol': 1,
      'run': run,
      'seed': seed,
      'policy': id,
      'contentVersion': 1,
      'scoreVersion': 1,
      'initialFingerprint': gameStateFingerprint(initial),
      'issuedAt': issued.toUtc().toIso8601String(),
      'expiresAt': expires.toUtc().toIso8601String(),
      'goal': goal,
      'maximumCommands': maximumCommands,
    };
  }

  static ReplayOutcome replay(
    String run,
    int seed,
    Map<String, Object?> submission, {
    int milliseconds = 750,
  }) {
    const keys = {
      'protocol',
      'run',
      'operation',
      'policy',
      'initialFingerprint',
      'commands',
    };
    if (submission.keys.any((k) => !keys.contains(k)) ||
        submission.length != keys.length ||
        submission['protocol'] != 1 ||
        submission['run'] != run ||
        submission['policy'] != id ||
        !validUuid(submission['operation'] as String? ?? '') ||
        utf8.encode(canonicalJson(submission)).length > maximumBytes)
      throw const FormatException('invalid_submission');
    final commands = submission['commands'];
    if (commands is! List ||
        commands.isEmpty ||
        commands.length > maximumCommands)
      throw const FormatException('command_limit');
    final transcript = journal(run, seed), watch = Stopwatch()..start();
    if (submission['initialFingerprint'] !=
        gameStateFingerprint(transcript.state))
      throw const FormatException('fingerprint_mismatch');
    for (final raw in commands) {
      if (watch.elapsedMilliseconds > milliseconds)
        throw const FormatException('replay_budget');
      if (raw is! Map ||
          !['transfer', 'end', 'pause', 'resume'].contains(raw['kind']) ||
          raw['session'] != transcript.state.sessionId.value ||
          raw['version'] != transcript.state.version ||
          transcript.state.runtime.ended)
        throw const FormatException('invalid_command');
      final command = decodeGameCommand(
        Map<String, Object?>.from(raw),
        transcript.state,
      );
      // Canonical command roundtrip rejects ignored/forged checkpoint, state,
      // clock or source fields as well as unsupported command extensions.
      if (canonicalJson(encodeGameCommand(command)) != canonicalJson(raw))
        throw const FormatException('command_fields');
      final applied = transcript.execute(command);
      if (!applied.isApplied || transcript.state.runtime.endlessIssue != null)
        throw const FormatException('rejected_command');
      if (EndlessStatistics(transcript.state).physicalShipped > goal)
        throw const FormatException('goal_limit');
    }
    if (!transcript.state.runtime.ended ||
        EndlessStatistics(transcript.state).physicalShipped != goal ||
        watch.elapsedMilliseconds > milliseconds)
      throw const FormatException('incomplete_run');
    final result = EndlessPlayerResult.fromJournal(transcript, 'server', score);
    return ReplayOutcome(
      result.score,
      {for (final e in result.metrics.entries) e.key.name: e.value},
      contentChecksum(gameStateFingerprint(transcript.state)),
      commands.length,
    );
  }
}

final class ReplayOutcome {
  const ReplayOutcome(
    this.score,
    this.metrics,
    this.finalDigest,
    this.commandCount,
  );
  final int score, commandCount;
  final Map<String, int> metrics;
  final String finalDigest;
  Map<String, Object?> toJson() => {
    'verified': true,
    'policy': RankedPolicy.id,
    'score': score,
    'metrics': metrics,
    'finalDigest': finalDigest,
    'commands': commandCount,
  };
}
