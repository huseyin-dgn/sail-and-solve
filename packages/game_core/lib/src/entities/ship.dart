import 'cargo_balance.dart';
import 'cargo_collection.dart';
import 'cargo_container.dart';
import 'entity_id.dart';
import 'matching_rules.dart';
import 'model_validation.dart';

final class ShipCapacity {
  ShipCapacity({
    required this.totalUnits,
    required this.maxWeight,
    int? targetUnits,
  }) : targetUnits = targetUnits ?? totalUnits {
    requirePositiveUnits(totalUnits, 'totalUnits');
    requirePositiveFinite(maxWeight, 'maxWeight');
    requirePositiveUnits(this.targetUnits, 'targetUnits');
    if (this.targetUnits > totalUnits)
      throw ArgumentError('Target exceeds total capacity.');
  }
  final int totalUnits;
  final num maxWeight;
  final int targetUnits;
}

/// Immutable aggregate. No visual coordinates, rotation or departure behavior.
final class Ship {
  factory Ship.restored({
    required EntityId id,
    required ShipCapacity capacity,
    required Iterable<CargoContainer> loadedCargo,
    required Iterable<EntityId> acceptanceConditionIds,
    required MatchCombination? acceptanceCombination,
    required Iterable<EntityId> departureConditionIds,
    CargoBalanceState? balance,
  }) => Ship._(
    id: id,
    capacity: capacity,
    loadedCargo: loadedCargo,
    acceptanceConditionIds: acceptanceConditionIds,
    acceptanceCombination: acceptanceCombination,
    departureConditionIds: departureConditionIds,
    previousBalance: balance,
  );
  factory Ship({
    required EntityId id,
    required ShipCapacity capacity,
    Iterable<CargoContainer> loadedCargo = const [],
    Iterable<EntityId> acceptanceConditionIds = const [],
    MatchCombination? acceptanceCombination,
    Iterable<EntityId> departureConditionIds = const [],
    CargoBalanceConfiguration? cargoBalance,
  }) => Ship._(
    id: id,
    capacity: capacity,
    loadedCargo: loadedCargo,
    acceptanceConditionIds: acceptanceConditionIds,
    acceptanceCombination: acceptanceCombination,
    departureConditionIds: departureConditionIds,
    cargoBalance: cargoBalance,
  );

  Ship._({
    required this.id,
    required this.capacity,
    Iterable<CargoContainer> loadedCargo = const [],
    Iterable<EntityId> acceptanceConditionIds = const [],
    this.acceptanceCombination,
    Iterable<EntityId> departureConditionIds = const [],
    CargoBalanceConfiguration? cargoBalance,
    CargoBalanceState? previousBalance,
  }) : loadedCargo = immutableCargo(loadedCargo),
       acceptanceConditionIds = immutableUniqueById(
         acceptanceConditionIds,
         (id) => id,
         'acceptanceConditionIds',
       ),
       departureConditionIds = immutableUniqueById(
         departureConditionIds,
         (id) => id,
         'departureConditionIds',
       ) {
    usedCapacity = usedUnitsWithin(this.loadedCargo, capacity.totalUnits);
    totalWeight = totalCargoWeight(this.loadedCargo);
    if (totalWeight > capacity.maxWeight)
      throw ArgumentError('Loaded cargo exceeds maximum weight.');
    balance =
        previousBalance?.withCargo(this.loadedCargo) ??
        (cargoBalance == null
            ? null
            : CargoBalanceState.initial(cargoBalance, this.loadedCargo));
  }
  final EntityId id;
  final ShipCapacity capacity;
  final List<CargoContainer> loadedCargo;

  /// References to level-authored rules, including future composite rules.
  /// No implicit AND/OR interpretation is imposed here.
  final List<EntityId> acceptanceConditionIds;

  /// Explicit relationship for multiple top-level references; never inferred.
  final MatchCombination? acceptanceCombination;
  final List<EntityId> departureConditionIds;
  late final int usedCapacity;
  late final num totalWeight;
  late final CargoBalanceState? balance;
  int get totalCapacity => capacity.totalUnits;
  int get remainingCapacity => totalCapacity - usedCapacity;
  num get remainingWeight => capacity.maxWeight - totalWeight;
  bool get capacityTargetReached => usedCapacity == capacity.targetUnits;
  bool get exceedsCapacityTarget => usedCapacity > capacity.targetUnits;

  Ship withLoadedCargo(Iterable<CargoContainer> cargo) => Ship._(
    id: id,
    capacity: capacity,
    loadedCargo: cargo,
    acceptanceConditionIds: acceptanceConditionIds,
    acceptanceCombination: acceptanceCombination,
    departureConditionIds: departureConditionIds,
    previousBalance: balance,
  );

  /// Engine allocation only: a reserved sequence fixes the automatic region.
  Ship withAutomaticLoad(
    CargoContainer cargo, {
    CargoBalanceReservation? reservation,
  }) => Ship._(
    id: id,
    capacity: capacity,
    loadedCargo: [...loadedCargo, cargo],
    acceptanceConditionIds: acceptanceConditionIds,
    acceptanceCombination: acceptanceCombination,
    departureConditionIds: departureConditionIds,
    previousBalance: balance?.withCargo([
      ...loadedCargo,
      cargo,
    ], reservations: reservation == null ? const {} : {cargo.id: reservation}),
  );

  /// Applies a level default only to ships without their own configuration.
  Ship withCargoBalance(CargoBalanceConfiguration configuration) =>
      balance != null
      ? this
      : Ship._(
          id: id,
          capacity: capacity,
          loadedCargo: loadedCargo,
          acceptanceConditionIds: acceptanceConditionIds,
          acceptanceCombination: acceptanceCombination,
          departureConditionIds: departureConditionIds,
          cargoBalance: configuration,
        );
}

/// Stable dock identity. Ordering uses ordinal [EntityId.value] comparison.
final class LoadingPoint {
  const LoadingPoint({required this.id, this.ship});
  final EntityId id;
  final Ship? ship;
  LoadingPoint withShip(Ship? next) => LoadingPoint(id: id, ship: next);
}
