import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  final curve = XpCurve(id: 'fixture', version: 1, thresholds: [0, 10, 30, 60]);
  test('initial level, exact threshold, multiple levels and maximum', () {
    expect(curve.view(0).level, 1);
    expect(curve.view(10).level, 2);
    final a = curve.award(
      transactionId: 't',
      profileId: 'p',
      source: 'result',
      previous: 0,
      amount: 40,
    );
    expect(a.reachedLevels, [2, 3]);
    expect(a.after.start, 30);
    expect(a.after.remaining, 20);
    expect(a.after.fraction, closeTo(1 / 3, .0001));
    expect(curve.view(100).level, 4);
    expect(curve.view(100).atMaximum, isTrue);
    final capped = XpCurve(
      id: 'cap',
      version: 1,
      thresholds: [0, 10],
      capAtMaximum: true,
    );
    expect(
      capped
          .award(
            transactionId: 'a',
            profileId: 'p',
            source: 's',
            previous: 0,
            amount: 30,
          )
          .after
          .total,
      10,
    );
  });
  test('increasing curves and invalid thresholds/numbers reject safely', () {
    expect(
      XpCurve.increasing(
        id: 'i',
        version: 1,
        firstStep: 10,
        growth: 5,
        levels: 4,
      ).thresholds,
      [0, 10, 25, 45],
    );
    for (final bad in [
      [1, 2],
      [0, 2, 2],
      [0, 3, 2],
      [0, -1],
    ]) {
      expect(
        () => XpCurve(id: 'x', version: 1, thresholds: bad),
        throwsArgumentError,
      );
    }
    for (final bad in [
      -1,
      double.nan,
      double.infinity,
      progressionMaximum + 1,
    ]) {
      expect(() => progressionNumber(bad), throwsArgumentError);
    }
    expect(() => progressionAdd(progressionMaximum, 1), throwsStateError);
    expect(() => progressionMultiply(progressionMaximum, 2), throwsStateError);
    expect(progressionMultiply(progressionMaximum, 0), 0);
  });
}
