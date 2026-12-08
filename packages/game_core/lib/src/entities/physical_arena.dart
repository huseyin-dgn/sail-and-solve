import 'arena_profile.dart';
import 'entity_id.dart';

/// Version-1 physical geometry foundation. Coordinates use an authored integer
/// lattice, independent of the legacy screen projection or cargo capacity.
/// Axis vectors encode exact orthogonal footprints, including diagonal ones.
/// No angle rounding, renderer coordinates or floating point tolerances enter
/// the validation. This is not yet the live TrainYard accessibility policy.
final class PhysicalPoint {
  const PhysicalPoint(this.x, this.y);
  final int x, y;

  PhysicalPoint operator +(PhysicalPoint b) => PhysicalPoint(x + b.x, y + b.y);
}

const _coordinateLimit = 100000;

bool _bounded(PhysicalPoint p) =>
    p.x.abs() <= _coordinateLimit && p.y.abs() <= _coordinateLimit;

int _cross(PhysicalPoint a, PhysicalPoint b) => a.x * b.y - a.y * b.x;
int _dot(PhysicalPoint a, PhysicalPoint b) => a.x * b.x + a.y * b.y;

final class PhysicalFootprint {
  PhysicalFootprint({
    required this.origin,
    required this.longAxis,
    required this.sideAxis,
  }) {
    if (!_bounded(origin) || !_bounded(longAxis) || !_bounded(sideAxis)) {
      throw ArgumentError('Physical coordinate budget exceeded');
    }
    if (_cross(longAxis, sideAxis) <= 0 || _dot(longAxis, sideAxis) != 0) {
      throw ArgumentError('Expected nonzero orthogonal counterclockwise axes');
    }
    vertices = List.unmodifiable([
      origin,
      origin + longAxis,
      origin + longAxis + sideAxis,
      origin + sideAxis,
    ]);
    if (!vertices.every(_bounded)) {
      throw ArgumentError('Physical vertex budget exceeded');
    }
  }

  final PhysicalPoint origin, longAxis, sideAxis;
  late final List<PhysicalPoint> vertices;
  int get area => _cross(longAxis, sideAxis);

  bool get _axisAligned => longAxis.x == 0 || longAxis.y == 0;
  late final (int, int) _xRange = _interval(const PhysicalPoint(1, 0));
  late final (int, int) _yRange = _interval(const PhysicalPoint(0, 1));

  (int, int) _interval(PhysicalPoint axis) {
    var low = _dot(vertices.first, axis), high = low;
    for (var i = 1; i < vertices.length; i++) {
      final value = _dot(vertices[i], axis);
      if (value < low) low = value;
      if (value > high) high = value;
    }
    return (low, high);
  }

  /// Exact separating-axis test. Edge and corner contact alone are legal.
  bool overlapsInterior(PhysicalFootprint other) {
    if (_xRange.$2 <= other._xRange.$1 ||
        other._xRange.$2 <= _xRange.$1 ||
        _yRange.$2 <= other._yRange.$1 ||
        other._yRange.$2 <= _yRange.$1) {
      return false;
    }
    // Orthogonal axis-aligned rectangles need only their two world intervals.
    if (_axisAligned && other._axisAligned) return true;
    for (final axis in [longAxis, sideAxis, other.longAxis, other.sideAxis]) {
      final (aMin, aMax) = _interval(axis);
      final (bMin, bMax) = other._interval(axis);
      if (aMax <= bMin || bMax <= aMin) return false;
    }
    return true;
  }

  bool _within(ArenaRegion region) => vertices.every(
    (p) =>
        p.x >= region.column &&
        p.y >= region.row &&
        p.x <= region.column + region.width &&
        p.y <= region.row + region.length,
  );
}

final class PhysicalCargoPlacement {
  const PhysicalCargoPlacement({
    required this.cargoId,
    required this.layer,
    required this.footprint,
    this.isMystery = false,
  });
  final EntityId cargoId;
  final int layer;
  final PhysicalFootprint footprint;
  final bool isMystery;
}

