import 'cargo_container.dart';
import 'entity_id.dart';
import 'model_validation.dart';

final class TemporaryStorage {
  TemporaryStorage({
    required this.id,
    required this.capacity,
    Iterable<CargoContainer> cargo = const [],
  }) : cargo = immutableUniqueById(cargo, (item) => item.id, 'cargo') {
    requirePositiveFinite(capacity, 'capacity');
  }
  final EntityId id;

  /// Positive level-supplied amount. Its unit/consumption rule is not settled;
  /// comparing it to cargo count or volume would invent a gameplay rule.
  final num capacity;

  /// Snapshot order: bottom to top. No LIFO operations are provided in GC-01.
  final List<CargoContainer> cargo;
}
