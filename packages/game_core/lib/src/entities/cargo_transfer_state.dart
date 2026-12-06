import '../rules/cargo_accessibility.dart';
import 'cargo_collection.dart';
import 'cargo_container.dart';
import 'consequence.dart';
import 'entity_id.dart';
import 'ship_fleet.dart';
import 'temporary_storage.dart';
import 'train.dart';
import 'train_yard.dart';
import 'transformation.dart';

enum CargoLocationKind {
  stationOutput,
  transferPoint,
  activeWagon,
  notArrivedWagon,
  storage,
  activeShip,
  queuedShip,
  departedShip,
}

enum CargoIntegrityIssue {
  duplicateCargoId,
  inconsistentSize,
  orphanRemovalReceipt,
  sourceMismatch,
  invalidRetrievalRights,
}

final class CargoIntegrityException extends ArgumentError {
  CargoIntegrityException(this.issue) : super(issue.name);
  final CargoIntegrityIssue issue;
}

/// Expected owner for a command; never an authoritative location registry.
final class CargoAddress {
  const CargoAddress(this.kind, this.ownerId);
  final CargoLocationKind kind;
  final EntityId ownerId;
  @override
  bool operator ==(Object other) =>
      other is CargoAddress && kind == other.kind && ownerId == other.ownerId;
  @override
  int get hashCode => Object.hash(kind, ownerId);
}

final class CargoLocation {
  CargoLocation._(
    this.cargo,
    this.address, {
    this.trainId,
    this.pointId,
    this.areaId,
    required this.isAccessible,
    Iterable<EntityId> blockers = const [],
  }) : blockingCargoIds = List.unmodifiable(blockers);
  final CargoContainer cargo;
  final CargoAddress address;
  final EntityId? trainId;
  final EntityId? pointId;
  final EntityId? areaId;
  final bool isAccessible;
  final List<EntityId> blockingCargoIds;
  CargoLocationKind get kind => address.kind;
  bool get isActive =>
      kind == CargoLocationKind.stationOutput ||
      kind == CargoLocationKind.activeWagon ||
      kind == CargoLocationKind.activeShip ||
      kind == CargoLocationKind.storage ||
      kind == CargoLocationKind.transferPoint;
  bool get isShipped => kind == CargoLocationKind.departedShip;
}

/// Minimal atomic transfer boundary, not a turn engine or complete GameState.
final class CargoTransferState {
  CargoTransferState({
    required this.yard,
    required this.fleet,
    required this.storage,
    required this.remainingRetrievals,
    this.consequence,
    this.transformation,
  }) {
    if (yard.physicalIndex != null &&
        consequence?.configuration.enabled == true) {
      throw ArgumentError(
        'Physical policy requires a single arena in GP-02.03',
      );
    }
    consequence?.validate(yard, fleet, storage);
    if (remainingRetrievals < 0)
      throw CargoIntegrityException(CargoIntegrityIssue.invalidRetrievalRights);
    final items = allCargo.toList();
    final byId = <EntityId, CargoContainer>{};
    for (final item in items) {
      if (byId.containsKey(item.id))
        throw CargoIntegrityException(CargoIntegrityIssue.duplicateCargoId);
      byId[item.id] = item;
    }
    try {
      requireConsistentSizes(items);
    } on ArgumentError {
      throw CargoIntegrityException(CargoIntegrityIssue.inconsistentSize);
    }
    final lineage = transformation?.lineage;
    if (lineage != null &&
        (byId.length != lineage.liveIds.length ||
            !byId.keys.toSet().containsAll(lineage.liveIds) ||
            byId.entries.any(
              (e) => !identical(e.value, lineage.cargoById[e.key]),
            ))) {
      throw CargoIntegrityException(CargoIntegrityIssue.duplicateCargoId);
    }
    // GC-03 removal receipts are historical IDs, not duplicate live locations.
    // Every receipt must still resolve to an owned cargo object somewhere.
    for (final wagon in yard.trains.expand((t) => t.wagons)) {
      for (final cargoId in wagon.removedCargoIds) {
        final item =
            byId[cargoId] ??
            (lineage?.consumedIds.contains(cargoId) == true
                ? lineage!.cargoById[cargoId]
                : null);
        if (item == null)
          throw CargoIntegrityException(
            CargoIntegrityIssue.orphanRemovalReceipt,
          );
        if (item.sourceWagonId != null && item.sourceWagonId != wagon.id)
          throw CargoIntegrityException(CargoIntegrityIssue.sourceMismatch);
      }
    }
  }
  final TransformationState? transformation;
  final ConsequenceCargoState? consequence;
  final TrainYard yard;
  final ShipFleet fleet;
  final TemporaryStorage storage;
  final int remainingRetrievals;
  bool get hasCargoBalance =>
      fleet.knownShips.any((ship) => ship.balance != null);
  List<TemporaryStorage> get storages =>
      List.unmodifiable([storage, ...?consequence?.additionalStorages]);
  TemporaryStorage? storageById(EntityId id) =>
      storages.where((s) => s.id == id).firstOrNull;
  Iterable<CargoContainer> get allCargo sync* {
    yield* transformation?.outputs.map((e) => e.cargo) ?? <CargoContainer>[];
    yield* yard.trains.expand((t) => t.wagons).expand((w) => w.cargo);
    yield* storages.expand((s) => s.cargo);
    yield* consequence?.cargo.map((entry) => entry.cargo) ?? <CargoContainer>[];
    yield* fleet.knownShips.expand((s) => s.loadedCargo);
  }