enum PhysicalArenaIssue {
  placementBudget,
  duplicateCargo,
  outsideArena,
  invalidLayer,
  sameLayerOverlap,
  unsupportedFootprint,
}

final class PhysicalArenaException extends ArgumentError {
  PhysicalArenaException(this.issue, {this.cargoId, this.otherId})
    : super(issue.name);
  final PhysicalArenaIssue issue;
  final EntityId? cargoId, otherId;
}

/// Immutable validation result. Upper footprints must be fully supported by
/// the union of non-overlapping footprints in the immediately lower layer.
/// The geometry budget is an implementation safety ceiling, not a level rule.
final class PhysicalArenaGeometry {
  factory PhysicalArenaGeometry({
    required ArenaProfile profile,
    required Iterable<PhysicalCargoPlacement> placements,
  }) {
    final items = placements.take(maximumPlacements + 1).toList();
    if (items.length > maximumPlacements) {
      throw PhysicalArenaException(PhysicalArenaIssue.placementBudget);
    }
    items.sort((a, b) => a.cargoId.value.compareTo(b.cargoId.value));
    final byId = <EntityId, PhysicalCargoPlacement>{};
    final layers = <int, List<PhysicalCargoPlacement>>{};
    for (final p in items) {
      if (byId.containsKey(p.cargoId)) {
        throw PhysicalArenaException(
          PhysicalArenaIssue.duplicateCargo,
          cargoId: p.cargoId,
        );
      }
      if (p.layer < 0 || p.layer >= profile.layerLimit) {
        throw PhysicalArenaException(
          PhysicalArenaIssue.invalidLayer,
          cargoId: p.cargoId,
        );
      }
      if (!profile.usableRegions.any(p.footprint._within)) {
        throw PhysicalArenaException(
          PhysicalArenaIssue.outsideArena,
          cargoId: p.cargoId,
        );
      }
      byId[p.cargoId] = p;
      layers.putIfAbsent(p.layer, () => []).add(p);
    }
    for (final layer in layers.values) {
      for (var i = 0; i < layer.length; i++) {
        for (var j = i + 1; j < layer.length; j++) {
          if (layer[i].footprint.overlapsInterior(layer[j].footprint)) {
            throw PhysicalArenaException(
              PhysicalArenaIssue.sameLayerOverlap,
              cargoId: layer[i].cargoId,
              otherId: layer[j].cargoId,
            );
          }
        }
      }
    }
    final supports = <EntityId, List<EntityId>>{};
    for (final p in items) {
      final ids = <EntityId>[];
      if (p.layer > 0) {
        var covered = _Rational.zero;
        for (final lower
            in layers[p.layer - 1] ?? const <PhysicalCargoPlacement>[]) {
          if (!p.footprint.overlapsInterior(lower.footprint)) continue;
          covered += _intersectionTwiceArea(p.footprint, lower.footprint);
          ids.add(lower.cargoId);
        }
        // Same-layer overlap has already been rejected, so summing exact
        // intersections cannot double-count any positive area.
        if (covered != _Rational.integer(p.footprint.area * 2)) {
          throw PhysicalArenaException(
            PhysicalArenaIssue.unsupportedFootprint,
            cargoId: p.cargoId,
          );
        }
      }
      supports[p.cargoId] = List.unmodifiable(ids);
    }
    return PhysicalArenaGeometry._(
      profile,
      Map.unmodifiable(byId),
      Map.unmodifiable(supports),
    );
  }

  const PhysicalArenaGeometry._(this.profile, this.placements, this.supports);
  static const version = 1;
  static const maximumPlacements = 512;
  final ArenaProfile profile;
  final Map<EntityId, PhysicalCargoPlacement> placements;
  final Map<EntityId, List<EntityId>> supports;
  bool get hasMystery => placements.values.any((p) => p.isMystery);

