part of 'player_progression.dart';

/// Durable counters, independent of bounded result history. Legacy saves have
/// unknown earlier mode totals; never reinterpret their mixed counters.
final class ModeStatistics {
  const ModeStatistics({this.completeHistory = true})
    : runs = 0,
      wins = 0,
      losses = 0,
      metrics = const {};
  ModeStatistics._({
    required this.runs,
    required this.wins,
    required this.losses,
    required this.completeHistory,
    required Map<PlayerMetric, int> metrics,
  }) : metrics = Map.unmodifiable(metrics);
  final int runs, wins, losses;
  final bool completeHistory;
  final Map<PlayerMetric, int> metrics;
  int value(PlayerMetric metric) => metrics[metric] ?? 0;
  ModeStatistics record(
    Map<PlayerMetric, int> facts, {
    bool won = false,
    bool lost = false,
  }) {
    if (won && lost) throw ArgumentError('Conflicting outcome');
    final next = {...metrics};
    for (final e in facts.entries) {
      progressionNumber(e.value);
      next[e.key] = e.key == PlayerMetric.stage
          ? (value(e.key) > e.value ? value(e.key) : e.value)
          : progressionAdd(value(e.key), e.value);
    }
    return ModeStatistics._(
      runs: progressionAdd(runs, 1),
      wins: progressionAdd(wins, won ? 1 : 0),
      losses: progressionAdd(losses, lost ? 1 : 0),
      completeHistory: completeHistory,
      metrics: Map.unmodifiable(next),
    );
  }

  Map<String, Object?> toJson() => {
    'schema': 1,
    'runs': runs,
    'wins': wins,
    'losses': losses,
    'complete': completeHistory,
    'metrics': {for (final e in metrics.entries) e.key.name: e.value},
  };
  factory ModeStatistics.fromJson(Object? raw) {
    if (raw == null) return const ModeStatistics(completeHistory: false);
    if (raw is! Map ||
        raw['schema'] != 1 ||
        raw['complete'] is! bool ||
        raw['metrics'] is! Map) {
      throw ArgumentError('Invalid mode statistics');
    }
    final runs = progressionNumber(raw['runs']),
        wins = progressionNumber(raw['wins']),
        losses = progressionNumber(raw['losses']);
    if (wins + losses > runs) throw ArgumentError('Invalid mode outcomes');
    return ModeStatistics._(
      runs: runs,
      wins: wins,
      losses: losses,
      completeHistory: raw['complete'] as bool,
      metrics: Map.unmodifiable({
        for (final e in (raw['metrics'] as Map).entries)
          PlayerMetric.values.byName(e.key as String): progressionNumber(
            e.value,
          ),
      }),
    );
  }
}
