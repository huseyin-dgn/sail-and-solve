import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

AchievementDefinition definition(
  String id,
  PlayerMetric metric, {
  List<String> dependencies = const [],
  bool hidden = false,
  AchievementScope scope = AchievementScope.cumulative,
}) => AchievementDefinition(
  id: id,
  version: 1,
  titleKey: 'title.$id',
  descriptionKey: 'description.$id',
  category: AchievementCategory.cargo,
  metric: metric,
  target: 2,
  dependencies: dependencies,
  hidden: hidden,
  scope: scope,
);
void main() {
  test(
    'cumulative, single result, dependency, hidden and once-only unlocks',
    () {
      final catalog = AchievementCatalog([
        definition('a', PlayerMetric.ships),
        definition(
          'b',
          PlayerMetric.waves,
          dependencies: ['a'],
          hidden: true,
          scope: AchievementScope.singleResult,
        ),
      ]);
      var p = catalog.evaluate(
        previous: {},
        cumulative: {PlayerMetric.ships: 1},
        result: {PlayerMetric.waves: 1},
        sequence: 1,
      );
      expect(
        AchievementView(
          catalog.definitions.last,
          p['b']!,
          claimable: false,
          claimed: false,
        ).titleKey,
        isNull,
      );
      p = catalog.evaluate(
        previous: p,
        cumulative: {PlayerMetric.ships: 2},
        result: {PlayerMetric.waves: 1},
        sequence: 2,
      );
      expect(p['a']!.unlocked, isTrue);
      expect(p['b']!.unlocked, isFalse);
      p = catalog.evaluate(
        previous: p,
        cumulative: {PlayerMetric.ships: 3},
        result: {PlayerMetric.waves: 2},
        sequence: 3,
      );
      expect(p['a']!.unlockedAt, 2);
      expect(p['b']!.unlockedAt, 3);
    },
  );
  test('missing and circular dependencies reject', () {
    expect(
      () => AchievementCatalog([
        definition('a', PlayerMetric.ships, dependencies: ['a']),
      ]),
      throwsArgumentError,
    );
    expect(
      () => AchievementCatalog([
        definition('a', PlayerMetric.ships, dependencies: ['b']),
        definition('b', PlayerMetric.ships, dependencies: ['a']),
      ]),
      throwsArgumentError,
    );
    expect(
      () => AchievementCatalog([
        definition('a', PlayerMetric.ships, dependencies: ['missing']),
      ]),
      throwsArgumentError,
    );
  });
  test('five mechanic metrics are independent and require committed result counters', () {
    final mechanics = [
      PlayerMetric.future,
      PlayerMetric.consequence,
      PlayerMetric.linked,
      PlayerMetric.balance,
      PlayerMetric.transformation,
    ];
    final c = AchievementCatalog([
      for (final m in mechanics) definition(m.name, m),
    ]);
    final p = c.evaluate(
      previous: {},
      cumulative: {for (final m in mechanics) m: 2},
      result: {},
      sequence: 1,
    );
    expect(p.values.every((a) => a.unlocked), isTrue);
  });
}
