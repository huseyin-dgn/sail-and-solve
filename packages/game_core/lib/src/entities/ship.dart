import 'entity_id.dart';
import 'grid.dart';
import 'model_validation.dart';

final class ShipCapacity {
  ShipCapacity({required this.gridSize, required this.maxWeight}) {
    requirePositiveFinite(maxWeight, 'maxWeight');
  }
  final GridSize gridSize;

  /// Same configured weight unit as cargo. Layer support rules are pending.
  final num maxWeight;
}

/// Base ship definition, without load acceptance, stacking or departure logic.
final class Ship {
  const Ship({required this.id, required this.capacity});
  final EntityId id;
  final ShipCapacity capacity;
}

/// Stable identity only. Three-point assignment and ID ordering belong to the
/// future authoritative engine/level schema, not standalone point construction.
final class LoadingPoint {
  const LoadingPoint({required this.id});
  final EntityId id;
}