  /// Full top-down coverage by the next live layer. In a support-closed
  /// snapshot any higher coverage is supported through that layer; summing
  /// only same-layer intersections avoids counting overlapping layers twice.
  bool fullyCovered(EntityId id, Iterable<EntityId> liveOverhead) {
    final target = placements[id];
    if (target == null) return false;
    var covered = _Rational.zero;
    for (final aboveId in liveOverhead.toSet()) {
      final above = placements[aboveId];
      if (above == null || above.layer != target.layer + 1) continue;
      if (!target.footprint.overlapsInterior(above.footprint)) continue;
      covered += _intersectionTwiceArea(target.footprint, above.footprint);
    }
    return covered == _Rational.integer(target.footprint.area * 2);
  }
}

// Exact rational clipping (Sutherland-Hodgman) for convex rectangles. BigInt
// keeps intersection and union-area checks independent of VM/JS rounding.
final class _Rational {
  factory _Rational(BigInt n, BigInt d) {
    if (d == BigInt.zero) throw ArgumentError('Zero denominator');
    if (d.isNegative) {
      n = -n;
      d = -d;
    }
    final gcd = n.abs().gcd(d);
    return _Rational._(n ~/ gcd, d ~/ gcd);
  }
  const _Rational._(this.n, this.d);
  factory _Rational.integer(int n) => _Rational._(BigInt.from(n), BigInt.one);
  static final zero = _Rational.integer(0);
  final BigInt n, d;
  bool get isNegative => n.isNegative;
  _Rational operator +(_Rational b) => _Rational(n * b.d + b.n * d, d * b.d);
  _Rational operator -(_Rational b) => _Rational(n * b.d - b.n * d, d * b.d);
  _Rational operator *(_Rational b) => _Rational(n * b.n, d * b.d);
  _Rational operator /(_Rational b) => _Rational(n * b.d, d * b.n);
  @override
  bool operator ==(Object other) =>
      other is _Rational && n == other.n && d == other.d;
  @override
  int get hashCode => Object.hash(n, d);
}

final class _RPoint {
  _RPoint(this.x, this.y);
  factory _RPoint.integer(PhysicalPoint p) =>
      _RPoint(_Rational.integer(p.x), _Rational.integer(p.y));
  final _Rational x, y;
  _RPoint operator +(_RPoint b) => _RPoint(x + b.x, y + b.y);
  _RPoint operator -(_RPoint b) => _RPoint(x - b.x, y - b.y);
  _RPoint scaled(_Rational t) => _RPoint(x * t, y * t);
}

_Rational _rCross(_RPoint a, _RPoint b) => a.x * b.y - a.y * b.x;

_Rational _intersectionTwiceArea(PhysicalFootprint a, PhysicalFootprint b) {
  if (a._axisAligned && b._axisAligned) {
    int overlap((int, int) x, (int, int) y) {
      final low = x.$1 > y.$1 ? x.$1 : y.$1;
      final high = x.$2 < y.$2 ? x.$2 : y.$2;
      return high > low ? high - low : 0;
    }

    // Coordinate bounds keep this integer product exact on VM and JS.
    return _Rational.integer(
      2 * overlap(a._xRange, b._xRange) * overlap(a._yRange, b._yRange),
    );
  }
  // Arbitrarily rotated footprints still use the original exact rational clip.
  var polygon = a.vertices.map(_RPoint.integer).toList();
  final clip = b.vertices.map(_RPoint.integer).toList();
  for (var i = 0; i < clip.length; i++) {
    if (polygon.isEmpty) return _Rational.zero;
    final origin = clip[i];
    final edge = clip[(i + 1) % clip.length] - origin;
    final next = <_RPoint>[];
    var previous = polygon.last;
    var previousDistance = _rCross(edge, previous - origin);
    for (final current in polygon) {
      final distance = _rCross(edge, current - origin);
      if (previousDistance.isNegative != distance.isNegative) {
        final t = previousDistance / (previousDistance - distance);
        next.add(previous + (current - previous).scaled(t));
      }
      if (!distance.isNegative) next.add(current);
      previous = current;
      previousDistance = distance;
    }
    polygon = next;
  }
  var twiceArea = _Rational.zero;
  for (var i = 0; i < polygon.length; i++) {
    twiceArea += _rCross(polygon[i], polygon[(i + 1) % polygon.length]);
  }
  return twiceArea;
}
