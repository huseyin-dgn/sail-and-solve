import 'entity_id.dart';
import 'physical_arena.dart';

/// Immutable obstruction view for one currently present cargo. Side names are
/// relative to its authored footprint, never to the camera or a chosen exit.
final class PhysicalAccessView {
  PhysicalAccessView._(
    Iterable<EntityId> overhead,
    Iterable<EntityId> negativeSide,
    Iterable<EntityId> positiveSide,
  ) : overhead = List.unmodifiable(overhead),
      negativeSide = List.unmodifiable(negativeSide),
      positiveSide = List.unmodifiable(positiveSide);

  final List<EntityId> overhead, negativeSide, positiveSide;

  bool get hasClearSide => negativeSide.isEmpty || positiveSide.isEmpty;
  bool get isAccessible => overhead.isEmpty && hasClearSide;

  /// Geometry predicate only; GP-03 owns mystery masking/reveal persistence.
  bool get allClear =>
      overhead.isEmpty && negativeSide.isEmpty && positiveSide.isEmpty;
}

/// Immutable geometry-derived index. No inventory ownership, commands,
/// reservations, reveal state, or mutation. Build once for a validated layout;
/// evaluate the authoritative set of live placements after committed changes.
/// Unlike a DAG, same-layer side relations may be reciprocal.
final class PhysicalObstructionIndex {
  factory PhysicalObstructionIndex(PhysicalArenaGeometry geometry) {
    final relations = <EntityId, PhysicalAccessView>{};
    final items = geometry.placements.values;
    for (final p in items) {
      final above = <EntityId>[],
          negative = <EntityId>[],
          positive = <EntityId>[];
      for (final other in items) {
        if (p.cargoId == other.cargoId) continue;
        if (other.layer > p.layer) {
          if (p.footprint.overlapsInterior(other.footprint)) {
            above.add(other.cargoId);
          }
        } else if (other.layer == p.layer) {
          if (_sideBandOverlaps(p.footprint, other.footprint, -1)) {
            negative.add(other.cargoId);
          }
          if (_sideBandOverlaps(p.footprint, other.footprint, 1)) {
            positive.add(other.cargoId);
          }
        }
      }
      // Geometry placements are sorted by identity; preserve that ordering.
      relations[p.cargoId] = PhysicalAccessView._(above, negative, positive);
    }
    return PhysicalObstructionIndex._(geometry, Map.unmodifiable(relations));
  }

  const PhysicalObstructionIndex._(this.geometry, this._relations);
  static const policyVersion = 1;
  final PhysicalArenaGeometry geometry;
  final Map<EntityId, PhysicalAccessView> _relations;
  static const mysteryPolicyVersion = 2;
  int get layoutPolicyVersion =>
      geometry.hasMystery ? mysteryPolicyVersion : policyVersion;

  /// Evaluate a support-closed subset of the validated layout. A missing
  /// support, duplicate or unknown ID is inconsistent input, not free access.
  /// This is a query: calling it does not remove anything from the game.
  Map<EntityId, PhysicalAccessView> snapshot(Iterable<EntityId> liveCargoIds) {
    final live = <EntityId>{};
    for (final id in liveCargoIds) {
      if (!_relations.containsKey(id) || !live.add(id)) {
        throw ArgumentError('Unknown or duplicate live physical cargo: $id');
      }
    }
    for (final id in live) {
      if (!live.containsAll(geometry.supports[id]!)) {
        throw ArgumentError('Live physical cargo has a missing support: $id');
      }
    }
    return Map.unmodifiable({
      for (final entry in _relations.entries)
        if (live.contains(entry.key))
          entry.key: PhysicalAccessView._(
            entry.value.overhead.where(live.contains),
            entry.value.negativeSide.where(live.contains),
            entry.value.positiveSide.where(live.contains),
          ),
    });
  }
}

int _projection(PhysicalPoint p, PhysicalPoint axis) =>
    p.x * axis.x + p.y * axis.y;

(int, int) _interval(PhysicalFootprint p, PhysicalPoint axis) {
  var low = _projection(p.vertices.first, axis), high = low;
  for (final vertex in p.vertices.skip(1)) {
    final value = _projection(vertex, axis);
    if (value < low) low = value;
    if (value > high) high = value;
  }
  return (low, high);
}

/// Policy v1: each lateral clearance band is a copy of the target footprint
/// translated one full side-axis vector in that direction. Positive interior
/// intersection with a same-layer cargo obstructs the band. Boundary-only
/// contact does not. The band may extend outside the arena (no wall rule).
/// Translation in projection space avoids constructing out-of-bounds physical
/// footprints. All products and sums stay within the exact JS integer range
/// under the existing geometry coordinate bounds.
bool _sideBandOverlaps(
  PhysicalFootprint target,
  PhysicalFootprint other,
  int sign,
) {
  for (final axis in [
    target.longAxis,
    target.sideAxis,
    other.longAxis,
    other.sideAxis,
  ]) {
    final (aMin, aMax) = _interval(target, axis);
    final (bMin, bMax) = _interval(other, axis);
    final offset = sign * _projection(target.sideAxis, axis);
    if (aMax + offset <= bMin || bMax <= aMin + offset) return false;
  }
  return true;
}
