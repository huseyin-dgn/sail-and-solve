import 'cargo_collection.dart';
import 'cargo_container.dart';
import 'entity_id.dart';
import 'model_validation.dart';

final class TemporaryStorage {
  TemporaryStorage({
    required this.id,
    required this.capacity,
    Iterable<CargoContainer> cargo = const [],
  }) : cargo = immutableCargo(cargo) {
    requirePositiveUnits(capacity, 'capacity');
    usedCapacity = usedUnitsWithin(this.cargo, capacity);
  }
  final EntityId id;
  final int capacity;

  /// Bottom to top; only [top] can leave through normal storage operations.
  final List<CargoContainer> cargo;
  late final int usedCapacity;
  int get remainingCapacity => capacity - usedCapacity;
  bool get isEmpty => cargo.isEmpty;
  CargoContainer? get top => cargo.lastOrNull;
  bool canRemove(EntityId cargoId) => top?.id == cargoId;
  bool canAccept(CargoContainer item) =>
      item.capacityUnits <= remainingCapacity &&
      !cargo.any(
        (c) =>
            c.id == item.id ||
            (c.size.id == item.size.id && c.size != item.size),
      );

  TemporaryStorage withCargo(Iterable<CargoContainer> items) =>
      TemporaryStorage(id: id, capacity: capacity, cargo: items);
}
