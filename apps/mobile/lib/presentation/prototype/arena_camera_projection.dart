// ignore: deprecated_member_use
import 'dart:math' as math;

// ignore: deprecated_member_use
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Invertible 2.5D presentation transform. No game coordinates or commands
/// are rewritten. Flutter applies this same matrix to paint and hit testing.
class ArenaCameraProjection {
  const ArenaCameraProjection({this.quarterTurns = 0, this.isometric = false});
  final int quarterTurns;
  final bool isometric;

  double get angle =>
      (quarterTurns % 4) * math.pi / 2 + (isometric ? math.pi / 4 : 0);
  double get _vertical => isometric ? .58 : .94;

  Offset project(Offset p) => Offset(
    math.cos(angle) * p.dx - math.sin(angle) * p.dy,
    _vertical * (math.sin(angle) * p.dx + math.cos(angle) * p.dy),
  );

  Rect bounds(Rect r) {
    final points = [
      r.topLeft,
      r.topRight,
      r.bottomLeft,
      r.bottomRight,
    ].map(project).toList();
    return Rect.fromLTRB(
      points.map((p) => p.dx).reduce(math.min),
      points.map((p) => p.dy).reduce(math.min),
      points.map((p) => p.dx).reduce(math.max),
      points.map((p) => p.dy).reduce(math.max),
    );
  }

  Matrix4 fit(
    Rect world,
    Size viewport, {
    double inset = 4,
    double maximumScale = 2.5,
    bool centerVertically = false,
  }) {
    final b = bounds(world);
    final scale = math.min(
      maximumScale,
      math.min(
        math.max(1.0, viewport.width - inset) / math.max(1.0, b.width),
        math.max(1.0, viewport.height - inset) / math.max(1.0, b.height),
      ),
    );
    final origin = Offset(
      (viewport.width - b.width * scale) / 2 - b.left * scale,
      (!centerVertically && !isometric && quarterTurns % 4 == 0
              ? math.min(4.0, (viewport.height - b.height * scale) / 2)
              : (viewport.height - b.height * scale) / 2) -
          b.top * scale,
    );
    final x = project(const Offset(1, 0)) * scale;
    final y = project(const Offset(0, 1)) * scale;
    return Matrix4.identity()
      ..setEntry(0, 0, x.dx)
      ..setEntry(1, 0, x.dy)
      ..setEntry(0, 1, y.dx)
      ..setEntry(1, 1, y.dy)
      ..setEntry(2, 2, scale)
      ..setTranslationRaw(origin.dx, origin.dy, 0);
  }

  /// Scale in screen space about a fixed focal point, preserving rotation
  /// and foreshortening. Do not infer scale from the unscaled Z axis.
  static Matrix4 zoom(
    Matrix4 current,
    Offset focus,
    double factor, {
    double maximumScale = 2.5,
  }) {
    final m = Matrix4.copy(current);
    final sx = math.sqrt(
      m.entry(0, 0) * m.entry(0, 0) + m.entry(0, 1) * m.entry(0, 1),
    );
    if (sx <= 0 || !sx.isFinite || factor <= 0 || !factor.isFinite) return m;
    final ratio = (sx * factor).clamp(.18, maximumScale).toDouble() / sx;
    for (var row = 0; row < 2; row++) {
      for (var col = 0; col < 2; col++) {
        m.setEntry(row, col, m.entry(row, col) * ratio);
      }
    }
    m.setEntry(2, 2, sx * ratio);
    m.setTranslationRaw(
      focus.dx + (current.entry(0, 3) - focus.dx) * ratio,
      focus.dy + (current.entry(1, 3) - focus.dy) * ratio,
      0,
    );
    return m;
  }
}
