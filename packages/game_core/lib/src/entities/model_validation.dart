import 'entity_id.dart';

void requirePositiveUnits(int value, String name) {
  if (value <= 0)
    throw ArgumentError.value(value, name, 'Must be positive capacity units.');
}

void requirePositiveFinite(num value, String name) {
  if (!value.isFinite || value <= 0)
    throw ArgumentError.value(value, name, 'Must be finite and positive.');
}

List<T> immutableUniqueById<T>(
  Iterable<T> source,
  EntityId Function(T) idOf,
  String name,
) {
  final snapshot = List<T>.unmodifiable(source);
  final seen = <EntityId>{};
  for (final item in snapshot) {
    final id = idOf(item);
    if (!seen.add(id))
      throw ArgumentError.value(id, name, 'Duplicate entity ID.');
  }
  return snapshot;
}
