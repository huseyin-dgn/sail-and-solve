import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/app_theme.dart';

enum HarborView { harbor, train, storage, ship, route }

/// Decorative UI artwork only. Coordinates never represent playable state.
class HarborIllustration extends StatelessWidget {
  const HarborIllustration({
    this.view = HarborView.harbor,
    this.height = 270,
    this.artwork,
    super.key,
  });
  final HarborView view;
  final double height;
  final String? artwork;
  static const harborArt = 'assets/art/harbor.webp';
  static const authArt = 'assets/art/auth_harbor.webp';

  String get _asset => artwork ?? (switch (view) {
    HarborView.harbor => harborArt,
    HarborView.train => 'assets/art/guide_train.webp',
    HarborView.storage => 'assets/art/guide_storage.webp',
    HarborView.ship => 'assets/art/endless_ship.webp',
    HarborView.route => 'assets/art/journey_coast.webp',
  });

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Image.asset(
            _asset,
            fit: view == HarborView.train || view == HarborView.storage
                ? BoxFit.contain
                : BoxFit.cover,
            filterQuality: FilterQuality.medium,
            errorBuilder: (context, error, stackTrace) =>
                CustomPaint(painter: _HarborPainter(view)),
          ),
        ),
      ),
    ),
  );
}

class _HarborPainter extends CustomPainter {
  const _HarborPainter(this.view);
  final HarborView view;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final scale = math.min(size.width / 360, size.height / 270);
    canvas.translate(
      (size.width - 360 * scale) / 2,
      (size.height - 270 * scale) / 2,
    );
    canvas.scale(scale);
    final paint = Paint();
    void polygon(List<Offset> points, Color color) {
      final path = Path()..addPolygon(points, true);
      canvas.drawPath(
        path,
        paint
          ..color = color
          ..style = PaintingStyle.fill,
      );
    }

