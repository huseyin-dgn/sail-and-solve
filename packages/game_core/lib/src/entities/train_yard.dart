import 'cargo_collection.dart';
import 'cargo_container.dart';
import 'entity_id.dart';
import 'model_validation.dart';
import 'train.dart';

/// Derived ownership view, never an independent mutable location registry.
final class CargoSource {
  const CargoSource({
    required this.train,
    required this.wagon,
    required this.wagonIndex,
    required this.cargoId,
    this.cargo,
  });
  final Train train;
  final Wagon wagon;
  final int wagonIndex;
  final EntityId cargoId;
  final CargoContainer? cargo;
  bool get isRemoved => cargo == null;
}

final class TrainYard {
  TrainYard({Iterable<Train> trains = const []})
    : trains = immutableUniqueById(trains, (t) => t.id, 'trains') {
    final wagons = <EntityId>{};
    final cargo = <EntityId>{};
    for (final train in this.trains) {
      for (final wagon in train.wagons) {
        if (!wagons.add(wagon.id))
          throw ArgumentError('Wagon belongs to multiple trains.');
        for (final id in [
          ...wagon.cargo.map((item) => item.id),
          ...wagon.removedCargoIds,
        ]) {
          if (!cargo.add(id))
            throw ArgumentError(
              'Cargo identity belongs to multiple wagons or trains.',
            );
        }
      }
    }
    requireConsistentSizes(
      this.trains.expand((t) => t.wagons).expand((w) => w.cargo),
    );
  }
  final List<Train> trains;
  List<Train> get activeTrains =>
      List.unmodifiable(trains.where((t) => t.activeWagons.isNotEmpty));
  Train? trainById(EntityId id) => trains.where((t) => t.id == id).firstOrNull;
  int get remainingCargoCount =>
      trains.fold(0, (total, t) => total + t.remainingCargoCount);
  int get remainingCapacityUnits =>
      totalCargoUnits(trains.expand((t) => t.wagons).expand((w) => w.cargo));
  int get activeCargoCount => trains
      .expand((t) => t.activeWagons)
      .fold(0, (total, w) => total + w.remainingCargoCount);

  CargoSource? sourceOf(EntityId id) {
    for (final train in trains) {
      for (var i = 0; i < train.wagons.length; i++) {
        final wagon = train.wagons[i];
        final cargo = wagon.cargo.where((item) => item.id == id).firstOrNull;
        if (cargo != null || wagon.removedCargoIds.contains(id))
          return CargoSource(
            train: train,
            wagon: wagon,
            wagonIndex: i,
            cargoId: id,
            cargo: cargo,
          );
      }
    }
    return null;
  }

  TrainYard replacing(Train train) {
    final previous = trainById(train.id);
    if (previous == null) throw ArgumentError('Unknown train identity.');
    if (identical(previous, train)) return this;
    return TrainYard(trains: trains.map((t) => t.id == train.id ? train : t));
  }
}
