import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;
import 'transformation_test.dart' as t;

void main() {
  for (final kind in TransformationKind.values) {
    test('Rejects invalid $kind arity', () {
      for (final counts in [(0, 1), (1, 0), (2, 2)]) {
        expect(
          () => t.recipe(
            'bad',
            kind,
            List.filled(counts.$1, 'small-rule'),
            List.generate(counts.$2, (_) => t.output()),
          ),
          throwsArgumentError,
        );
      }
    });
  }
  test('Costs and capacities are positive explicit policies', () {
    for (final cost in [0, -1]) {
      expect(
        () => t.recipe(
          'bad',
          TransformationKind.convert,
          ['small-rule'],
          [t.output()],
          cost: cost,
        ),
        throwsArgumentError,
      );
    }
    for (final capacity in [0, -1]) {
      expect(() => t.config(capacity: capacity), throwsArgumentError);
      expect(() => t.config(bay: capacity), throwsArgumentError);
      expect(
        () => t.recipe(
          'bad',
          TransformationKind.convert,
          ['small-rule'],
          [t.output()],
          capacity: capacity,
        ),
        throwsArgumentError,
      );
    }
    expect(() => t.config(rights: -1), throwsArgumentError);
  });
  test(
    'Duplicate recipe/station identity and dangling references are rejected',
    () {
      final definitions = t.recipes();
      expect(
        () => t.config(definitions: [definitions.first, definitions.first]),
        throwsArgumentError,
      );
      final station = TransformationStation(
        id: t.id('station'),
        enabled: true,
        capacityUnits: 6,
        outputCapacityUnits: 12,
        rights: 1,
        recipeIds: [t.id('missing')],
        areaIds: [],
      );
      expect(
        () => TransformationConfiguration(
          enabled: true,
          recipes: definitions,
          stations: [station],
          candidateBudget: 20,
          undoPolicy: null,
        ),
        throwsArgumentError,
      );
      expect(
        () => TransformationConfiguration(
          enabled: true,
          recipes: definitions,
          stations: [station, station],
          candidateBudget: 20,
          undoPolicy: null,
        ),
        throwsArgumentError,
      );
    },
  );
  test('Missing output properties and unsupported group contract reject at authoring', () {
    expect(
      () => t.recipe(
        'bad',
        TransformationKind.convert,
        ['small-rule'],
        [
          TransformationOutputSpec(
            size: t.small,
            properties: CargoProperties(),
          ),
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => t.recipe(
        'bad',
        TransformationKind.convert,
        ['small-rule'],
        [t.output()],
        groups: TransformationGroupPolicy.completeGroupsToIndependent,
      ),
      throwsArgumentError,
    );
    expect(
      () => t.recipe(
        'bad',
        TransformationKind.merge,
        ['small-rule', 'small-rule'],
        [t.output()],
        groups: TransformationGroupPolicy.completeGroupsToIndependent,
      ),
      throwsArgumentError,
    );
  });
  for (final field in ['color', 'category', 'size', 'feature', 'concept']) {
    test('Unknown output $field identity cannot enter inventory', () {
      final properties = CargoProperties(
        colorId: t.id(field == 'color' ? 'unknown' : 'red'),
        categoryId: t.id(field == 'category' ? 'unknown' : 'tools'),
        wordId: field == 'concept' ? t.id('unknown') : null,
        featureIds: field == 'feature' ? [t.id('unknown')] : [],
      );
      final size = field == 'size'
          ? CargoSize(id: t.id('unknown'), capacityUnits: 1, weight: 1)
          : t.small;
      final r = t.recipe(
        'bad',
        TransformationKind.convert,
        ['small-rule'],
        [TransformationOutputSpec(size: size, properties: properties)],
      );
      expect(
        () => t.setup(transformation: t.config(definitions: [r])),
        throwsArgumentError,
      );
    });
  }
  test(
    'Missing recipe condition and conflicting size definition are rejected',
    () {
      expect(
        () => t.setup(
          transformation: t.config(
            definitions: [
              t.recipe(
                'bad',
                TransformationKind.convert,
                ['missing'],
                [t.output()],
              ),
            ],
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => t.setup(
          transformation: t.config(
            definitions: [
              t.recipe(
                'bad',
                TransformationKind.convert,
                ['small-rule'],
                [
                  t.output(
                    size: CargoSize(
                      id: t.small.id,
                      capacityUnits: 1,
                      weight: 9,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        throwsArgumentError,
      );
    },
  );
  test('Contradictory matching conjunctions reject without a second matching engine', () {
    for (final expression in [
      CombinedMatch(
        combination: MatchCombination.all,
        children: [ColorMatch(t.id('red')), ColorMatch(t.id('blue'))],
      ),
      CombinedMatch(
        combination: MatchCombination.all,
        children: [WeightMatch(minimum: 5), WeightMatch(maximum: 2)],
      ),
    ]) {
      final catalog = t.catalog(
        extra: [
          MatchCondition(id: t.id('contradiction'), expression: expression),
        ],
      );
      final r = t.recipe(
        'bad',
        TransformationKind.convert,
        ['contradiction'],
        [t.output()],
      );
      expect(
        () => t.setup(
          matching: catalog,
          transformation: t.config(definitions: [r]),
        ),
        throwsArgumentError,
      );
    }
  });
  test('Contradiction through nested alternatives is rejected using central matcher', () {
    final condition = MatchCondition(
      id: t.id('impossible'),
      expression: CombinedMatch(
        combination: MatchCombination.all,
        children: [
          ColorMatch(t.id('red')),
          CombinedMatch(
            combination: MatchCombination.any,
            children: [ColorMatch(t.id('blue')), WeightMatch(minimum: 9)],
          ),
        ],
      ),
    );
    final r = t.recipe(
      'bad',
      TransformationKind.convert,
      ['impossible'],
      [t.output()],
    );
    expect(
      () => t.setup(
        matching: t.catalog(extra: [condition]),
        transformation: t.config(definitions: [r]),
      ),
      throwsArgumentError,
    );
  });
  test('Required capacity below actual inputs rejects atomically', () {
    final r = t.recipe(
      'merge',
      TransformationKind.merge,
      ['small-rule', 'small-rule', 'small-rule'],
      [t.output()],
      capacity: 1,
    );
    final s = t.setup(transformation: t.config(definitions: [r]));
    final rejected = t.transform(
      s,
      'merge',
      ['a', 'b', 'c'].map(t.id).toList(),
    );
    f.unchanged(s, rejected);
    expect(rejected.transformationIssue, TransformationIssue.capacity);
  });
  test(
    'Disabled transformation retains the original fixed inventory behavior',
    () {
      final configuration = TransformationConfiguration(
        enabled: false,
        recipes: [],
        stations: [],
        candidateBudget: 1,
        undoPolicy: null,
      );
      final s = t.setup(transformation: configuration);
      expect(s.transfer.transformation, isNull);
      expect(f.queries.legalMoves(s).transformations, 0);
      final r = t.transform(s, 'convert', [t.id('a')]);
      f.unchanged(s, r);
      expect(r.transformationIssue, TransformationIssue.disabled);
    },
  );
  test('Startup refuses injected lineage and reserved output namespace', () {
    final s = t.setup();
    expect(() => t.setup(transfer: s.transfer), throwsArgumentError);
    expect(() => t.setup(items: [t.cargo('ct/forged')]), throwsArgumentError);
  });
  test('Hidden recipe expressions and previews never reach player views', () {
    final r = t.recipe(
      'hidden',
      TransformationKind.convert,
      ['small-rule'],
      [t.output()],
      visibility: MatchVisibility.hidden,
    );
    final s = t.setup(transformation: t.config(definitions: [r]));
    expect(f.queries.snapshot(s).stations.single.recipes, isEmpty);
    expect(f.queries.transformations(s).choices, isEmpty);
    expect(s.transfer.transformation!.lineage.records, isEmpty);
  });
  CargoTransformationRecord record({
    List<EntityId>? inputs,
    List<CargoContainer>? outputs,
    int sequence = 0,
    int version = 1,
  }) => CargoTransformationRecord(
    id: t.id('op-$version'),
    recipeId: t.id('merge'),
    recipeVersion: 1,
    sequence: sequence,
    stateVersion: version,
    stationId: t.id('station'),
    areaId: null,
    rightCost: 1,
    inputIds: inputs ?? [t.id('a')],
    outputs: outputs ?? [t.cargo('out')],
    sourceAddresses: (inputs ?? [t.id('a')]).map(
      (_) => CargoAddress(CargoLocationKind.activeWagon, t.id('wagon')),
    ),
    retiredGroupIds: [],
  );
  for (final fault in [
    'orphan',
    'cycle',
    'duplicate',
    'consumed',
    'sequence',
  ]) {
    test('Lineage rejects $fault and preserves immutable prefix', () {
      var lineage = CargoLineage.initial([t.cargo('a')]);
      CargoTransformationRecord bad;
      switch (fault) {
        case 'orphan':
          bad = record(inputs: [t.id('missing')]);
        case 'cycle':
          bad = record(outputs: [t.cargo('a')]);
        case 'duplicate':
          bad = record(outputs: [t.cargo('out'), t.cargo('out')]);
        case 'consumed':
          lineage = lineage.append(record());
          bad = record(sequence: 1, version: 2);
        default:
          bad = record(sequence: 4);
      }
      expect(() => lineage.append(bad), throwsArgumentError);
      expect(lineage.initialIds, {t.id('a')});
    });
  }
  test(
    'Lineage maps records roots outputs and rights are immutable snapshots',
    () {
      final s = t
          .transform(t.setup(), 'merge', ['a', 'b', 'c'].map(t.id).toList())
          .state;
      final trans = s.transfer.transformation!;
      expect(() => trans.lineage.liveIds.clear(), throwsUnsupportedError);
      expect(() => trans.lineage.rootsById.clear(), throwsUnsupportedError);
      expect(() => trans.lineage.records.clear(), throwsUnsupportedError);
      expect(() => trans.remainingRights.clear(), throwsUnsupportedError);
      expect(() => trans.outputs.clear(), throwsUnsupportedError);
    },
  );
  test(
    'Finite merge split cycles cannot mint rights or reuse consumed identities',
    () {
      final defs = [
        t.recipe(
          'split',
          TransformationKind.split,
          ['large-rule'],
          [t.output(), t.output()],
        ),
        t.recipe(
          'merge',
          TransformationKind.merge,
          ['small-rule', 'small-rule'],
          [t.output(size: t.large)],
        ),
      ];
      var s = t.setup(
        items: [t.cargo('a', size: t.large)],
        transformation: t.config(definitions: defs, rights: 3),
      );
      for (final name in ['split', 'merge', 'split']) {
        final inputs = t.outputs(s).isEmpty ? [t.id('a')] : t.outputs(s);
        final r = t.transform(s, name, inputs);
        t.applied(r);
        s = r.state;
        t.integrity(s);
      }
      final before = s;
      final r = t.transform(s, 'merge', t.outputs(s));
      f.unchanged(before, r);
      expect(r.transformationIssue, TransformationIssue.insufficientRights);
      expect(s.transfer.transformation!.lineage.cargoById, hasLength(6));
    },
  );
}
