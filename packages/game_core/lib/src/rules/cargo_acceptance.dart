import '../entities/cargo_container.dart';
import '../entities/entity_id.dart';
import '../entities/model_validation.dart';
import '../entities/ship.dart';

enum CargoAcceptanceIssue {
  invalidData,
  duplicateCargoId,
  insufficientCapacity,
  weightLimit,
  matchingNotEvaluated,
  matchingRejected,
  targetOvershootUndetermined,
}

enum CargoAcceptanceDecision {
  accepted,
  rejected,
  requiresMatching,
  requiresPolicy,
}

enum CargoMatchingDecision { accepted, rejected, deferred }

/// GC-06 extension point. Implementations must be pure and deterministic.
typedef CargoMatchingCheck = CargoMatchingDecision Function(
  Ship ship,
  CargoContainer cargo,
);

final class CargoAcceptanceResult {
  const CargoAcceptanceResult._(this.decision, this.issues);
  final CargoAcceptanceDecision decision;
  final List<CargoAcceptanceIssue> issues;
  bool get isAccepted => decision == CargoAcceptanceDecision.accepted;
  static const accepted = CargoAcceptanceResult._(
    CargoAcceptanceDecision.accepted,
    [],
  );
  static const requiresMatching = CargoAcceptanceResult._(
    CargoAcceptanceDecision.requiresMatching,
    [CargoAcceptanceIssue.matchingNotEvaluated],
  );
  static const requiresTargetPolicy = CargoAcceptanceResult._(
    CargoAcceptanceDecision.requiresPolicy,
    [CargoAcceptanceIssue.targetOvershootUndetermined],
  );
  factory CargoAcceptanceResult.rejected(
    Iterable<CargoAcceptanceIssue> issues,
  ) {
    final snapshot = List<CargoAcceptanceIssue>.unmodifiable(issues);
    if (snapshot.isEmpty) throw ArgumentError('Rejection must have a reason.');
    return CargoAcceptanceResult._(CargoAcceptanceDecision.rejected, snapshot);
  }
}

final class ShipCandidate {
  const ShipCandidate({required this.ship, required this.acceptance});
  final Ship ship;
  final CargoAcceptanceResult acceptance;
}

/// Stateless admission checks. There is no ship preference or automatic choice.
final class CargoAcceptanceValidator {
  const CargoAcceptanceValidator();
  CargoAcceptanceResult evaluate(
    Ship? ship,
    CargoContainer? cargo, {
    CargoMatchingCheck? matching,
    int reservedCapacity = 0,
    num reservedWeight = 0,
  }) {
    final basic = evaluateCapacity(
      ship,
      cargo,
      reservedCapacity: reservedCapacity,
      reservedWeight: reservedWeight,
    );
    if (!basic.isAccepted) return basic;
    if (cargo!.capacityUnits >
        ship!.capacity.targetUnits - ship.usedCapacity - reservedCapacity)
      return CargoAcceptanceResult.requiresTargetPolicy;
    if (matching == null)
      return ship.acceptanceConditionIds.isEmpty
          ? CargoAcceptanceResult.accepted
          : CargoAcceptanceResult.requiresMatching;
    return switch (matching(ship, cargo)) {
      CargoMatchingDecision.accepted => CargoAcceptanceResult.accepted,
      CargoMatchingDecision.rejected => CargoAcceptanceResult.rejected([
        CargoAcceptanceIssue.matchingRejected,
      ]),
      CargoMatchingDecision.deferred => CargoAcceptanceResult.requiresMatching,
    };
  }

  /// Structural capacity/weight checks only, never proof of a matching target.
  CargoAcceptanceResult evaluateCapacity(
    Ship? ship,
    CargoContainer? cargo, {
    int reservedCapacity = 0,
    num reservedWeight = 0,
  }) {
    if (ship == null ||
        cargo == null ||
        reservedCapacity < 0 ||
        reservedWeight < 0 ||
        !reservedWeight.isFinite)
      return CargoAcceptanceResult.rejected([CargoAcceptanceIssue.invalidData]);
    final issues = <CargoAcceptanceIssue>[];
    if (ship.loadedCargo.any(
      (item) => item.size.id == cargo.size.id && item.size != cargo.size,
    ))
      issues.add(CargoAcceptanceIssue.invalidData);
    if (ship.loadedCargo.any((item) => item.id == cargo.id))
      issues.add(CargoAcceptanceIssue.duplicateCargoId);
    if (cargo.capacityUnits > ship.remainingCapacity - reservedCapacity)
      issues.add(CargoAcceptanceIssue.insufficientCapacity);
    if (cargo.weight > ship.remainingWeight - reservedWeight)
      issues.add(CargoAcceptanceIssue.weightLimit);
    if (issues.isNotEmpty) return CargoAcceptanceResult.rejected(issues);
    return CargoAcceptanceResult.accepted;
  }

  /// All evaluations in input order, including rejections/deferred matching.
  /// Order is not a priority policy; callers must not assume first-is-target.
  List<ShipCandidate> evaluateCandidates(
    Iterable<Ship> ships,
    CargoContainer? cargo, {
    CargoMatchingCheck? matching,
  }) {
    final snapshot = immutableUniqueById(ships, (ship) => ship.id, 'ships');
    final sizes = <EntityId, CargoSize>{};
    final loadedIds = <EntityId>{};
    for (final ship in snapshot) {
      for (final item in ship.loadedCargo) {
        if (!loadedIds.add(item.id))
          throw ArgumentError('Candidate ships repeat a loaded cargo ID.');
        final previous = sizes[item.size.id];
        if (previous != null && previous != item.size)
          throw ArgumentError(
            'Candidate ships contain conflicting size definitions.',
          );
        sizes[item.size.id] = item.size;
      }
    }
    final existingSize = cargo == null ? null : sizes[cargo.size.id];
    if (existingSize != null && existingSize != cargo!.size) {
      final invalid = CargoAcceptanceResult.rejected([
        CargoAcceptanceIssue.invalidData,
      ]);
      return List.unmodifiable(
        snapshot.map((ship) => ShipCandidate(ship: ship, acceptance: invalid)),
      );
    }
    return List.unmodifiable(
      snapshot.map(
        (ship) => ShipCandidate(
          ship: ship,
          acceptance: evaluate(ship, cargo, matching: matching),
        ),
      ),
    );
  }
}

final class CargoLoadResult {
  const CargoLoadResult({required this.ship, required this.acceptance});

  /// Original ship on rejection/defer; a new snapshot only on acceptance.
  final Ship? ship;
  final CargoAcceptanceResult acceptance;
}

/// Single-ship snapshot construction only; no source removal or global move.
final class CargoLoading {
  const CargoLoading();
  CargoLoadResult tryLoad(
    Ship? ship,
    CargoContainer? cargo, {
    CargoMatchingCheck? matching,
  }) {
    final acceptance = const CargoAcceptanceValidator().evaluate(
      ship,
      cargo,
      matching: matching,
    );
    if (!acceptance.isAccepted)
      return CargoLoadResult(ship: ship, acceptance: acceptance);
    final next = ship!.withLoadedCargo([...ship.loadedCargo, cargo!]);
    return CargoLoadResult(ship: next, acceptance: acceptance);
  }
}
