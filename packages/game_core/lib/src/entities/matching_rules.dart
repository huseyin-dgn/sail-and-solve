import 'entity_id.dart';
import 'model_validation.dart';

enum MatchCombination { all, any }

enum MatchVisibility { visible, hinted, hidden }

enum MatchingDataIssue {
  duplicateId,
  unknownReference,
  invalidRange,
  emptyExpression,
  missingHint,
  duplicateRelation,
}

final class MatchingDataException extends ArgumentError {
  MatchingDataException(this.issue) : super(issue.name);
  final MatchingDataIssue issue;
}

/// Closed, typed rule data; no scripts, coercion or runtime property names.
sealed class MatchExpression {
  const MatchExpression();
}

final class ColorMatch extends MatchExpression {
  const ColorMatch(this.colorId);
  final EntityId colorId;
}

final class CategoryMatch extends MatchExpression {
  const CategoryMatch(this.categoryId);
  final EntityId categoryId;
}

final class ConceptMatch extends MatchExpression {
  const ConceptMatch(this.conceptId);
  final EntityId conceptId;
}

final class FeatureMatch extends MatchExpression {
  const FeatureMatch(this.featureId);
  final EntityId featureId;
}

final class SizeMatch extends MatchExpression {
  const SizeMatch(this.sizeId);
  final EntityId sizeId;
}

void _range(num? minimum, num? maximum) {
  if ((minimum == null && maximum == null) ||
      (minimum != null && (!minimum.isFinite || minimum < 0)) ||
      (maximum != null && (!maximum.isFinite || maximum < 0)) ||
      (minimum != null && maximum != null && minimum > maximum)) {
    throw MatchingDataException(MatchingDataIssue.invalidRange);
  }
}

/// Inclusive bounds. Equal endpoints express equality; null is unbounded.
final class WeightMatch extends MatchExpression {
  WeightMatch({this.minimum, this.maximum}) {
    _range(minimum, maximum);
  }
  final num? minimum;
  final num? maximum;
}

/// Integer capacity consumption from CargoSize, not container count or geometry.
/// Both endpoints are inclusive; at least one must be supplied.
final class CapacityUnitsMatch extends MatchExpression {
  CapacityUnitsMatch({this.minimum, this.maximum}) {
    _range(minimum, maximum);
  }
  final int? minimum;
  final int? maximum;
}

final class CombinedMatch extends MatchExpression {
  CombinedMatch({
    required this.combination,
    required Iterable<MatchExpression> children,
  }) : children = List.unmodifiable(children) {
    if (this.children.isEmpty)
      throw MatchingDataException(MatchingDataIssue.emptyExpression);
  }
  final MatchCombination combination;
  final List<MatchExpression> children;
}

final class MatchCondition {
  MatchCondition({
    required this.id,
    required this.expression,
    this.visibility = MatchVisibility.visible,
    this.hintId,
  }) {
    if (visibility == MatchVisibility.hinted && hintId == null)
      throw MatchingDataException(MatchingDataIssue.missingHint);
  }
  final EntityId id;
  final MatchExpression expression;
  final MatchVisibility visibility;
  final EntityId? hintId;
}

/// Explicit directed membership: cargo concept -> accepted target concept.
/// No reflexive, symmetric or transitive edges are inferred.
final class SemanticRelation {
  const SemanticRelation({
    required this.cargoConceptId,
    required this.targetConceptId,
  });
  final EntityId cargoConceptId;
  final EntityId targetConceptId;
  @override
  bool operator ==(Object other) =>
      other is SemanticRelation &&
      cargoConceptId == other.cargoConceptId &&
      targetConceptId == other.targetConceptId;
  @override
  int get hashCode => Object.hash(cargoConceptId, targetConceptId);
}

Set<EntityId> _ids(Iterable<EntityId> values) {
  try {
    return Set.unmodifiable(
      immutableUniqueById(values, (id) => id, 'matchingIds'),
    );
  } on ArgumentError {
    throw MatchingDataException(MatchingDataIssue.duplicateId);
  }
}

/// Level-authored identities and direct semantic edges, never a production lexicon.
final class MatchingCatalog {
  MatchingCatalog({
    Iterable<EntityId> colorIds = const [],
    Iterable<EntityId> categoryIds = const [],
    Iterable<EntityId> featureIds = const [],
    Iterable<EntityId> sizeIds = const [],
    Iterable<EntityId> conceptIds = const [],
    Iterable<SemanticRelation> relations = const [],
    Iterable<MatchCondition> conditions = const [],
  }) : colorIds = _ids(colorIds),
       categoryIds = _ids(categoryIds),
       featureIds = _ids(featureIds),
       sizeIds = _ids(sizeIds),
       conceptIds = _ids(conceptIds),
       relations = Set.unmodifiable(relations),
       conditions = _conditions(conditions) {
    if (this.relations.length != relations.length)
      throw MatchingDataException(MatchingDataIssue.duplicateRelation);
    final edges = <EntityId, Set<EntityId>>{};
    for (final relation in this.relations) {
      if (!this.conceptIds.contains(relation.cargoConceptId) ||
          !this.conceptIds.contains(relation.targetConceptId))
        throw MatchingDataException(MatchingDataIssue.unknownReference);
      edges
          .putIfAbsent(relation.targetConceptId, () => {})
          .add(relation.cargoConceptId);
    }
    _semanticMembers = Map.unmodifiable(
      edges.map(
        (key, value) => MapEntry(key, Set<EntityId>.unmodifiable(value)),
      ),
    );
    final pending = this.conditions.values.map((c) => c.expression).toList();
    final checked = <MatchExpression>{};
    while (pending.isNotEmpty) {
      final expression = pending.removeLast();
      if (!checked.add(expression)) continue;
      final valid = switch (expression) {
        ColorMatch() => this.colorIds.contains(expression.colorId),
        CategoryMatch() => this.categoryIds.contains(expression.categoryId),
        ConceptMatch() => this.conceptIds.contains(expression.conceptId),
        FeatureMatch() => this.featureIds.contains(expression.featureId),
        SizeMatch() => this.sizeIds.contains(expression.sizeId),
        WeightMatch() || CapacityUnitsMatch() => true,
        CombinedMatch() => true,
      };
      if (!valid)
        throw MatchingDataException(MatchingDataIssue.unknownReference);
      if (expression is CombinedMatch) pending.addAll(expression.children);
    }
  }
  final Set<EntityId> colorIds;
  final Set<EntityId> categoryIds;
  final Set<EntityId> featureIds;
  final Set<EntityId> sizeIds;
  final Set<EntityId> conceptIds;
  final Set<SemanticRelation> relations;
  final Map<EntityId, MatchCondition> conditions;
  late final Map<EntityId, Set<EntityId>> _semanticMembers;
  bool relates(EntityId cargoConcept, EntityId targetConcept) =>
      _semanticMembers[targetConcept]?.contains(cargoConcept) ?? false;
  static Map<EntityId, MatchCondition> _conditions(
    Iterable<MatchCondition> values,
  ) {
    final result = <EntityId, MatchCondition>{};
    for (final condition in values) {
      if (result.containsKey(condition.id))
        throw MatchingDataException(MatchingDataIssue.duplicateId);
      result[condition.id] = condition;
    }
    return Map.unmodifiable(result);
  }
}
