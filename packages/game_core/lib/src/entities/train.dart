import 'cargo_container.dart';
import 'entity_id.dart';
import 'grid.dart';
import 'model_validation.dart';

final class Wagon {
  Wagon({
    required this.id,
    required this.gridSize,
    Iterable<CargoContainer> cargo = const [],
  }) : cargo = immutableUniqueById(cargo, (item) => item.id, 'cargo');
  final EntityId id;
  final GridSize gridSize;

  /// Ownership only; accessibility and cargo placement are not implemented.
  final List<CargoContainer> cargo;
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
  }
  final EntityId id;
  final List<Wagon> wagons;
}
