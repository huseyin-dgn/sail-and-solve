import 'package:game_core/game_core.dart';

/// Explicit registration, independent of the existing mobile development map.
/// A content version must never overwrite a different existing level silently.
final class VerifiedContentRegistry {
  final Map<EntityId, GeneratedLevel> _levels = {};
  List<GeneratedLevel> get levels => List.unmodifiable(_levels.values);
  void register(GeneratedLevel level) {
    final initial = GameState.initial(
      sessionId: EntityId('generated-${level.seed}'),
      configuration: level.configuration,
    );
    final state = const GameEngine()
        .execute(initial, StartGame(sessionId: initial.sessionId))
        .state;
    if (!level.certificate.verify(state))
      throw ArgumentError('Unverified content');
    final old = _levels[level.configuration.id];
    if (old != null &&
        old.certificate.initialFingerprint !=
            level.certificate.initialFingerprint) {
      throw StateError('Level version collision');
    }
    _levels[level.configuration.id] = level;
  }
}
