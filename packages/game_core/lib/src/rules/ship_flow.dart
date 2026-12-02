import '../entities/cargo_balance.dart';
import '../entities/cargo_container.dart';
import '../entities/entity_id.dart';
import '../entities/ship.dart';
import '../entities/ship_fleet.dart';
import 'cargo_acceptance.dart';
import 'ship_targets.dart';

enum ShipFlowIssue {
  pointNotFound,
  pointOccupied,
  queueEmpty,
  shipNotFound,
  shipNotActive,
  invalidData,
  acceptanceRejected,
  acceptanceIncomplete,
  shipNotReady,
  departureIncomplete,
}

enum ShipReadiness { ready, notReady, incomplete }

enum ShipReadinessIssue {
  shipNotFound,
  shipNotActive,
  emptyShip,
  targetNotReached,
  targetOvershootUndetermined,
  conditionsNotEvaluated,
  conditionsRejected,
  cargoUnbalanced,
}

enum ShipConditionDecision { satisfied, rejected, deferred }

/// Pure, deterministic extension for additional configured departure rules.
typedef ShipDepartureCheck = ShipConditionDecision Function(Ship ship);

final class ShipReadinessResult {
  const ShipReadinessResult._(this.shipId, this.readiness, this.issue);
  final EntityId shipId;
  final ShipReadiness readiness;
  final ShipReadinessIssue? issue;
  bool get isReady => readiness == ShipReadiness.ready;
}

final class ShipArrival {
  const ShipArrival(this.pointId, this.ship);
  final EntityId pointId;
  final Ship ship;
}

/// Preserves the complete outgoing manifest, independently of its replacement.
final class ShipDeparture {
  const ShipDeparture(this.pointId, this.ship, this.replacement);
  final EntityId pointId;
  final Ship ship;
  final Ship? replacement;
}

final class ShipFlowResult {
  ShipFlowResult._(
    this.fleet, {
    this.issue,
    this.acceptance,
    Iterable<ShipArrival> arrivals = const [],
    Iterable<ShipDeparture> departures = const [],
    Iterable<ShipReadinessResult> readiness = const [],
  }) : arrivals = List.unmodifiable(arrivals),
       departures = List.unmodifiable(departures),
       readiness = List.unmodifiable(readiness);
  final ShipFleet fleet;
  final ShipFlowIssue? issue;
  final CargoAcceptanceResult? acceptance;
  final List<ShipArrival> arrivals;
  final List<ShipDeparture> departures;
  final List<ShipReadinessResult> readiness;
  bool get isSuccess => issue == null;
  bool get preventsUndo => departures.isNotEmpty;
  bool get queueExhausted => fleet.queue.isEmpty;
}

/// Immutable ship-local operations. No wagon/depot removal, game completion,
/// scoring, animation timing or global transfer is performed here.
final class ShipFlow {
  const ShipFlow();
  ShipFlowResult activateNext(ShipFleet fleet, EntityId pointId) {
    final point = fleet.pointById(pointId);
    if (point == null)
      return ShipFlowResult._(fleet, issue: ShipFlowIssue.pointNotFound);
    if (point.ship != null)
      return ShipFlowResult._(fleet, issue: ShipFlowIssue.pointOccupied);
    final take = fleet.queue.takeNext();
    if (take.ship == null)
      return ShipFlowResult._(fleet, issue: ShipFlowIssue.queueEmpty);
    return ShipFlowResult._(
      ShipFleet(
        loadingPoints: fleet.loadingPoints.map(
          (p) => p.id == pointId ? p.withShip(take.ship) : p,
        ),
        queue: take.remaining,
        departedShips: fleet.departedShips,
      ),
      arrivals: [ShipArrival(pointId, take.ship!)],
    );
  }

  ShipFlowResult fillVacancies(ShipFleet fleet) {
    var next = fleet;
    final arrivals = <ShipArrival>[];
    for (final point in fleet.loadingPoints) {
      if (point.ship != null || next.queue.isEmpty) continue;
      final update = activateNext(next, point.id);
      next = update.fleet;
      arrivals.addAll(update.arrivals);
    }
    return ShipFlowResult._(next, arrivals: arrivals);
  }

  /// Accepts authored or externally generated definitions; never generates ships.
  ShipFlowResult enqueue(ShipFleet fleet, Iterable<Ship> ships) {
    try {
      return ShipFlowResult._(
        ShipFleet(
          loadingPoints: fleet.loadingPoints,
          queue: fleet.queue.appended(ships),
          departedShips: fleet.departedShips,
        ),
      );
    } on ArgumentError {
      return ShipFlowResult._(fleet, issue: ShipFlowIssue.invalidData);
    }
  }

