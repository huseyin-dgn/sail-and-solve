import 'grid.dart';

/// World units, never device pixels. A footprint must fit one usable region.
final class ArenaRegion {
  const ArenaRegion({
    required this.column,
    required this.row,
    required this.width,
    required this.length,
  });
  final int column, row, width, length;
  bool contains(double x, double y, double w, double h) =>
      x >= column &&
      y >= row &&
      x + w <= column + width &&
      y + h <= row + length;
}

/// Explicit level metadata; dimensions are authored development data, not
/// production limits. Regions can describe a concave platform conservatively.
final class ArenaProfile {
  ArenaProfile({
    required this.size,
    required this.layerLimit,
    required this.difficultyKey,
    this.narrow = false,
    this.allowFullyCoveredCargo = false,
    Iterable<ArenaRegion>? usableRegions,
  }) : usableRegions = List.unmodifiable(
         usableRegions ??
             [
               ArenaRegion(
                 column: 0,
                 row: 0,
                 width: size.width,
                 length: size.height,
               ),
             ],
       ) {
    if (layerLimit <= 0 ||
        difficultyKey.isEmpty ||
        this.usableRegions.isEmpty) {
      throw ArgumentError('Invalid arena profile');
    }
    for (final r in this.usableRegions) {
      if (r.width <= 0 ||
          r.length <= 0 ||
          r.column < 0 ||
          r.row < 0 ||
          r.column + r.width > size.width ||
          r.row + r.length > size.height) {
        throw ArgumentError('Invalid usable arena region');
      }
    }
    for (var i = 0; i < this.usableRegions.length; i++) {
      for (var j = i + 1; j < this.usableRegions.length; j++) {
        final a = this.usableRegions[i], b = this.usableRegions[j];
        if (a.column < b.column + b.width &&
            b.column < a.column + a.width &&
            a.row < b.row + b.length &&
            b.row < a.row + a.length) {
          throw ArgumentError('Usable regions must not overlap');
        }
      }
    }
  }
  final GridSize size;
  final int layerLimit;
  final String difficultyKey;
  final bool narrow, allowFullyCoveredCargo;
  final List<ArenaRegion> usableRegions;
  int get usableArea => usableRegions.fold(0, (n, r) => n + r.width * r.length);
  bool contains(double x, double y, double width, double length) =>
      usableRegions.any((r) => r.contains(x, y, width, length));
}
