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
        if (!_inside(rect) || reserved.overlaps(rect)) continue;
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
                  !reserved.overlaps(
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
  Rect get reserved => Rect.fromLTWH(viewport.width - 42, 0, 42, 46);
  bool _inside(Rect rect) =>
      safeArea.contains(rect.topLeft) && safeArea.contains(rect.bottomRight);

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
      if (!_inside(rect) || reserved.overlaps(padded)) continue;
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