  ShipFlowResult tryLoad(
    ShipFleet fleet,
    EntityId shipId,
    CargoContainer cargo, {
    CargoMatchingCheck? matching,
    CargoBalanceReservation? balanceReservation,
  }) {
    if (fleet.statusOf(shipId) == null)
      return ShipFlowResult._(fleet, issue: ShipFlowIssue.shipNotFound);
    if (fleet.statusOf(shipId) != ShipLifecycle.active)
      return ShipFlowResult._(fleet, issue: ShipFlowIssue.shipNotActive);
    final acceptance = const ShipTargets().evaluateSelected(
      fleet,
      shipId,
      cargo,
      matching: matching,
    );
    if (!acceptance.isAccepted)
      return ShipFlowResult._(
        fleet,
        acceptance: acceptance,
        issue: acceptance.decision == CargoAcceptanceDecision.rejected
            ? ShipFlowIssue.acceptanceRejected
            : ShipFlowIssue.acceptanceIncomplete,
      );
    final point = fleet.pointForShip(shipId)!;
    Ship ship;
    try {
      ship = point.ship!.withAutomaticLoad(
        cargo,
        reservation: balanceReservation,
      );
    } on ArgumentError {
      return ShipFlowResult._(fleet, issue: ShipFlowIssue.invalidData);
    }
    return ShipFlowResult._(
      ShipFleet(
        loadingPoints: fleet.loadingPoints.map(
          (p) => p.id == point.id ? p.withShip(ship) : p,
        ),
        queue: fleet.queue,
        departedShips: fleet.departedShips,
      ),
      acceptance: acceptance,
    );
  }

  ShipReadinessResult readiness(
    ShipFleet fleet,
    EntityId shipId, {
    ShipDepartureCheck? conditions,
  }) {
    ShipReadinessResult no(ShipReadinessIssue issue) =>
        ShipReadinessResult._(shipId, ShipReadiness.notReady, issue);
    ShipReadinessResult pending(ShipReadinessIssue issue) =>
        ShipReadinessResult._(shipId, ShipReadiness.incomplete, issue);
    if (fleet.statusOf(shipId) == null)
      return no(ShipReadinessIssue.shipNotFound);
    if (fleet.statusOf(shipId) != ShipLifecycle.active)
      return no(ShipReadinessIssue.shipNotActive);
    final ship = fleet.pointForShip(shipId)!.ship!;
    // Ship construction enforces physical capacity, weight and manifest validity.
    if (ship.loadedCargo.isEmpty) return no(ShipReadinessIssue.emptyShip);
    if (ship.exceedsCapacityTarget)
      return pending(ShipReadinessIssue.targetOvershootUndetermined);
    if (!ship.capacityTargetReached)
      return no(ShipReadinessIssue.targetNotReached);
    if (ship.balance?.isBalanced == false)
      return no(ShipReadinessIssue.cargoUnbalanced);
    if (conditions == null && ship.departureConditionIds.isNotEmpty)
      return pending(ShipReadinessIssue.conditionsNotEvaluated);
    if (conditions != null) {
      switch (conditions(ship)) {
        case ShipConditionDecision.deferred:
          return pending(ShipReadinessIssue.conditionsNotEvaluated);
        case ShipConditionDecision.rejected:
          return no(ShipReadinessIssue.conditionsRejected);
        case ShipConditionDecision.satisfied:
          break;
      }
    }
    return ShipReadinessResult._(shipId, ShipReadiness.ready, null);
  }

  ShipFlowResult departShip(
    ShipFleet fleet,
    EntityId shipId, {
    ShipDepartureCheck? conditions,
  }) {
    final check = readiness(fleet, shipId, conditions: conditions);
    if (!check.isReady) {
      final issue = switch (check.issue) {
        ShipReadinessIssue.shipNotFound => ShipFlowIssue.shipNotFound,
        ShipReadinessIssue.shipNotActive => ShipFlowIssue.shipNotActive,
        _ =>
          check.readiness == ShipReadiness.incomplete
              ? ShipFlowIssue.departureIncomplete
              : ShipFlowIssue.shipNotReady,
      };
      return ShipFlowResult._(fleet, issue: issue, readiness: [check]);
    }
    return _depart(fleet, [fleet.pointForShip(shipId)!], [check]);
  }

  /// Evaluate each original active ship once, then consume FIFO in fixed point-ID
  /// order. Incoming ships are never evaluated recursively in the same operation.
  ShipFlowResult departReady(
    ShipFleet fleet, {
    ShipDepartureCheck? conditions,
    Set<EntityId> heldShipIds = const {},
  }) {
    final checks = [
      for (final point in fleet.loadingPoints)
        if (point.ship != null && !heldShipIds.contains(point.ship!.id))
          readiness(fleet, point.ship!.id, conditions: conditions),
    ];
    final readyIds = checks
        .where((c) => c.isReady)
        .map((c) => c.shipId)
        .toSet();
    return _depart(
      fleet,
      fleet.loadingPoints.where((p) => readyIds.contains(p.ship?.id)).toList(),
      checks,
    );
  }

  ShipFlowResult _depart(
    ShipFleet fleet,
    List<LoadingPoint> ready,
    List<ShipReadinessResult> checks,
  ) {
    if (ready.isEmpty) return ShipFlowResult._(fleet, readiness: checks);
    var queue = fleet.queue;
    final replacements = <EntityId, Ship?>{};
    final departures = <ShipDeparture>[];
    final arrivals = <ShipArrival>[];
    for (final point in ready) {
      final take = queue.takeNext();
      queue = take.remaining;
      replacements[point.id] = take.ship;
      departures.add(ShipDeparture(point.id, point.ship!, take.ship));
      if (take.ship != null) arrivals.add(ShipArrival(point.id, take.ship!));
    }
    final next = ShipFleet(
      loadingPoints: fleet.loadingPoints.map(
        (p) =>
            replacements.containsKey(p.id) ? p.withShip(replacements[p.id]) : p,
      ),
      queue: queue,
      departedShips: [...fleet.departedShips, ...departures.map((d) => d.ship)],
    );
    return ShipFlowResult._(
      next,
      arrivals: arrivals,
      departures: departures,
      readiness: checks,
    );
  }
}
