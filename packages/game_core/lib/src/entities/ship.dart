import 'cargo_collection.dart';
import 'cargo_container.dart';
import 'entity_id.dart';
import 'model_validation.dart';

final class ShipCapacity {
  ShipCapacity({required this.totalUnits, required this.maxWeight}) {
    requirePositiveUnits(totalUnits, 'totalUnits');
    requirePositiveFinite(maxWeight, 'maxWeight');
  }
  final int totalUnits;
  final num maxWeight;
}

/// Immutable aggregate. No visual coordinates, rotation or departure behavior.
final class Ship {
  Ship({
    required this.id,
    required this.capacity,
    Iterable<CargoContainer> loadedCargo = const [],
    Iterable<EntityId> acceptanceConditionIds = const [],
  }) : loadedCargo = immutableCargo(loadedCargo),
       acceptanceConditionIds = immutableUniqueById(
         acceptanceConditionIds,
         (id) => id,
         'acceptanceConditionIds',
       ) {
    usedCapacity = usedUnitsWithin(this.loadedCargo, capacity.totalUnits);
    totalWeight = totalCargoWeight(this.loadedCargo);
    if (totalWeight > capacity.maxWeight)
      throw ArgumentError('Loaded cargo exceeds maximum weight.');
  }
  final EntityId id;
  final ShipCapacity capacity;
  final List<CargoContainer> loadedCargo;

  /// References to level-authored rules, including future composite rules.
  /// No implicit AND/OR interpretation is imposed here.
  final List<EntityId> acceptanceConditionIds;
  late final int usedCapacity;
  late final num totalWeight;
  int get totalCapacity => capacity.totalUnits;
  int get remainingCapacity => totalCapacity - usedCapacity;
  num get remainingWeight => capacity.maxWeight - totalWeight;
  bool get capacityTargetReached => usedCapacity == totalCapacity;
}

/// Stable identity only; active fleet and FIFO replacement belong to GC-04.
final class LoadingPoint {
  const LoadingPoint({required this.id});
  final EntityId id;
}
