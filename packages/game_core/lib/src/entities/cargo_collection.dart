import 'cargo_container.dart';
import 'entity_id.dart';
import 'model_validation.dart';

List<CargoContainer> immutableCargo(Iterable<CargoContainer> source) {
  final cargo = immutableUniqueById(source, (item) => item.id, 'cargo');
  requireConsistentSizes(cargo);
  return cargo;
}

void requireConsistentSizes(Iterable<CargoContainer> cargo) {
  final sizes = <EntityId, CargoSize>{};
  for (final item in cargo) {
    final previous = sizes[item.size.id];
    if (previous != null && previous != item.size)
      throw ArgumentError(
        'Conflicting definitions for cargo size ${item.size.id}.',
      );
    sizes[item.size.id] = item.size;
  }
}

int usedUnitsWithin(Iterable<CargoContainer> cargo, int capacity) {
  var used = 0;
  for (final item in cargo) {
    // Subtraction before addition also avoids overflowing an integer total.
    if (item.capacityUnits > capacity - used)
      throw ArgumentError('Cargo exceeds capacity units.');
    used += item.capacityUnits;
  }
  return used;
}

int totalCargoUnits(Iterable<CargoContainer> cargo) {
  var total = 0;
  for (final item in cargo) {
    final next = total + item.capacityUnits;
    if (next < total)
      throw ArgumentError('Cargo capacity total cannot be represented.');
    total = next;
  }
  return total;
}

num totalCargoWeight(Iterable<CargoContainer> cargo) {
  num total = 0;
  for (final item in cargo) {
    final next = total + item.weight;
    if (!next.isFinite || next < total)
      throw ArgumentError('Cargo weight total cannot be represented.');
    total = next;
  }
  return total;
}
