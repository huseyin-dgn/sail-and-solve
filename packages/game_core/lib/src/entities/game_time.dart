/// Explicit level policy; no clock or wall time is read by Game Core.
enum GameAnimationTime { count, exclude }

enum GameBackgroundTime { pause }

enum GameDeadlineRule { inclusiveCommands }

enum GameExpiryRule { freezePendingAndLose }

enum GameTimeRewind { preserveElapsed }

final class GameTimePolicy {
  GameTimePolicy({
    required this.limitMilliseconds,
    required this.animationTime,
    required this.backgroundTime,
    required this.deadlineRule,
    required this.expiryRule,
    required this.rewind,
  }) {
    if (limitMilliseconds != null && limitMilliseconds! <= 0)
      throw ArgumentError('Invalid time limit');
  }
  final int? limitMilliseconds;
  final GameAnimationTime animationTime;
  final GameBackgroundTime backgroundTime;
  final GameDeadlineRule deadlineRule;
  final GameExpiryRule expiryRule;
  final GameTimeRewind rewind;
}

abstract interface class GameClock {
  int get milliseconds;
}
