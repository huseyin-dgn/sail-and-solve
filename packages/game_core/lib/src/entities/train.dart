import 'cargo_collection.dart';
import 'cargo_container.dart';
import 'entity_id.dart';
import 'grid.dart';
import 'model_validation.dart';

enum WagonStatus { notArrived, active, departed }

enum WagonDataIssue {
  unknownReference,
  selfBlocking,
  duplicateRelation,
  cyclicBlocking,
  // Historical issue retained for API compatibility; no longer emitted.
  multipleBlockersUnsupported,
  hiddenCargoUnsupported,
  sourceMismatch,
  invalidLifecycle,
  invalidLayout,
}

final class WagonDataException extends ArgumentError {
  WagonDataException(this.issue, {this.cargoId}) : super(issue.name);
  final WagonDataIssue issue;
  final EntityId? cargoId;
}

/// Level-authored anchors and direct blockers, never a geometric simulation.
final class WagonCargoAccess {
  factory WagonCargoAccess({
    required EntityId cargoId,
    bool isVisible = true,
    Iterable<EntityId> blockedBy = const [],
    GridPosition? position,
    int layer = 0,
  }) {
    final blockers = List<EntityId>.of(blockedBy);
    if (blockers.toSet().length != blockers.length)
      throw WagonDataException(
        WagonDataIssue.duplicateRelation,
        cargoId: cargoId,
      );
    if (blockers.contains(cargoId))
      throw WagonDataException(WagonDataIssue.selfBlocking, cargoId: cargoId);
    if (layer < 0)
      throw WagonDataException(WagonDataIssue.invalidLayout, cargoId: cargoId);
    return WagonCargoAccess._(
      cargoId,
      isVisible,
      Set.unmodifiable(blockers),
      position,
      layer,
    );
  }
  const WagonCargoAccess._(
    this.cargoId,
    this.isVisible,
    this.blockedBy,
    this.position,
    this.layer,
  );
  final EntityId cargoId;
  final bool isVisible;
  final Set<EntityId> blockedBy;
  final GridPosition? position;
  final int layer;
}

final class Wagon {
  factory Wagon({
    required EntityId id,
    GridSize? gridSize,
    Iterable<CargoContainer> cargo = const [],
    Iterable<WagonCargoAccess> access = const [],
    WagonStatus status = WagonStatus.active,
    Iterable<EntityId> removedCargoIds = const [],
  }) {
    final items = immutableCargo(cargo);
    final supplied = List<WagonCargoAccess>.of(access);
    final byId = <EntityId, WagonCargoAccess>{};
    final ids = items.map((c) => c.id).toSet();
    final removed = Set<EntityId>.unmodifiable(
      immutableUniqueById(removedCargoIds, (id) => id, 'removedCargoIds'),
    );
    if (removed.any(ids.contains) ||
        (status == WagonStatus.departed && items.isNotEmpty) ||
        (status == WagonStatus.notArrived && removed.isNotEmpty)) {
      throw WagonDataException(WagonDataIssue.invalidLifecycle);
    }
    for (final item in items) {
      if (item.sourceWagonId != null && item.sourceWagonId != id)
        throw WagonDataException(
          WagonDataIssue.sourceMismatch,
          cargoId: item.id,
        );
    }
    for (final entry in supplied) {
      if (byId.containsKey(entry.cargoId))
        throw WagonDataException(
          WagonDataIssue.duplicateRelation,
          cargoId: entry.cargoId,
        );
      if (!ids.contains(entry.cargoId) ||
          entry.blockedBy.any((id) => !ids.contains(id)))
        throw WagonDataException(
          WagonDataIssue.unknownReference,
          cargoId: entry.cargoId,
        );
      // GC-03 supports VG04's visible base cargo only. No hidden selection rule.
      if (!entry.isVisible)
        throw WagonDataException(
          WagonDataIssue.hiddenCargoUnsupported,
          cargoId: entry.cargoId,
        );
      if (gridSize != null &&
          entry.position != null &&
          (entry.position!.column >= gridSize.width ||
              entry.position!.row >= gridSize.height)) {
        throw WagonDataException(
          WagonDataIssue.invalidLayout,
          cargoId: entry.cargoId,
        );
      }
      byId[entry.cargoId] = entry;
    }
    final complete = List<WagonCargoAccess>.unmodifiable(
      items.map((item) => byId[item.id] ?? WagonCargoAccess(cargoId: item.id)),
    );
    // Kahn traversal covers every edge, including shared dependency branches.
    // Iterative O(V + E) validation avoids recursion limits in dense arenas.
    final pending = {
      for (final entry in complete) entry.cargoId: entry.blockedBy.length,
    };
    final dependents = <EntityId, List<EntityId>>{};
    for (final entry in complete) {
      for (final blocker in entry.blockedBy) {
        dependents.putIfAbsent(blocker, () => []).add(entry.cargoId);
      }
    }
    final ready = [
      for (final entry in pending.entries)
        if (entry.value == 0) entry.key,
    ];
    var visited = 0;
    for (var cursor = 0; cursor < ready.length; cursor++) {
      visited++;
      for (final dependent in dependents[ready[cursor]] ?? <EntityId>[]) {
        pending[dependent] = pending[dependent]! - 1;
        if (pending[dependent] == 0) ready.add(dependent);
      }
    }
    if (visited != complete.length) {
      throw WagonDataException(
        WagonDataIssue.cyclicBlocking,
        cargoId: pending.entries.firstWhere((e) => e.value > 0).key,
      );
    }
    return Wagon._(id, gridSize, items, complete, status, removed);
  }
  const Wagon._(
    this.id,
    this.gridSize,
    this.cargo,
    this.access,
    this.status,
    this.removedCargoIds,
  );
  final EntityId id;
  final GridSize? gridSize;
  final List<CargoContainer> cargo;

