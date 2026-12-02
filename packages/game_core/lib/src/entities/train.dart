import 'cargo_collection.dart';
import 'cargo_container.dart';
import 'entity_id.dart';
import 'grid.dart';
import 'model_validation.dart';

final class Wagon {
  Wagon({
    required this.id,
    this.gridSize,
    Iterable<CargoContainer> cargo = const [],
    Iterable<WagonCargoAccess> access = const [],
  }) : cargo = immutableCargo(cargo),
       access = immutableUniqueById(access, (item) => item.cargoId, 'access') {
    final ids = this.cargo.map((item) => item.id).toSet();
    for (final entry in this.access) {
      if (!ids.contains(entry.cargoId) ||
          entry.blockedBy.any((id) => !ids.contains(id))) {
        throw ArgumentError('Access metadata references unknown wagon cargo.');
      }
    }
  }
  final EntityId id;
  final GridSize? gridSize;

  /// Ownership only; accessibility and cargo placement are not implemented.
  final List<CargoContainer> cargo;

  /// Initial declarations only; no accessibility resolver or automatic reveal.
  final List<WagonCargoAccess> access;
}

final class Train {
  Train({required this.id, Iterable<Wagon> wagons = const []})
    : wagons = immutableUniqueById(wagons, (item) => item.id, 'wagons') {
    final cargoIds = <EntityId>{};
    for (final wagon in this.wagons) {
      for (final item in wagon.cargo) {
        if (!cargoIds.add(item.id))
          throw ArgumentError.value(
            item.id,
            'wagons',
            'Cargo appears in multiple wagons.',
          );
      }
    }
    requireConsistentSizes(this.wagons.expand((wagon) => wagon.cargo));
  }
  final EntityId id;
  final List<Wagon> wagons;
}

final class WagonCargoAccess {
  WagonCargoAccess({
    required this.cargoId,
    required this.isVisible,
    Iterable<EntityId> blockedBy = const [],
  }) : blockedBy = Set.unmodifiable(
         immutableUniqueById(blockedBy, (id) => id, 'blockedBy'),
       ) {
    if (this.blockedBy.contains(cargoId))
      throw ArgumentError('Cargo cannot block itself.');
  }
  final EntityId cargoId;
  final bool isVisible;
  final Set<EntityId> blockedBy;
}
