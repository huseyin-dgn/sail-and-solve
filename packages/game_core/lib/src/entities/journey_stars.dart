import '../modes/game_mode.dart';
import '../rules/game_engine.dart';
import '../rules/game_outcome.dart';

final class JourneyStarRequirement {
  JourneyStarRequirement({
    this.maxMoves,
    this.maxMilliseconds,
    this.maxUndo,
    this.maxAssistance,
    this.maxCheckpoints,
    Iterable<String> facts = const [],
  }) : facts = Set.unmodifiable(facts) {
    if ([
          maxMoves,
          maxMilliseconds,
          maxUndo,
          maxAssistance,
          maxCheckpoints,
        ].whereType<int>().any((n) => n < 0) ||
        this.facts.any((s) => s.isEmpty)) {
      throw ArgumentError('Invalid star requirement');
    }
  }
  final int? maxMoves, maxMilliseconds, maxUndo, maxAssistance, maxCheckpoints;
  final Set<String> facts;
  Map<String, bool> checks(
    GameState s,
    Map<String, bool Function(GameState)> definitions,
  ) => Map.unmodifiable({
    if (maxMoves != null) 'moves': s.movesUsed <= maxMoves!,
    if (maxMilliseconds != null)
      'time':
          s.configuration.timePolicy != null &&
          s.activeElapsedMilliseconds <= maxMilliseconds!,
    if (maxUndo != null) 'undo': s.runtime.undoUsed <= maxUndo!,
    if (maxAssistance != null)
      'assistance': s.runtime.helperUses <= maxAssistance!,
    if (maxCheckpoints != null)
      'checkpoint': s.runtime.checkpointsUsed <= maxCheckpoints!,
    for (final fact in facts) fact: definitions[fact]!(s),
  });
  bool implies(JourneyStarRequirement easier) {
    bool limit(int? hard, int? easy) =>
        easy == null || hard != null && hard <= easy;
    return limit(maxMoves, easier.maxMoves) &&
        limit(maxMilliseconds, easier.maxMilliseconds) &&
        limit(maxUndo, easier.maxUndo) &&
        limit(maxAssistance, easier.maxAssistance) &&
        limit(maxCheckpoints, easier.maxCheckpoints) &&
        facts.containsAll(easier.facts);
  }
}

final class JourneyStarPolicy {
  JourneyStarPolicy({
    required this.version,
    required this.two,
    required this.three,
    Map<String, bool Function(GameState)> facts = const {},
  }) : facts = Map.unmodifiable(facts) {
    if (version <= 0 ||
        !three.implies(two) ||
        {...two.facts, ...three.facts}.any((id) => !facts.containsKey(id))) {
      throw ArgumentError('Three stars must imply every two-star requirement');
    }
  }
  final int version;
  final JourneyStarRequirement two, three;
  final Map<String, bool Function(GameState)> facts;
  JourneyStarAward evaluate(GameState s) {
    if (s.mode != GameMode.journey || !s.isTerminal || s.outcome == null) {
      throw StateError('A genuine terminal Journey state is required');
    }
    if (s.status != GameSessionStatus.won ||
        s.outcome!.kind != GameOutcomeKind.won) {
      return JourneyStarAward._(0, version, const {});
    }
    final second = two.checks(s, facts), third = three.checks(s, facts);
    final twoMet = second.values.every((v) => v),
        threeMet = third.values.every((v) => v);
    return JourneyStarAward._(
      threeMet
          ? 3
          : twoMet
          ? 2
          : 1,
      version,
      Map.unmodifiable({
        for (final e in second.entries) 'two/${e.key}': e.value,
        for (final e in third.entries) 'three/${e.key}': e.value,
      }),
    );
  }
}

final class JourneyStarAward {
  const JourneyStarAward._(this.count, this.policyVersion, this.conditions);
  final int count, policyVersion;
  final Map<String, bool> conditions;
  static const maximum = 3;
  Map<String, Object?> toJson() => {
    'count': count,
    'policy': policyVersion,
    'conditions': conditions,
  };
  static JourneyStarAward decode(Map value, {required bool won}) {
    final count = value['count'],
        version = value['policy'],
        checks = value['conditions'];
    if (count is! int ||
        version is! int ||
        version <= 0 ||
        checks is! Map ||
        (won ? count < 1 || count > maximum : count != 0) ||
        checks.entries.any((e) => e.key is! String || e.value is! bool)) {
      throw const FormatException('Invalid star result');
    }
    return JourneyStarAward._(
      count,
      version,
      Map.unmodifiable(Map<String, bool>.from(checks)),
    );
  }
}
