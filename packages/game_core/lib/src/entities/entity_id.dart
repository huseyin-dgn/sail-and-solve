/// An externally supplied, opaque ID. The core never generates random IDs.
final class EntityId {
  EntityId(this.value) {
    if (value.isEmpty ||
        value.trim() != value ||
        RegExp(r'[\x00-\x1F\x7F]').hasMatch(value)) {
      throw ArgumentError.value(
        value,
        'value',
        'Use a nonblank ID without surrounding whitespace or control characters.',
      );
    }
  }
  final String value;
  @override
  bool operator ==(Object other) => other is EntityId && value == other.value;
  @override
  int get hashCode => value.hashCode;
  @override
  String toString() => value;
}
