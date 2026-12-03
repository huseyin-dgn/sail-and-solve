import '../entities/cargo_container.dart';
import '../entities/entity_id.dart';
import '../entities/matching_rules.dart';
import '../entities/ship.dart';
import 'cargo_acceptance.dart';

enum CargoMatchStatus { matched, notMatched, incomplete, invalid }

enum CargoMatchIssue {
  missingConfiguration,
  missingCombination,
  unknownCondition,
  missingProperty,
  unknownColor,
  unknownCategory,
  unknownFeature,
  unknownSize,
  unknownConcept,
}

/// Safe result projection: no diagnostics, condition identities or expressions.
final class CargoMatchPlayerResult {
  CargoMatchPlayerResult._(this.status, Iterable<EntityId> hints)
    : hintIds = List.unmodifiable(hints);
  final CargoMatchStatus status;
  final List<EntityId> hintIds;
}

final class CargoMatchResult {
  CargoMatchResult._(
    this.status, {
    Iterable<CargoMatchIssue> issues = const [],
    Iterable<EntityId> hints = const [],
  }) : issues = List.unmodifiable(issues.toSet()),
       hintIds = List.unmodifiable(hints.toSet());
  final CargoMatchStatus status;
  final List<CargoMatchIssue> issues;
  final List<EntityId> hintIds;
  CargoMatchPlayerResult get playerResult =>
      CargoMatchPlayerResult._(status, hintIds);
  CargoMatchingDecision get decision => switch (status) {
    CargoMatchStatus.matched => CargoMatchingDecision.accepted,
    CargoMatchStatus.notMatched => CargoMatchingDecision.rejected,
    CargoMatchStatus.incomplete ||
    CargoMatchStatus.invalid => CargoMatchingDecision.deferred,
  };
}

/// Only explicitly visible expressions may be sent to the player. Hinted and
/// hidden rules never appear here; hint IDs have no domain text attached.
final class ShipMatchingView {
  ShipMatchingView._(
    Iterable<MatchExpression> visible,
    Iterable<EntityId> hints,
  ) : visibleConditions = List.unmodifiable(visible),
      hintIds = List.unmodifiable(hints.toSet());
  final List<MatchExpression> visibleConditions;
  final List<EntityId> hintIds;
}

final class CargoMatchingEngine {
  const CargoMatchingEngine(this.catalog);
  final MatchingCatalog catalog;

  /// Bridge directly into existing ShipTargets, ShipFlow and CargoTransfers.
  /// Invalid/incomplete data defers, preserving the no-false-depot guarantee.
  CargoMatchingDecision check(Ship ship, CargoContainer cargo) =>
      evaluate(ship, cargo).decision;

  ShipMatchingView playerView(Ship ship) {
    final conditions = ship.acceptanceConditionIds
        .map((id) => catalog.conditions[id])
        .whereType<MatchCondition>();
    return ShipMatchingView._(
      conditions
          .where((c) => c.visibility == MatchVisibility.visible)
          .map((c) => c.expression),
      conditions.where((c) => c.hintId != null).map((c) => c.hintId!),
    );
  }

  CargoMatchResult evaluateCondition(
    EntityId conditionId,
    CargoContainer cargo,
  ) {
    final condition = catalog.conditions[conditionId];
    final issues = validateCargoIdentities(cargo);
    if (condition == null || issues.isNotEmpty)
      return CargoMatchResult._(
        CargoMatchStatus.invalid,
        issues: condition == null ? [CargoMatchIssue.unknownCondition] : issues,
      );
    return _evaluate(condition.expression, cargo);
  }

  CargoMatchResult evaluate(Ship ship, CargoContainer cargo) {
    final configurationIssue = validateShip(ship);
    if (configurationIssue != null)
      return CargoMatchResult._(
        configurationIssue == CargoMatchIssue.unknownCondition
            ? CargoMatchStatus.invalid
            : CargoMatchStatus.incomplete,
        issues: [configurationIssue],
      );
    final conditions = ship.acceptanceConditionIds
        .map((id) => catalog.conditions[id]!)
        .toList();
    final issues = validateCargoIdentities(cargo);
    if (issues.isNotEmpty)
      return CargoMatchResult._(CargoMatchStatus.invalid, issues: issues);
    final results = [
      for (final condition in conditions)
        _evaluate(condition.expression, cargo),
    ];
    final combined = _combine(
      results,
      ship.acceptanceCombination ?? MatchCombination.all,
    );
    return CargoMatchResult._(
      combined.status,
      issues: combined.issues,
      hints: combined.status == CargoMatchStatus.notMatched
          ? [
              for (var i = 0; i < results.length; i++)
                if (results[i].status == CargoMatchStatus.notMatched &&
                    conditions[i].hintId != null)
                  conditions[i].hintId!,
            ]
          : const [],
    );
  }

