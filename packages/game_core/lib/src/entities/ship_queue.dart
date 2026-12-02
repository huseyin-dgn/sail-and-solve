import 'entity_id.dart';
import 'ship.dart';
import 'ship_collection.dart';

/// Safe preview projection: no acceptance rules, clues or cargo properties.
final class ShipPreview {
  ShipPreview._(Ship ship)
    : id = ship.id,
      totalUnits = ship.totalCapacity,
      targetUnits = ship.capacity.targetUnits,
      maxWeight = ship.capacity.maxWeight;
  final EntityId id;
  final int totalUnits;
  final int targetUnits;
  final num maxWeight;
}

final class ShipQueueTake {
  const ShipQueueTake._(this.ship, this.remaining);
  final Ship? ship;
  final ShipQueue remaining;
}

final class ShipQueue {
  ShipQueue({Iterable<Ship> ships = const []}) : ships = immutableShips(ships);

  /// Domain data; presentation should use [preview] to avoid exposing rules.
  final List<Ship> ships;
  bool get isEmpty => ships.isEmpty;
  List<ShipPreview> get preview =>
      List.unmodifiable(ships.take(3).map(ShipPreview._));
  ShipQueueTake takeNext() => ships.isEmpty
      ? ShipQueueTake._(null, this)
      : ShipQueueTake._(ships.first, ShipQueue(ships: ships.skip(1)));
  ShipQueue appended(Iterable<Ship> next) =>
      ShipQueue(ships: [...ships, ...next]);
}
