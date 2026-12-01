import 'entity_id.dart';
import 'grid.dart';
import 'model_validation.dart';

/// Logical IDs, independent of display colors, translations or matching rules.
/// Word relations and other feature schemas are not defined in GC-01.
final class CargoProperties {
  const CargoProperties({this.colorId, this.categoryId});

  /// Presence requirements belong to future level/matching validation.
  /// Missing data is not silently replaced by a made-up property ID.
  final EntityId? colorId;
  final EntityId? categoryId;
  @override
  bool operator ==(Object other) =>
      other is CargoProperties &&
      colorId == other.colorId &&
      categoryId == other.categoryId;
  @override
  int get hashCode => Object.hash(colorId, categoryId);
}

final class CargoContainer {
  CargoContainer({
    required this.id,
    required this.size,
    required this.properties,
    required this.weight,
    this.rotation = CargoRotation.degrees0,
  }) {
    requirePositiveFinite(weight, 'weight');
  }
  final EntityId id;
  final GridSize size;
  final CargoProperties properties;

  /// Supplied by validated level data. No size-to-weight formula is assumed.
  final num weight;

  /// [size] retains its base dimensions; orientation does not mutate them.
  final CargoRotation rotation;
}
