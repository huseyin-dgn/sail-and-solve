/// Deliberately below JavaScript's exact integer limit. Reject before addition
/// or multiplication, including on the native VM where larger integers exist.
const progressionMaximum = 1000000000000;

int progressionNumber(Object? value, [int maximum = progressionMaximum]) {
  if (value is! int || value < 0 || value > maximum) {
    throw ArgumentError('Invalid progression number');
  }
  return value;
}

int progressionAdd(int a, int b, [int maximum = progressionMaximum]) {
  progressionNumber(a, maximum);
  progressionNumber(b, maximum);
  if (a > maximum - b) throw StateError('Progression number limit');
  return a + b;
}

int progressionMultiply(int a, int b) {
  progressionNumber(a);
  progressionNumber(b);
  if (b != 0 && a > progressionMaximum ~/ b) {
    throw StateError('Progression number limit');
  }
  return a * b;
}

String progressionId(Object? value) {
  if (value is! String || value.isEmpty || value.length > 512) {
    throw ArgumentError('Invalid progression identity');
  }
  return value;
}

final class XpCurve {
  XpCurve({
    required this.id,
    required this.version,
    required Iterable<int> thresholds,
    this.capAtMaximum = false,
  }) : thresholds = List.unmodifiable(thresholds) {
    progressionId(id);
    progressionNumber(version);
    if (version == 0 ||
        this.thresholds.isEmpty ||
        this.thresholds.length > 4096 ||
        this.thresholds.first != 0)
      throw ArgumentError('Invalid XP curve');
    for (var i = 0; i < this.thresholds.length; i++) {
      progressionNumber(this.thresholds[i]);
      if (i > 0 && this.thresholds[i] <= this.thresholds[i - 1]) {
        throw ArgumentError('XP thresholds must strictly increase');
      }
    }
  }
  factory XpCurve.increasing({
    required String id,
    required int version,
    required int firstStep,
    required int growth,
    required int levels,
    bool capAtMaximum = false,
  }) {
    progressionNumber(firstStep);
    progressionNumber(growth);
    if (levels < 1 || levels > 4096 || firstStep == 0)
      throw ArgumentError('Curve size');
    final values = <int>[0];
    for (var i = 1; i < levels; i++) {
      values.add(
        progressionAdd(
          values.last,
          progressionAdd(firstStep, progressionMultiply(growth, i - 1)),
        ),
      );
    }
    return XpCurve(
      id: id,
      version: version,
      thresholds: values,
      capAtMaximum: capAtMaximum,
    );
  }
  final String id;
  final int version;
  final List<int> thresholds;
  final bool capAtMaximum;
  XpView view(int total) {
    progressionNumber(total);
    var lo = 0, hi = thresholds.length;
    while (lo + 1 < hi) {
      final mid = (lo + hi) ~/ 2;
      if (thresholds[mid] <= total) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return XpView(
      total,
      lo + 1,
      thresholds[lo],
      lo + 1 < thresholds.length ? thresholds[lo + 1] : null,
    );
  }

  XpAward award({
    required String transactionId,
    required String profileId,
    required String source,
    required int previous,
    required int amount,
  }) {
    progressionId(transactionId);
    progressionId(profileId);
    progressionId(source);
    progressionNumber(previous);
    progressionNumber(amount);
    final room = thresholds.last > previous ? thresholds.last - previous : 0;
    final effective = capAtMaximum && amount > room ? room : amount;
    final next = progressionAdd(previous, effective);
    return XpAward(
      transactionId,
      profileId,
      source,
      id,
      version,
      view(previous),
      view(next),
    );
  }
}

final class XpView {
  const XpView(this.total, this.level, this.start, this.nextThreshold);
  final int total, level, start;
  final int? nextThreshold;
  int get remaining => nextThreshold == null ? 0 : nextThreshold! - total;
  double get fraction =>
      nextThreshold == null ? 1 : (total - start) / (nextThreshold! - start);
  bool get atMaximum => nextThreshold == null;
}

final class XpAward {
  const XpAward(
    this.transactionId,
    this.profileId,
    this.source,
    this.policyId,
    this.policyVersion,
    this.before,
    this.after,
  );
  final String transactionId, profileId, source, policyId;
  final int policyVersion;
  final XpView before, after;
  int get amount => after.total - before.total;
  List<int> get reachedLevels => List.generate(
    after.level - before.level,
    (i) => before.level + i + 1,
    growable: false,
  );
}
