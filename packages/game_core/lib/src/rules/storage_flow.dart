import '../entities/cargo_container.dart';
import '../entities/entity_id.dart';
import '../entities/temporary_storage.dart';

enum StorageIssue {
  empty,
  cargoNotFound,
  notTop,
  insufficientCapacity,
  duplicateCargoId,
  invalidData,
}

final class StorageFlowResult {
  const StorageFlowResult._(this.storage, {this.issue, this.cargo});
  final TemporaryStorage storage;
  final StorageIssue? issue;
  final CargoContainer? cargo;
  bool get isSuccess => issue == null;
}

/// Local immutable proposals; global ownership is enforced by CargoTransfers.
final class StorageFlow {
  const StorageFlow();
  StorageFlowResult push(TemporaryStorage storage, CargoContainer cargo) {
    if (storage.cargo.any((c) => c.id == cargo.id))
      return StorageFlowResult._(storage, issue: StorageIssue.duplicateCargoId);
    if (storage.cargo.any(
      (c) => c.size.id == cargo.size.id && c.size != cargo.size,
    ))
      return StorageFlowResult._(storage, issue: StorageIssue.invalidData);
    if (cargo.capacityUnits > storage.remainingCapacity)
      return StorageFlowResult._(
        storage,
        issue: StorageIssue.insufficientCapacity,
      );
    return StorageFlowResult._(
      storage.withCargo([...storage.cargo, cargo]),
      cargo: cargo,
    );
  }

  StorageFlowResult pop(TemporaryStorage storage, EntityId cargoId) {
    if (storage.isEmpty)
      return StorageFlowResult._(storage, issue: StorageIssue.empty);
    if (!storage.cargo.any((c) => c.id == cargoId))
      return StorageFlowResult._(storage, issue: StorageIssue.cargoNotFound);
    if (!storage.canRemove(cargoId))
      return StorageFlowResult._(storage, issue: StorageIssue.notTop);
    return StorageFlowResult._(
      storage.withCargo(storage.cargo.take(storage.cargo.length - 1)),
      cargo: storage.top,
    );
  }
}
