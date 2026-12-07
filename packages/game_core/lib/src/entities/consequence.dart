import 'cargo_container.dart';
import 'entity_id.dart';
import 'model_validation.dart';
import 'ship_fleet.dart';
import 'temporary_storage.dart';
import 'train_yard.dart';

enum ConsequenceStoragePolicy { shared, separate }

enum AreaTransferDirection { forward, bidirectional }

enum AreaTransferPolicy { direct, unlimitedHolding }

enum TransferReleaseOrder { any, fifo, lifo }

enum TransferReleaseTargets { shipOnly, shipOrStorage }

enum DirectTransferTarget { selectedShip }

/// Explicit action economy. No cost is inferred for an unresolved policy.
final class ConsequenceActionCost {
  const ConsequenceActionCost({
    required this.consumeMove,
    required this.advanceTurn,
  });
  final bool consumeMove, advanceTurn;
}

Set<EntityId> _ids(Iterable<EntityId> values) {
  final list = values.toList();
  if (list.toSet().length != list.length)
    throw ArgumentError('Duplicate area reference');
  return Set.unmodifiable(list);
}

final class CargoArea {
  CargoArea({
    required this.id,
    required Iterable<EntityId> trainIds,
    required Iterable<EntityId> loadingPointIds,
    required this.storageId,
    required Iterable<EntityId> transferPointIds,
  }) : trainIds = _ids(trainIds),
       loadingPointIds = _ids(loadingPointIds),
       transferPointIds = _ids(transferPointIds);
  final EntityId id, storageId;
  final Set<EntityId> trainIds, loadingPointIds, transferPointIds;
}

final class AreaTransferPoint {
  const AreaTransferPoint({
    required this.id,
    required this.fromAreaId,
    required this.toAreaId,
    required this.direction,
    required this.policy,
    this.cost,
    this.releaseCost,
    this.releaseOrder,
    this.releaseTargets,
    this.directTarget,
  });
  final EntityId id, fromAreaId, toAreaId;
  final AreaTransferDirection direction;
  final AreaTransferPolicy policy;
  final ConsequenceActionCost? cost, releaseCost;
  final TransferReleaseOrder? releaseOrder;
  final TransferReleaseTargets? releaseTargets;
  final DirectTransferTarget? directTarget;
  bool allows(EntityId from, EntityId to) =>
      (from == fromAreaId && to == toAreaId) ||
      (direction == AreaTransferDirection.bidirectional &&
          from == toAreaId &&
          to == fromAreaId);
}

/// References existing owners; no extra fleets, trains, wagons or cargo copies.
final class ConsequenceConfiguration {
  ConsequenceConfiguration({
    required this.enabled,
    required Iterable<CargoArea> areas,
    required Iterable<AreaTransferPoint> transferPoints,
    required this.storagePolicy,
  }) : areas = immutableUniqueById(areas, (a) => a.id, 'areas'),
       transferPoints = immutableUniqueById(
         transferPoints,
         (p) => p.id,
         'transferPoints',
       ) {
    if ((!enabled &&
            (this.areas.isNotEmpty || this.transferPoints.isNotEmpty)) ||
        (enabled && (this.areas.length != 2 || this.transferPoints.isEmpty))) {
      throw ArgumentError('Consequence requires exactly two connected areas');
    }
    for (final point in this.transferPoints) {
      if (point.fromAreaId == point.toAreaId ||
          area(point.fromAreaId) == null ||
          area(point.toAreaId) == null ||
          !area(point.fromAreaId)!.transferPointIds.contains(point.id) ||
          !area(point.toAreaId)!.transferPointIds.contains(point.id)) {
        throw ArgumentError('Invalid transfer connection');
      }
    }
    for (final area in this.areas) {
      if (area.transferPointIds.any((id) => point(id) == null))
        throw ArgumentError('Unknown transfer point');
    }
  }
  final bool enabled;
  final List<CargoArea> areas;
  final List<AreaTransferPoint> transferPoints;
  final ConsequenceStoragePolicy storagePolicy;
  CargoArea? area(EntityId id) => areas.where((a) => a.id == id).firstOrNull;
  AreaTransferPoint? point(EntityId id) =>
      transferPoints.where((p) => p.id == id).firstOrNull;
  CargoArea? areaForTrain(EntityId trainId) =>
      areas.where((a) => a.trainIds.contains(trainId)).firstOrNull;
  bool get hasUnresolvedPolicy => transferPoints.any(
    (point) =>
        point.cost == null ||
        (point.policy == AreaTransferPolicy.direct
            ? point.directTarget == null
            : point.releaseOrder == null ||
                  point.releaseCost == null ||
                  point.releaseTargets == null),
  );
}

