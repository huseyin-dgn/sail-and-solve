import 'entity_id.dart';
import 'model_validation.dart';

/// Level-authored size, unrelated to visual grid bounds or player rotation.
final class CargoSize {
  CargoSize({
    required this.id,
    required this.capacityUnits,
    required this.weight,
  }) {
    requirePositiveUnits(capacityUnits, 'capacityUnits');
    requirePositiveFinite(weight, 'weight');
  }
  final EntityId id;
  final int capacityUnits;
  final num weight;
  @override
  bool operator ==(Object other) =>
      other is CargoSize &&
      id == other.id &&
      capacityUnits == other.capacityUnits &&
      weight == other.weight;
  @override
  int get hashCode => Object.hash(id, capacityUnits, weight);
}

/// Prepared semantic/feature IDs, not a matching engine or translated text.
final class CargoProperties {
  CargoProperties({
    this.colorId,
    this.categoryId,
    this.wordId,
    Iterable<EntityId> featureIds = const [],
  }) : featureIds = Set.unmodifiable(
         immutableUniqueById(featureIds, (id) => id, 'featureIds'),
       );
  final EntityId? colorId;
  final EntityId? categoryId;
  final EntityId? wordId;
  final Set<EntityId> featureIds;
  @override
  bool operator ==(Object other) =>
      other is CargoProperties &&
      colorId == other.colorId &&
      categoryId == other.categoryId &&
      wordId == other.wordId &&
      featureIds.length == other.featureIds.length &&
      featureIds.containsAll(other.featureIds);
  @override
  int get hashCode => Object.hash(
    colorId,
    categoryId,
    wordId,
    Object.hashAllUnordered(featureIds),
  );
}

final class CargoContainer {
  const CargoContainer({
    required this.id,
    required this.size,
    required this.properties,
    this.sourceWagonId,
  });
  final EntityId id;
  final CargoSize size;
  final CargoProperties properties;

  /// Original source identity; future transfers must preserve it.
  final EntityId? sourceWagonId;
  int get capacityUnits => size.capacityUnits;
  num get weight => size.weight;
}
