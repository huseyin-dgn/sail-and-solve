import 'package:game_core/game_core.dart';

enum ArenaLayoutIssue {
  duplicateCargo,
  inventoryMismatch,
  metadataMismatch,
  outsideArena,
  invalidHeight,
  occlusionOrder,
  unrelatedOverlap,
  missingPhysicalOverlap,
  fullyCoveredCargo,
}

final class ArenaLayoutException extends ArgumentError {
  ArenaLayoutException(this.issue) : super(issue.name);
  final ArenaLayoutIssue issue;
}

/// Authored visual dimensions, independent of capacity units and weight.
final class ArenaPlacement {
  ArenaPlacement({
    required this.cargoId,
    required this.anchor,
    required this.layer,
    required this.footprint,
    required this.visualHeight,
    required this.rotation,
    required this.drawOrder,
  }) : physicalFootprint = null {
    if (layer < 0 || visualHeight <= 0)
      throw ArenaLayoutException(ArenaLayoutIssue.invalidHeight);
  }

  /// Exact top-down projection for the physical development view. The bounds
  /// are widget layout only; the four vertices govern painting and hit tests.
  factory ArenaPlacement.fromPhysical(PhysicalCargoPlacement placement) {
    final vertices = placement.footprint.vertices;
    final xs = vertices.map((p) => p.x).toList()..sort();
    final ys = vertices.map((p) => p.y).toList()..sort();
    return ArenaPlacement._physical(
      cargoId: placement.cargoId,
      anchor: GridPosition(column: xs.first, row: ys.first),
      layer: placement.layer,
      footprint: GridSize(
        width: xs.last - xs.first,
        height: ys.last - ys.first,
      ),
      physicalFootprint: placement.footprint,
    );
  }

  ArenaPlacement._physical({
    required this.cargoId,
    required this.anchor,
    required this.layer,
    required this.footprint,
    required this.physicalFootprint,
  }) : visualHeight = 0,
       rotation = CargoRotation.degrees0,
       drawOrder = layer;

  final EntityId cargoId;
  final GridPosition anchor;
  final int layer;
  final GridSize footprint;
  final int visualHeight;
  final CargoRotation rotation;
  final int drawOrder;
  final PhysicalFootprint? physicalFootprint;
  double get x => anchor.column.toDouble();
  double get y => physicalFootprint == null
      ? anchor.row - layer * 6.0
      : anchor.row.toDouble();
  double get width =>
      (rotation.swapsAxes ? footprint.height : footprint.width).toDouble();
  double get height =>
      (rotation.swapsAxes ? footprint.width : footprint.height) +
      visualHeight.toDouble();
  /// Presentation-only elevation. Core footprint, support and access remain
  /// unchanged. All roof anchors (paint, hit tests and flights) use this value.
  static const double physicalLayerRise = 1.5;
  double get roofY => physicalFootprint == null
      ? y
      : y - (layer * physicalLayerRise).clamp(0.0, y).toDouble();

  bool overlaps(ArenaPlacement other) =>
      x < other.x + other.width &&
      other.x < x + width &&
      y < other.y + other.height &&
      other.y < y + height;
}

/// Pure visual metadata. Ownership and blocking remain exclusively in Core.
/// Conservative bounds validation forbids occlusion without an authored dependency.
final class ArenaLayout {
  /// The Core geometry has already validated support, overlap and bounds.
  /// Never run the legacy rectangle/DAG validator on diagonal physical cargo.
  factory ArenaLayout.fromPhysical(GameConfiguration configuration) {
    final geometry = configuration.initialTransfer.yard.physicalIndex?.geometry;
    if (geometry == null) {
      throw ArenaLayoutException(ArenaLayoutIssue.metadataMismatch);
    }
    return ArenaLayout._physical(
      geometry.profile.size,
      geometry.placements.values.map(ArenaPlacement.fromPhysical),
    );
  }