  /// Shared startup/runtime validation; this is not cargo acceptance by itself.
  CargoMatchIssue? validateShip(Ship ship) {
    if (ship.acceptanceConditionIds.isEmpty)
      return CargoMatchIssue.missingConfiguration;
    for (final id in ship.acceptanceConditionIds) {
      if (!catalog.conditions.containsKey(id))
        return CargoMatchIssue.unknownCondition;
    }
    if (ship.acceptanceConditionIds.length > 1 &&
        ship.acceptanceCombination == null)
      return CargoMatchIssue.missingCombination;
    return null;
  }

  List<CargoMatchIssue> validateCargoIdentities(CargoContainer cargo) {
    // Validate supplied identity data before boolean evaluation; even a matching
    // OR branch cannot conceal an unknown value or malformed configuration.
    final properties = cargo.properties;
    return List.unmodifiable(<CargoMatchIssue>[
      if (properties.colorId != null &&
          !catalog.colorIds.contains(properties.colorId))
        CargoMatchIssue.unknownColor,
      if (properties.categoryId != null &&
          !catalog.categoryIds.contains(properties.categoryId))
        CargoMatchIssue.unknownCategory,
      if (properties.wordId != null &&
          !catalog.conceptIds.contains(properties.wordId))
        CargoMatchIssue.unknownConcept,
      if (properties.featureIds.any((id) => !catalog.featureIds.contains(id)))
        CargoMatchIssue.unknownFeature,
      if (!catalog.sizeIds.contains(cargo.size.id)) CargoMatchIssue.unknownSize,
    ]);
  }

  CargoMatchResult _combine(
    List<CargoMatchResult> results,
    MatchCombination combination,
  ) {
    // Missing evaluation is never treated as a definitive rejection/acceptance,
    // including false AND unknown and true OR unknown.
    if (results.any((r) => r.status == CargoMatchStatus.incomplete))
      return CargoMatchResult._(
        CargoMatchStatus.incomplete,
        issues: results.expand((r) => r.issues),
      );
    final matched = combination == MatchCombination.all
        ? results.every((r) => r.status == CargoMatchStatus.matched)
        : results.any((r) => r.status == CargoMatchStatus.matched);
    return CargoMatchResult._(
      matched ? CargoMatchStatus.matched : CargoMatchStatus.notMatched,
    );
  }

  CargoMatchResult _evaluate(MatchExpression root, CargoContainer cargo) {
    // Postorder traversal avoids recursion limits and evaluates shared subtrees
    // once per cargo. Expressions are closed immutable trees/DAGs, not references.
    final pending = <(MatchExpression, bool)>[(root, false)];
    final results = <MatchExpression, CargoMatchResult>{};
    while (pending.isNotEmpty) {
      final (expression, visited) = pending.removeLast();
      if (results.containsKey(expression)) continue;
      if (expression is CombinedMatch) {
        if (!visited) {
          pending.add((expression, true));
          pending.addAll(
            expression.children.reversed.map((child) => (child, false)),
          );
        } else {
          results[expression] = _combine([
            for (final child in expression.children) results[child]!,
          ], expression.combination);
        }
        continue;
      }
      final properties = cargo.properties;
      final missing = switch (expression) {
        ColorMatch() => properties.colorId == null,
        CategoryMatch() => properties.categoryId == null,
        ConceptMatch() => properties.wordId == null,
        _ => false,
      };
      if (missing) {
        results[expression] = CargoMatchResult._(
          CargoMatchStatus.incomplete,
          issues: [CargoMatchIssue.missingProperty],
        );
        continue;
      }
      final matched = switch (expression) {
        ColorMatch() => properties.colorId == expression.colorId,
        CategoryMatch() => properties.categoryId == expression.categoryId,
        ConceptMatch() => catalog.relates(
          properties.wordId!,
          expression.conceptId,
        ),
        FeatureMatch() => properties.featureIds.contains(expression.featureId),
        SizeMatch() => cargo.size.id == expression.sizeId,
        WeightMatch() => _within(
          cargo.weight,
          expression.minimum,
          expression.maximum,
        ),
        CapacityUnitsMatch() => _within(
          cargo.capacityUnits,
          expression.minimum,
          expression.maximum,
        ),
        CombinedMatch() => throw StateError('Composite handled above.'),
      };
      results[expression] = CargoMatchResult._(
        matched ? CargoMatchStatus.matched : CargoMatchStatus.notMatched,
      );
    }
    return results[root]!;
  }

  bool _within(num value, num? minimum, num? maximum) =>
      (minimum == null || value >= minimum) &&
      (maximum == null || value <= maximum);
}
