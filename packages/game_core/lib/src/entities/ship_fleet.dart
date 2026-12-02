import 'cargo_container.dart';
import 'entity_id.dart';
import 'model_validation.dart';
import 'ship.dart';
import 'ship_collection.dart';
import 'ship_queue.dart';

enum ShipLifecycle { queued, active, departed }

/// The only authority for lifecycle membership, never a second ship model.
final class ShipFleet {
  factory ShipFleet({
    required Iterable<LoadingPoint> loadingPoints,
    ShipQueue? queue,
    Iterable<Ship> departedShips = const [],
  }) {
    final points = immutableUniqueById(
      loadingPoints,
      (p) => p.id,
      'loadingPoints',
    ).toList();
    if (points.length != 3)
      throw ArgumentError('Exactly three fixed loading points are required.');
    points.sort((a, b) => a.id.value.compareTo(b.id.value));
    final waiting = queue ?? ShipQueue();
    final departed = immutableShips(departedShips);
    immutableShips([
      ...points.map((p) => p.ship).whereType<Ship>(),
      ...waiting.ships,
      ...departed,
    ]);
    return ShipFleet._(List.unmodifiable(points), waiting, departed);
  }
  const ShipFleet._(this.loadingPoints, this.queue, this.departedShips);
  final List<LoadingPoint> loadingPoints;
  final ShipQueue queue;
  final List<Ship> departedShips;
  List<Ship> get activeShips =>
      List.unmodifiable(loadingPoints.map((p) => p.ship).whereType<Ship>());
  LoadingPoint? pointById(EntityId id) =>
      loadingPoints.where((p) => p.id == id).firstOrNull;
  LoadingPoint? pointForShip(EntityId id) =>
      loadingPoints.where((p) => p.ship?.id == id).firstOrNull;
  ShipLifecycle? statusOf(EntityId id) {
    if (pointForShip(id) != null) return ShipLifecycle.active;
    if (queue.ships.any((s) => s.id == id)) return ShipLifecycle.queued;
    if (departedShips.any((s) => s.id == id)) return ShipLifecycle.departed;
    return null;
  }

  Ship? shipById(EntityId id) => [
    ...activeShips,
    ...queue.ships,
    ...departedShips,
  ].where((s) => s.id == id).firstOrNull;
  List<Ship> get knownShips =>
      List.unmodifiable([...activeShips, ...queue.ships, ...departedShips]);

  /// Fleet-wide identity/size checks supplement the single-ship validator.
  bool conflictsWith(CargoContainer cargo) => knownShips
      .expand((s) => s.loadedCargo)
      .any((c) => c.size.id == cargo.size.id && c.size != cargo.size);
  bool containsCargo(EntityId id) =>
      knownShips.any((s) => s.loadedCargo.any((c) => c.id == id));
}