    void line(Offset a, Offset b, Color color, double width) {
      canvas.drawLine(
        a,
        b,
        paint
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
      paint.style = PaintingStyle.fill;
    }

    void box(double x, double y, double w, double h, Color color) {
      polygon([
        Offset(x, y),
        Offset(x + w, y - w * .36),
        Offset(x + w + 16, y - w * .36 + 9),
        Offset(x + 16, y + 9),
      ], Color.lerp(color, AppColors.paper, .3)!);
      polygon([
        Offset(x + 16, y + 9),
        Offset(x + w + 16, y - w * .36 + 9),
        Offset(x + w + 16, y - w * .36 + h + 9),
        Offset(x + 16, y + h + 9),
      ], color);
      polygon([
        Offset(x, y),
        Offset(x + 16, y + 9),
        Offset(x + 16, y + h + 9),
        Offset(x, y + h),
      ], Color.lerp(color, AppColors.ink, .18)!);
      for (double dx = 7; dx < w; dx += 8) {
        line(
          Offset(x + 16 + dx, y + 12 - dx * .36),
          Offset(x + 16 + dx, y + h + 5 - dx * .36),
          AppColors.ink.withValues(alpha: .13),
          1.5,
        );
      }
    }

    // Broad ocean, soft wave marks, and a dotted shipping route.
    canvas.drawOval(
      const Rect.fromLTWH(10, 25, 340, 226),
      paint..color = AppColors.deepOcean.withValues(alpha: .12),
    );
    for (var i = 0; i < 22; i++) {
      final x = 14.0 + (i * 61) % 326;
      final y = 44.0 + (i * 37) % 202;
      line(
        Offset(x, y),
        Offset(x + 10, y - 3),
        AppColors.paper.withValues(alpha: .45),
        2,
      );
    }
    final route = Path()
      ..moveTo(42, 216)
      ..cubicTo(90, 258, 150, 190, 220, 219)
      ..quadraticBezierTo(294, 254, 327, 174);
    for (final metric in route.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 13) {
        canvas.drawPath(
          metric.extractPath(d, math.min(d + 5, metric.length)),
          paint
            ..color = AppColors.cream
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    paint.style = PaintingStyle.fill;

    // Layered isometric quay, with an open ocean foreground.
    polygon(const [
      Offset(44, 109),
      Offset(217, 42),
      Offset(330, 105),
      Offset(158, 178),
    ], AppColors.quayEdge);
    polygon(const [
      Offset(44, 96),
      Offset(217, 29),
      Offset(330, 92),
      Offset(158, 165),
    ], AppColors.cream);
    polygon(const [
      Offset(44, 96),
      Offset(158, 165),
      Offset(158, 178),
      Offset(44, 109),
    ], AppColors.quayShade);
    line(const Offset(164, 160), const Offset(320, 94), AppColors.paper, 3);
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(
        Offset(175 + i * 29, 160 - i * 12),
        3,
        paint..color = AppColors.ink,
      );
    }

    // Train and wagons.
    line(
      const Offset(78, 91),
      const Offset(220, 38),
      AppColors.ink.withValues(alpha: .5),
      3,
    );
    line(
      const Offset(85, 99),
      const Offset(227, 46),
      AppColors.ink.withValues(alpha: .5),
      3,
    );
    for (var i = 0; i < 3; i++) {
      final x = 91.0 + i * 36;
      final y = 82.0 - i * 14;
      box(x, y, 29, 15, i == 0 ? AppColors.coral : AppColors.ocean);
      canvas.drawCircle(
        Offset(x + 19, y + 26),
        3,
        paint..color = AppColors.ink,
      );
      canvas.drawCircle(
        Offset(x + 38, y + 19),
        3,
        paint..color = AppColors.ink,
      );
    }
    box(200, 40, 23, 18, AppColors.ink);
    box(201, 28, 12, 10, AppColors.sun);

    // Containers / short-term storage, all illustrative.
    box(124, 107, 39, 23, AppColors.coral);
    box(169, 91, 39, 23, AppColors.green);
    box(148, 84, 34, 21, AppColors.sun);

    // Harbor crane.
    line(const Offset(258, 97), const Offset(258, 20), AppColors.ink, 6);
    line(const Offset(258, 20), const Offset(313, 42), AppColors.ink, 5);
    line(const Offset(258, 20), const Offset(235, 52), AppColors.ink, 4);
    line(const Offset(258, 42), const Offset(302, 42), AppColors.sun, 4);
    line(const Offset(307, 42), const Offset(307, 88), AppColors.ink, 2);
    line(const Offset(302, 88), const Offset(307, 93), AppColors.ink, 3);
    line(const Offset(307, 93), const Offset(312, 88), AppColors.ink, 3);
    box(244, 91, 22, 8, AppColors.sun);

    // Cargo ship and wake.
    canvas.drawOval(
      const Rect.fromLTWH(185, 192, 132, 27),
      paint..color = AppColors.deepOcean.withValues(alpha: .22),
    );
    polygon(const [
      Offset(182, 179),
      Offset(275, 145),
      Offset(313, 167),
      Offset(293, 192),
      Offset(211, 221),
      Offset(190, 205),
    ], AppColors.ink);
    polygon(const [
      Offset(182, 179),
      Offset(275, 145),
      Offset(313, 167),
      Offset(214, 205),
    ], AppColors.paper);
    polygon(const [
      Offset(190, 197),
      Offset(214, 211),
      Offset(298, 179),
      Offset(293, 192),
      Offset(211, 221),
      Offset(190, 205),
    ], AppColors.coral);
    box(211, 173, 29, 16, AppColors.ocean);
    box(245, 161, 29, 16, AppColors.sun);
    box(283, 155, 13, 25, AppColors.cream);
    line(const Offset(287, 157), const Offset(294, 154), AppColors.ink, 3);
    line(const Offset(195, 231), const Offset(177, 238), AppColors.paper, 3);
    line(const Offset(188, 222), const Offset(163, 231), AppColors.paper, 2);

    if (view != HarborView.harbor) {
      final (point, iconColor) = switch (view) {
        HarborView.train => (const Offset(145, 49), AppColors.sun),
        HarborView.storage => (const Offset(156, 107), AppColors.coral),
        HarborView.ship => (const Offset(250, 191), AppColors.green),
        _ => (const Offset(100, 231), AppColors.sun),
      };
      canvas.drawCircle(
        point,
        27,
        paint..color = iconColor.withValues(alpha: .2),
      );
      canvas.drawCircle(
        point,
        20,
        paint
          ..color = AppColors.paper
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HarborPainter oldDelegate) => view != oldDelegate.view;
}