  /// Canonical cargo order; missing declarations become visible, unblocked cargo.
  final List<WagonCargoAccess> access;
  final WagonStatus status;

  /// Identity-only removal receipts, not undo history or current world locations.
  final Set<EntityId> removedCargoIds;
  bool get isEmpty => cargo.isEmpty;
  int get remainingCargoCount => cargo.length;
  int get remainingCapacityUnits => totalCargoUnits(cargo);
  WagonCargoAccess? accessFor(EntityId id) =>
      access.where((entry) => entry.cargoId == id).firstOrNull;
  Wagon withStatus(WagonStatus next) => next == status
      ? this
      : Wagon(
          id: id,
          gridSize: gridSize,
          cargo: cargo,
          access: access,
          status: next,
          removedCargoIds: removedCargoIds,
        );
}

final class WagonFlowPolicy {
  const WagonFlowPolicy.allAtStart() : activeWagonLimit = null;
  WagonFlowPolicy.sequential({required int activeWagonLimit})
    : activeWagonLimit = activeWagonLimit {
    requirePositiveUnits(activeWagonLimit, 'activeWagonLimit');
  }

  /// Null means all level-authored wagons initially active, not an arbitrary limit.
  final int? activeWagonLimit;
  bool get isSequential => activeWagonLimit != null;
}

final class Train {
  Train({
    required this.id,
    Iterable<Wagon> wagons = const [],
    this.flowPolicy = const WagonFlowPolicy.allAtStart(),
  }) : wagons = immutableUniqueById(wagons, (item) => item.id, 'wagons') {
    final knownCargoIds = <EntityId>{};
    var waitingStarted = false;
    for (final wagon in this.wagons) {
      for (final id in [
        ...wagon.cargo.map((c) => c.id),
        ...wagon.removedCargoIds,
      ]) {
        if (!knownCargoIds.add(id))
          throw ArgumentError('Cargo identity belongs to multiple wagons.');
      }
      if (wagon.status == WagonStatus.notArrived) {
        if (!flowPolicy.isSequential)
          throw WagonDataException(WagonDataIssue.invalidLifecycle);
        waitingStarted = true;
      } else if (waitingStarted) {
        throw WagonDataException(WagonDataIssue.invalidLifecycle);
      }
    }
    if (flowPolicy.isSequential &&
        activeWagons.length > flowPolicy.activeWagonLimit!)
      throw WagonDataException(WagonDataIssue.invalidLifecycle);
    requireConsistentSizes(this.wagons.expand((wagon) => wagon.cargo));
  }
  factory Train.initial({
    required EntityId id,
    Iterable<Wagon> wagons = const [],
    WagonFlowPolicy flowPolicy = const WagonFlowPolicy.allAtStart(),
  }) {
    final source = List<Wagon>.of(wagons);
    if (source.any(
      (w) => w.status != WagonStatus.active || w.removedCargoIds.isNotEmpty,
    ))
      throw WagonDataException(WagonDataIssue.invalidLifecycle);
    return Train(
      id: id,
      flowPolicy: flowPolicy,
      wagons: [
        for (var i = 0; i < source.length; i++)
          source[i].withStatus(
            flowPolicy.activeWagonLimit == null ||
                    i < flowPolicy.activeWagonLimit!
                ? WagonStatus.active
                : WagonStatus.notArrived,
          ),
      ],
    );
  }
  final EntityId id;

  /// The single authority for wagon ownership and order. No duplicated train ID/index.
  final List<Wagon> wagons;
  final WagonFlowPolicy flowPolicy;
  List<Wagon> get activeWagons =>
      List.unmodifiable(wagons.where((w) => w.status == WagonStatus.active));
  List<Wagon> get notArrivedWagons => List.unmodifiable(
    wagons.where((w) => w.status == WagonStatus.notArrived),
  );
  List<Wagon> get departedWagons =>
      List.unmodifiable(wagons.where((w) => w.status == WagonStatus.departed));
  int get remainingCargoCount =>
      wagons.fold(0, (total, w) => total + w.remainingCargoCount);
  int get remainingCapacityUnits =>
      totalCargoUnits(wagons.expand((w) => w.cargo));
  Wagon? wagonById(EntityId id) => wagons.where((w) => w.id == id).firstOrNull;
}
