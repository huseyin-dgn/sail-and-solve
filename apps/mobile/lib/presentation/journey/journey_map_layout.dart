import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'journey_geography.dart';

/// Screen-space annotation layout. Geographic anchors never move: only their
/// numbered callouts do. Every visible location keeps its own catalog number.
final class JourneyMapAnnotations {
  JourneyMapAnnotations({
    required this.viewport,
    required this.points,
    required this.compact,
    required this.selectedId,
    required this.routes,
  }) {
    final visible =
        points.entries.where((e) => safeArea.contains(e.value)).toList()
          ..sort((a, b) => a.key.displayOrder.compareTo(b.key.displayOrder));
    for (final entry in visible) {
      final radius = diameter / 2;
      final candidates = <Offset>[entry.value];
      // Search local rings first, keeping leaders short and consistent.
      for (var ring = 1; ring <= 7; ring++) {
        for (var angle = 0; angle < 12; angle++) {
          final theta = angle * math.pi / 6 - math.pi / 2;
          candidates.add(
            entry.value +
                Offset(math.cos(theta), math.sin(theta)) * (ring * 12),
          );
        }
      }
      Offset? chosen;
      for (final center in candidates) {
        final rect = Rect.fromCircle(center: center, radius: radius + 2);
        if (!_inside(rect) || _reservedOverlaps(rect)) continue;
        if (badges.values.any((p) => (p - center).distance < diameter + 3)) {
          continue;
        }
        if (visible.any(
          (other) =>
              other.key != entry.key &&
              (other.value - center).distance < radius + 3,
        ))
          continue;
        chosen = center;
        break;
      }
      // A very narrow/resized window still exposes every visible number.
      if (chosen == null) {
        final slots = <Offset>[];
        for (
          double y = radius + 5;
          y < viewport.height - radius - 4;
          y += diameter + 4
        ) {
          for (
            double x = radius + 5;
            x < viewport.width - radius - 4;
            x += diameter + 4
          ) {
            slots.add(Offset(x, y));
          }
        }
        slots.sort(
          (a, b) => (a - entry.value).distanceSquared.compareTo(
            (b - entry.value).distanceSquared,
          ),
        );
        chosen = slots
            .where(
              (p) =>
                  !_reservedOverlaps(
                    Rect.fromCircle(center: p, radius: radius + 2),
                  ) &&
                  !badges.values.any((v) => (v - p).distance < diameter + 3),
            )
            .firstOrNull;
      }
      if (chosen != null) badges[entry.key] = chosen;
    }
  }

  final Size viewport;
  final Map<JourneyLocation, Offset> points;
  final bool compact;
  final String selectedId;
  final List<(Offset, Offset)> routes;
  final badges = <JourneyLocation, Offset>{};
  final labels = <JourneyLocation, Rect>{};
  double get diameter => compact ? 18 : 20;
  Rect get safeArea => (Offset.zero & viewport).deflate(3);
  Rect get reserved => Rect.fromLTWH(viewport.width - 88, 0, 88, 46);
  bool _reservedOverlaps(Rect rect) =>
      reserved.overlaps(rect) ||
      const Rect.fromLTWH(0, 0, 44, 46).overlaps(rect);
  bool _inside(Rect rect) =>
      safeArea.contains(rect.topLeft) && safeArea.contains(rect.bottomRight);