  /// Close empty aisles only. Every connected span moves as a unit, including
  /// hidden supports. Always use the complete manifest, never just live cargo.
  ArenaLayout forQuay(ArenaProfile? profile) {
    if (profile == null ||
        placements.isEmpty ||
        placements.any((p) => p.physicalFootprint == null))
      return this;
    final result = <ArenaPlacement>[];
    for (final region in profile.usableRegions) {
      final group = placements
          .where((p) => region.contains(p.x, p.y, p.width, p.height))
          .toList();
      if (group.isEmpty) continue;
      // A row boundary must cut through empty space all the way across the
      // quay. Inside a row, find equivalent vertical cuts for whole stacks.
      final rows = <List<ArenaPlacement>>[];
      group.sort((a, b) => a.y.compareTo(b.y));
      var bottom = region.row;
      for (final p in group) {
        if (rows.isEmpty || p.anchor.row >= bottom) rows.add([]);
        rows.last.add(p);
        final end = p.anchor.row + p.footprint.height;
        if (end > bottom) bottom = end;
      }
      final offsets = <EntityId, int>{}, columns = <EntityId, int>{};
      final widths = <int>[];
      var widest = 0;
      for (final row in rows) {
        row.sort((a, b) => a.x.compareTo(b.x));
        final left = row.first.anchor.column;
        var right = left, shift = 0, column = 0;
        for (final p in row) {
          final gap = p.anchor.column - right;
          if (gap > 0) column++;
          if (gap > 4) shift += gap - 4;
          offsets[p.cargoId] = p.anchor.column - left - shift;
          columns[p.cargoId] = column;
          final end = p.anchor.column + p.footprint.width;
          if (end > right) right = end;
        }
        final width = right - left - shift;
        widths.add(width);
        if (width > widest) widest = width;
      }
      final start = region.column + (region.width - widest) ~/ 2;
      var y = group.first.anchor.row;
      for (var i = 0; i < rows.length; i++) {
        final row = rows[i];
        final first = row
            .map((p) => p.anchor.row)
            .reduce((a, b) => a < b ? a : b);
        final last = row
            .map((p) => p.anchor.row + p.footprint.height)
            .reduce((a, b) => a > b ? a : b);
        final next = i + 1 == rows.length
            ? region.row + region.length
            : rows[i + 1]
                  .map((p) => p.anchor.row)
                  .reduce((a, b) => a < b ? a : b);
        final gap = next - last;
        final stagger = rows.length == 1
            ? gap.clamp(0, 7)
            : (gap - 2).clamp(0, 2);
        for (final p in row) {
          final f = p.physicalFootprint!;
          final x = start + (widest - widths[i]) ~/ 2 + offsets[p.cargoId]!;
          final drop = columns[p.cargoId]!.isOdd ? stagger : 0;
          result.add(
            ArenaPlacement.fromPhysical(
              PhysicalCargoPlacement(
                cargoId: p.cargoId,
                layer: p.layer,
                footprint: PhysicalFootprint(
                  origin:
                      f.origin +
                      PhysicalPoint(x - p.anchor.column, y - first + drop),
                  longAxis: f.longAxis,
                  sideAxis: f.sideAxis,
                ),
              ),
            ),
          );
        }
        y += last - first + gap.clamp(0, 5);
      }
    }
    return result.length == placements.length
        ? ArenaLayout._physical(size, result)
        : this;
  }

  ArenaLayout._physical(this.size, Iterable<ArenaPlacement> items)
    : placements = List.unmodifiable(items) {
    byId = Map.unmodifiable({for (final p in placements) p.cargoId: p});
    backToFront = List.unmodifiable(
      [...placements]..sort((a, b) {
        final order = a.layer.compareTo(b.layer);
        return order != 0 ? order : a.cargoId.value.compareTo(b.cargoId.value);
      }),
    );
  }

