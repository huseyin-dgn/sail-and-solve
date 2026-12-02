/// Optional scene/wagon geometry only. Never a player-controlled ship action.
enum CargoRotation {
  degrees0,
  degrees90,
  degrees180,
  degrees270;

  bool get swapsAxes => this == degrees90 || this == degrees270;
}

/// Auxiliary grid bounds, not cargo capacity or a ship fullness calculation.
final class GridSize {
  GridSize({required this.width, required this.height}) {
    if (width <= 0)
      throw ArgumentError.value(width, 'width', 'Must be positive.');
    if (height <= 0)
      throw ArgumentError.value(height, 'height', 'Must be positive.');
  }
  final int width;
  final int height;
  GridSize rotated(CargoRotation rotation) =>
      rotation.swapsAxes ? GridSize(width: height, height: width) : this;
  @override
  bool operator ==(Object other) =>
      other is GridSize && width == other.width && height == other.height;
  @override
  int get hashCode => Object.hash(width, height);
}

/// Zero-based local coordinates: columns rightward, rows downward.
/// Bounds against a particular grid are deferred to later placement validation.
final class GridPosition {
  GridPosition({required this.column, required this.row}) {
    if (column < 0)
      throw ArgumentError.value(column, 'column', 'Cannot be negative.');
    if (row < 0) throw ArgumentError.value(row, 'row', 'Cannot be negative.');
  }
  final int column;
  final int row;
  @override
  bool operator ==(Object other) =>
      other is GridPosition && column == other.column && row == other.row;
  @override
  int get hashCode => Object.hash(column, row);
}