  Set<EntityId> get cargoIds => Set.unmodifiable(allCargo.map((c) => c.id));

  CargoLocation? locate(EntityId cargoId) {
    final output = transformation?.outputs
        .where((e) => e.cargo.id == cargoId)
        .firstOrNull;
    if (output != null)
      return CargoLocation._(
        output.cargo,
        CargoAddress(CargoLocationKind.stationOutput, output.stationId),
        areaId: output.areaId,
        isAccessible: true,
      );

    final source = yard.sourceOf(cargoId);
    if (source?.cargo != null) {
      final active = source!.wagon.status == WagonStatus.active;
      final access = const CargoAccessibility().inspect(yard, cargoId);
      return CargoLocation._(
        source.cargo!,
        CargoAddress(
          active
              ? CargoLocationKind.activeWagon
              : CargoLocationKind.notArrivedWagon,
          source.wagon.id,
        ),
        trainId: source.train.id,
        areaId: consequence?.configuration.areaForTrain(source.train.id)?.id,
        isAccessible: access.isAccessible,
        blockers: access.blockingCargoIds,
      );
    }
    final entry = consequence?.cargo
        .where((e) => e.cargo.id == cargoId)
        .firstOrNull;
    if (entry != null)
      return CargoLocation._(
        entry.cargo,
        CargoAddress(CargoLocationKind.transferPoint, entry.pointId),
        areaId: entry.areaId,
        isAccessible: consequence!.canRemove(entry),
      );
    for (final store in storages) {
      final stored = store.cargo.where((c) => c.id == cargoId).firstOrNull;
      if (stored != null)
        return CargoLocation._(
          stored,
          CargoAddress(CargoLocationKind.storage, store.id),
          isAccessible: store.canRemove(cargoId),
        );
    }
    for (final ship in fleet.knownShips) {
      final cargo = ship.loadedCargo.where((c) => c.id == cargoId).firstOrNull;
      if (cargo == null) continue;
      final kind = switch (fleet.statusOf(ship.id)!) {
        ShipLifecycle.active => CargoLocationKind.activeShip,
        ShipLifecycle.queued => CargoLocationKind.queuedShip,
        ShipLifecycle.departed => CargoLocationKind.departedShip,
      };
      return CargoLocation._(
        cargo,
        CargoAddress(kind, ship.id),
        pointId: fleet.pointForShip(ship.id)?.id,
        isAccessible: kind == CargoLocationKind.activeShip,
      );
    }
    return null;
  }
}