  /// Solve labels together, retaining real geographic anchors and preferring
  /// names above their numbers. If no triple fits, try below as well.
  /// At extreme zoom/text scales fewer safe labels may fit.
  void addOverviewLabels(
    Map<JourneyLocation, Size> sizes, {
    bool allowBelow = false,
  }) {
    final options = <JourneyLocation, List<Rect>>{};
    for (final entry in sizes.entries) {
      final anchor = badges[entry.key];
      if (anchor == null) continue;
      final size = entry.value;
      final candidates = <Rect>[];
      for (final below in [false, if (allowBelow) true]) {
        for (final extra in [0.0, 8.0, 18.0, 30.0, 45.0, 60.0, 80.0, 100.0]) {
          for (final fraction in [.5, .25, .75, .0, 1.0]) {
            final rect = Rect.fromLTWH(
              anchor.dx - size.width * fraction,
              below
                  ? anchor.dy + diameter / 2 + 6 + extra
                  : anchor.dy - diameter / 2 - 6 - size.height - extra,
              size.width,
              size.height,
            );
            final padded = rect.inflate(2);
            if (!_inside(rect) || _reservedOverlaps(padded)) continue;
            if (badges.values.any(
              (p) => Rect.fromCircle(
                center: p,
                radius: diameter / 2 + 2,
              ).overlaps(padded),
            ))
              continue;
            if (points.values.any(padded.contains)) continue;
            if (routes.any((s) => segmentIntersects(padded, s.$1, s.$2)))
              continue;
            if (badges.entries.any(
              (e) => segmentIntersects(padded, points[e.key]!, e.value),
            ))
              continue;
            candidates.add(rect);
          }
        }
      }
      if (candidates.isNotEmpty) options[entry.key] = candidates;
    }
    final locations = options.keys.toList();
    var bestScore = -1.0;
    Map<JourneyLocation, Rect> best = {};
    for (var i = 0; i < locations.length; i++) {
      for (var j = i + 1; j < locations.length; j++) {
        for (var k = j + 1; k < locations.length; k++) {
          final a = locations[i], b = locations[j], c = locations[k];
          final pa = points[a]!, pb = points[b]!, pc = points[c]!;
          final separation = math.min(
            (pa - pb).distanceSquared,
            math.min((pa - pc).distanceSquared, (pb - pc).distanceSquared),
          );
          if (separation <= bestScore) continue;
          var found = false;
          for (final ra in options[a]!) {
            for (final rb in options[b]!) {
              if (ra.inflate(3).overlaps(rb)) continue;
              for (final rc in options[c]!) {
                if (ra.inflate(3).overlaps(rc) || rb.inflate(3).overlaps(rc))
                  continue;
                best = {a: ra, b: rb, c: rc};
                bestScore = separation;
                found = true;
                break;
              }
              if (found) break;
            }
            if (found) break;
          }
        }
      }
    }
    if (best.isEmpty && !allowBelow) {
      addOverviewLabels(sizes, allowBelow: true);
      return;
    }
    labels.addAll(best);
    if (labels.isEmpty) {
      for (final location in locations) {
        if (labels.length == 3) break;
        final rect = options[location]!
            .where((r) => !labels.values.any((v) => v.inflate(3).overlaps(r)))
            .firstOrNull;
        if (rect != null) labels[location] = rect;
      }
    }
  }

  void addLabel(JourneyLocation location, Size size) {
    final anchor = badges[location];
    if (anchor == null) return;
    final gap = diameter / 2 + 6;
    for (final delta in [
      Offset(-size.width / 2, -gap - size.height),
      Offset(gap, -size.height / 2),
      Offset(-size.width - gap, -size.height / 2),
      Offset(-size.width / 2, gap),
      Offset(gap, -size.height - gap),
      Offset(-size.width - gap, gap),
      Offset(-size.width / 2, -gap - size.height - 22),
      Offset(-size.width / 2, gap + 22),
      Offset(gap + 22, -size.height / 2),
      Offset(-size.width - gap - 22, -size.height / 2),
      Offset(-size.width / 2, -gap - size.height - 44),
      Offset(-size.width / 2, gap + 44),
    ]) {
      final rect = (anchor + delta) & size;
      final padded = rect.inflate(3);
      if (!_inside(rect) || _reservedOverlaps(padded)) continue;
      if (labels.values.any((r) => r.overlaps(padded))) continue;
      if (badges.values.any(
        (p) => Rect.fromCircle(
          center: p,
          radius: diameter / 2 + 2,
        ).overlaps(padded),
      ))
        continue;
      if (points.values.any((p) => padded.contains(p))) continue;
      if (routes.any(
        (segment) => segmentIntersects(padded, segment.$1, segment.$2),
      ))
        continue;
      if (badges.entries.any(
        (e) => segmentIntersects(padded, points[e.key]!, e.value),
      ))
        continue;
      labels[location] = rect;
      return;
    }
  }

  /// Liang–Barsky clipping; handles horizontal/vertical route segments too.
  static bool segmentIntersects(Rect rect, Offset a, Offset b) {
    if (!Rect.fromPoints(a, b).inflate(.001).overlaps(rect)) return false;
    var low = 0.0, high = 1.0;
    final dx = b.dx - a.dx, dy = b.dy - a.dy;
    final p = [-dx, dx, -dy, dy];
    final q = [
      a.dx - rect.left,
      rect.right - a.dx,
      a.dy - rect.top,
      rect.bottom - a.dy,
    ];
    for (var i = 0; i < 4; i++) {
      if (p[i].abs() < 1e-9) {
        if (q[i] < 0) return false;
      } else {
        final t = q[i] / p[i];
        if (p[i] < 0) {
          low = math.max(low, t);
        } else {
          high = math.min(high, t);
        }
        if (low > high) return false;
      }
    }
    return true;
  }
}
