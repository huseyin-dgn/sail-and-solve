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

  /// Bottom to top; LIFO commands remain GC-05 work.
  final List<CargoContainer> cargo;
  late final int usedCapacity;
  int get remainingCapacity => capacity - usedCapacity;
}