/// A real transfer-point owner. areaId is the receiving area, not a second owner.
final class TransferPointCargo {
  const TransferPointCargo({
    required this.cargo,
    required this.pointId,
    required this.areaId,
  });
  final CargoContainer cargo;
  final EntityId pointId, areaId;
}

final class ConsequenceCargoState {
  ConsequenceCargoState({
    required this.configuration,
    Iterable<TemporaryStorage> additionalStorages = const [],
    Iterable<TransferPointCargo> cargo = const [],
  }) : additionalStorages = immutableUniqueById(
         additionalStorages,
         (s) => s.id,
         'area storages',
       ),
       cargo = immutableUniqueById(cargo, (c) => c.cargo.id, 'transfer cargo');
  final ConsequenceConfiguration configuration;
  final List<TemporaryStorage> additionalStorages;
  final List<TransferPointCargo> cargo;
  ConsequenceCargoState withContents({
    Iterable<TemporaryStorage>? additionalStorages,
    Iterable<TransferPointCargo>? cargo,
  }) => ConsequenceCargoState(
    configuration: configuration,
    additionalStorages: additionalStorages ?? this.additionalStorages,
    cargo: cargo ?? this.cargo,
  );
  bool canRemove(TransferPointCargo entry) {
    final point = configuration.point(entry.pointId)!;
    final order = point.releaseOrder;
    if (order == null ||
        point.releaseCost == null ||
        point.releaseTargets == null)
      return false;
    final held = cargo.where((item) => item.pointId == entry.pointId);
    return switch (order) {
      TransferReleaseOrder.any => true,
      TransferReleaseOrder.fifo => held.first.cargo.id == entry.cargo.id,
      TransferReleaseOrder.lifo => held.last.cargo.id == entry.cargo.id,
    };
  }

  void validate(TrainYard yard, ShipFleet fleet, TemporaryStorage primary) {
    if (!configuration.enabled) {
      if (cargo.isNotEmpty || additionalStorages.isNotEmpty)
        throw ArgumentError('Disabled area contents');
      return;
    }
    for (final edge in yard.blockers) {
      final lower = yard.sourceOf(edge.cargoId)!;
      final upper = yard.sourceOf(edge.blockerId)!;
      if (configuration.areaForTrain(lower.train.id)?.id !=
          configuration.areaForTrain(upper.train.id)?.id) {
        throw ArgumentError('Physical blockers must share an area');
      }
    }
    // The entire authored footprint set includes removal receipts. Validate
    // support and both lateral bands before accepting area ownership, not only
    // currently accessible cargo. No cross-area physical dependency is legal.
    final physical = yard.physicalIndex;
    if (physical != null) {
      final layout = physical.geometry;
      final relations = physical.snapshot(layout.placements.keys);
      EntityId? areaFor(EntityId id) =>
          configuration.areaForTrain(yard.sourceOf(id)!.train.id)?.id;
      for (final entry in relations.entries) {
        final owner = areaFor(entry.key);
        if (owner == null ||
            [
              ...entry.value.overhead,
              ...entry.value.negativeSide,
              ...entry.value.positiveSide,
              ...layout.supports[entry.key]!,
            ].any((id) => areaFor(id) != owner)) {
          throw ArgumentError('Physical dependencies must share an area');
        }
      }
    }
    final assigned = <EntityId>{};
    final trainIds = yard.trains.map((t) => t.id).toSet();
    final storageIds = {primary.id, ...additionalStorages.map((s) => s.id)};
    if (storageIds.length != additionalStorages.length + 1)
      throw ArgumentError('Duplicate storage');
    final usedStorages = <EntityId>{};
    for (final area in configuration.areas) {
      if (!trainIds.containsAll(area.trainIds) ||
          area.trainIds.any((id) => !assigned.add(id))) {
        throw ArgumentError('Conflicting train membership');
      }
      if (area.loadingPointIds.any((id) => fleet.pointById(id) == null))
        throw ArgumentError('Unknown ship point');
      if (!storageIds.contains(area.storageId))
        throw ArgumentError('Unknown storage');
      usedStorages.add(area.storageId);
    }
    final shared =
        configuration.storagePolicy == ConsequenceStoragePolicy.shared;
    if (assigned.length != trainIds.length ||
        usedStorages.length != storageIds.length ||
        (shared ? usedStorages.length != 1 : usedStorages.length != 2)) {
      throw ArgumentError('Invalid area/storage membership');
    }
    for (final entry in cargo) {
      final point = configuration.point(entry.pointId);
      if (point == null ||
          point.policy != AreaTransferPolicy.unlimitedHolding ||
          configuration.area(entry.areaId) == null ||
          (entry.areaId != point.toAreaId &&
              !(point.direction == AreaTransferDirection.bidirectional &&
                  entry.areaId == point.fromAreaId))) {
        throw ArgumentError('Invalid transfer cargo owner');
      }
    }
  }
}