  ArenaLayout({
    required this.size,
    required Iterable<ArenaPlacement> placements,
    required GameConfiguration configuration,
  }) : placements = List.unmodifiable(placements) {
    final profile = configuration.arenaProfile;
    if (profile != null && (profile.size != size)) {
      throw ArenaLayoutException(ArenaLayoutIssue.outsideArena);
    }
    final map = <EntityId, ArenaPlacement>{};
    for (final p in this.placements) {
      if (map.containsKey(p.cargoId))
        throw ArenaLayoutException(ArenaLayoutIssue.duplicateCargo);
      map[p.cargoId] = p;
      if (profile != null && !profile.contains(p.x, p.y, p.width, p.height)) {
        throw ArenaLayoutException(ArenaLayoutIssue.outsideArena);
      }
      if (p.x < 0 ||
          p.y < 0 ||
          p.x + p.width > size.width ||
          p.y + p.height > size.height)
        throw ArenaLayoutException(ArenaLayoutIssue.outsideArena);
    }
    final access = <EntityId, WagonCargoAccess>{};
    for (final t in configuration.initialTransfer.yard.trains) {
      for (final w in t.wagons) {
        for (final a in w.access) {
          access[a.cargoId] = a;
        }
      }
    }
    if (map.length != access.length ||
        !map.keys.toSet().containsAll(access.keys))
      throw ArenaLayoutException(ArenaLayoutIssue.inventoryMismatch);
    final yard = configuration.initialTransfer.yard;
    final blockers = {
      for (final id in access.keys)
        id: <EntityId>{
          ...access[id]!.blockedBy,
          for (final edge in yard.blockers)
            if (edge.cargoId == id &&
                yard.sourceOf(edge.blockerId)?.cargo != null)
              edge.blockerId,
        }.toList(),
    };
    for (final edge in yard.blockers) {
      if (yard.sourceOf(edge.cargoId)?.cargo == null ||
          yard.sourceOf(edge.blockerId)?.cargo == null)
        continue;
      final lower = map[edge.cargoId]!, upper = map[edge.blockerId]!;
      if (!lower.overlaps(upper)) {
        throw ArenaLayoutException(ArenaLayoutIssue.missingPhysicalOverlap);
      }
    }
    for (final p in this.placements) {
      final a = access[p.cargoId]!;
      if (a.position != p.anchor || a.layer != p.layer)
        throw ArenaLayoutException(ArenaLayoutIssue.metadataMismatch);
      if (profile != null && p.layer >= profile.layerLimit) {
        throw ArenaLayoutException(ArenaLayoutIssue.invalidHeight);
      }
      for (final blocker in blockers[p.cargoId]!) {
        if (map[blocker]!.drawOrder <= p.drawOrder)
          throw ArenaLayoutException(ArenaLayoutIssue.occlusionOrder);
      }
    }
    final ancestors = <EntityId, Set<EntityId>>{};
    bool dependsOn(EntityId id, EntityId blocker) => ancestors
        .putIfAbsent(id, () {
          final pending = [...blockers[id]!];
          final seen = <EntityId>{};
          while (pending.isNotEmpty) {
            final next = pending.removeLast();
            if (seen.add(next)) pending.addAll(blockers[next]!);
          }
          return seen;
        })
        .contains(blocker);

    if (profile != null && !profile.allowFullyCoveredCargo) {
      for (final p in this.placements) {
        final upper = this.placements
            .where(
              (b) =>
                  b.layer > p.layer &&
                  p.overlaps(b) &&
                  dependsOn(p.cargoId, b.cargoId),
            )
            .toList();
        if (_fullyCovered(p, upper)) {
          throw ArenaLayoutException(ArenaLayoutIssue.fullyCoveredCargo);
        }
      }
    }
    for (var i = 0; i < this.placements.length; i++) {
      for (var j = i + 1; j < this.placements.length; j++) {
        final a = this.placements[i], b = this.placements[j];
        if (a.overlaps(b) &&
            !dependsOn(a.cargoId, b.cargoId) &&
            !dependsOn(b.cargoId, a.cargoId))
          throw ArenaLayoutException(ArenaLayoutIssue.unrelatedOverlap);
      }
    }
    byId = Map.unmodifiable(map);
    backToFront = List.unmodifiable(
      [...this.placements]..sort((a, b) {
        final order = a.drawOrder.compareTo(b.drawOrder);
        return order != 0 ? order : a.cargoId.value.compareTo(b.cargoId.value);
      }),
    );
  }
  final GridSize size;
  final List<ArenaPlacement> placements;
  late final Map<EntityId, ArenaPlacement> byId;
  late final List<ArenaPlacement> backToFront;
}

/// Conservative rectangle-union coverage, independent of sprite alpha.
bool _fullyCovered(ArenaPlacement p, List<ArenaPlacement> upper) {
  final xs = <double>{p.x, p.x + p.width};
  for (final b in upper) {
    xs.add(b.x.clamp(p.x, p.x + p.width));
    xs.add((b.x + b.width).clamp(p.x, p.x + p.width));
  }
  final sorted = xs.toList()..sort();
  for (var i = 0; i + 1 < sorted.length; i++) {
    final x = (sorted[i] + sorted[i + 1]) / 2;
    final intervals = upper.where((b) => b.x <= x && x < b.x + b.width).toList()
      ..sort((a, b) => a.y.compareTo(b.y));
    var coveredTo = p.y;
    for (final b in intervals) {
      if (b.y > coveredTo) break;
      if (b.y + b.height > coveredTo) coveredTo = b.y + b.height;
    }
    if (coveredTo < p.y + p.height) return false;
  }
  return true;
}
