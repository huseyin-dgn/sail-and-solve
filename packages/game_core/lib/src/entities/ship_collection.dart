import 'cargo_collection.dart';
import 'entity_id.dart';
import 'model_validation.dart';
import 'ship.dart';

/// Shared structural check across waiting, active and departed ship snapshots.
List<Ship> immutableShips(Iterable<Ship> ships) {
  final snapshot = immutableUniqueById(ships, (s) => s.id, 'ships');
  final cargoIds = <EntityId>{};
  for (final ship in snapshot) {
    for (final item in ship.loadedCargo) {
      if (!cargoIds.add(item.id))
        throw ArgumentError('Cargo identity occurs on multiple ships.');
    }
  }
  requireConsistentSizes(snapshot.expand((s) => s.loadedCargo));
  return snapshot;
}
