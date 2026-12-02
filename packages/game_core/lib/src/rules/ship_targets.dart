import '../entities/cargo_container.dart';
import '../entities/entity_id.dart';
import '../entities/future_move.dart';
import '../entities/ship.dart';
import '../entities/ship_fleet.dart';
import 'cargo_acceptance.dart';

enum ShipTargetDecision {
  automatic,
  playerChoice,
  noTarget,
  incomplete,
  invalidData,
}

final class ShipTargetCandidate {
  const ShipTargetCandidate(this.point, this.capacity, this.acceptance);
  final LoadingPoint point;
  final CargoAcceptanceResult capacity;
  final CargoAcceptanceResult acceptance;
  Ship get ship => point.ship!;
}

final class ShipTargetResult {
  ShipTargetResult._(this.decision, Iterable<ShipTargetCandidate> candidates)
    : candidates = List.unmodifiable(candidates);
  final ShipTargetDecision decision;
  final List<ShipTargetCandidate> candidates;
  List<ShipTargetCandidate> get capacityCandidates =>
      List.unmodifiable(candidates.where((c) => c.capacity.isAccepted));
  List<ShipTargetCandidate> get validTargets =>
      List.unmodifiable(candidates.where((c) => c.acceptance.isAccepted));
  ShipTargetCandidate? get automaticTarget =>
      decision == ShipTargetDecision.automatic ? validTargets.single : null;
}

/// Fleet admission always requires an explicit matching evaluation, including
/// ships with no condition references. Local capacity-only loading stays separate.
final class ShipTargets {
  const ShipTargets();
  CargoAcceptanceResult evaluateSelected(
    ShipFleet fleet,
    EntityId shipId,
    CargoContainer cargo, {
    CargoMatchingCheck? matching,
    Map<EntityId, ShipReservation> reservations = const {},
  }) {
    final ship = fleet.pointForShip(shipId)?.ship;
    if (ship == null || fleet.conflictsWith(cargo))
      return CargoAcceptanceResult.rejected([CargoAcceptanceIssue.invalidData]);
    if (fleet.containsCargo(cargo.id))
      return CargoAcceptanceResult.rejected([
        CargoAcceptanceIssue.duplicateCargoId,
      ]);
    final result = const CargoAcceptanceValidator().evaluate(
      ship,
      cargo,
      matching: matching,
      reservedCapacity: reservations[shipId]?.capacity ?? 0,
      reservedWeight: reservations[shipId]?.weight ?? 0,
    );
    if (matching == null && result.isAccepted)
      return CargoAcceptanceResult.requiresMatching;
    return result;
  }

  ShipTargetResult evaluate(
    ShipFleet fleet,
    CargoContainer cargo, {
    CargoMatchingCheck? matching,
    Map<EntityId, ShipReservation> reservations = const {},
    Set<EntityId>? allowedPointIds,
  }) {
    if (fleet.conflictsWith(cargo) || fleet.containsCargo(cargo.id))
      return ShipTargetResult._(ShipTargetDecision.invalidData, []);
    final candidates = [
      for (final point in fleet.loadingPoints)
        if (point.ship != null &&
            (allowedPointIds == null || allowedPointIds.contains(point.id)))
          ShipTargetCandidate(
            point,
            const CargoAcceptanceValidator().evaluateCapacity(
              point.ship,
              cargo,
              reservedCapacity: reservations[point.ship!.id]?.capacity ?? 0,
              reservedWeight: reservations[point.ship!.id]?.weight ?? 0,
            ),
            evaluateSelected(
              fleet,
              point.ship!.id,
              cargo,
              matching: matching,
              reservations: reservations,
            ),
          ),
    ];
    final pending = candidates.any(
      (c) =>
          c.acceptance.decision == CargoAcceptanceDecision.requiresMatching ||
          c.acceptance.decision == CargoAcceptanceDecision.requiresPolicy,
    );
    final count = candidates.where((c) => c.acceptance.isAccepted).length;
    final decision = pending
        ? ShipTargetDecision.incomplete
        : switch (count) {
            0 => ShipTargetDecision.noTarget,
            1 => ShipTargetDecision.automatic,
            _ => ShipTargetDecision.playerChoice,
          };
    return ShipTargetResult._(decision, candidates);
  }
}
