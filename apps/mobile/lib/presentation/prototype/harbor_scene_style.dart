// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'harbor_game_art.dart';

/// Live, reusable game panel. The rope is decoration, never an input surface.
class HarborScenePanel extends StatelessWidget {
  const HarborScenePanel({
    required this.title,
    required this.child,
    this.emblem = Icons.anchor_rounded,
    this.illustration,
    this.titleKey,
    super.key,
  });
  final String title;
  final Widget child;
  final IconData emblem;
  final String? illustration;
  final Key? titleKey;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 340),
    child: Stack(
      alignment: Alignment.topCenter,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 27),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFF9E9), Color(0xFFFFEBC8)],
              ),
              border: Border.all(color: const Color(0xFFE5AC55), width: 3),
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [
                BoxShadow(color: Color(0xFF9A662D), offset: Offset(0, 4)),
                BoxShadow(
                  color: Color(0x6608212E),
                  offset: Offset(0, 8),
                  blurRadius: 12,
                ),
              ],
            ),
            child: Container(
              margin: const EdgeInsets.all(4),
              padding: const EdgeInsets.fromLTRB(15, 31, 15, 15),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(23),
                border: Border.all(color: const Color(0xFFFFFCF4)),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      title,
                      key: titleKey,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: harborInk,
                        fontSize: 23,
                        height: 1.13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (illustration != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: SizedBox(
                          height: 66,
                          child: HarborArt(illustration!),
                        ),
                      ),
                    const SizedBox(height: 12),
                    child,
                  ],
                ),
              ),
            ),
          ),
        ),
        const Positioned(
          top: 29,
          left: 16,
          right: 16,
          height: 26,
          child: IgnorePointer(child: CustomPaint(painter: _RopeHeader())),
        ),
        IgnorePointer(
          child: Container(
            width: 61,
            height: 61,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF287EB1), Color(0xFF083B5E)],
              ),
              border: Border.all(color: const Color(0xFFF2BF68), width: 5),
              boxShadow: const [
                BoxShadow(color: Color(0xFFB47736), offset: Offset(0, 2)),
              ],
            ),
            child: Icon(emblem, color: harborCream, size: 31),
          ),
        ),
      ],
    ),
  );
}

class _RopeHeader extends CustomPainter {
  const _RopeHeader();
  @override
  void paint(Canvas canvas, Size size) {
    final rope = Path()
      ..moveTo(8, 9)
      ..quadraticBezierTo(size.width * .26, 30, size.width / 2, 1)
      ..quadraticBezierTo(size.width * .74, 30, size.width - 8, 9);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      rope.shift(const Offset(0, 2)),
      paint
        ..color = const Color(0xFFBC8647)
        ..strokeWidth = 8,
    );
    canvas.drawPath(
      rope,
      paint
        ..color = const Color(0xFFE8B96D)
        ..strokeWidth = 7,
    );
    for (final metric in rope.computeMetrics()) {
      for (double n = 4; n < metric.length; n += 5) {
        final tangent = metric.getTangentForOffset(n);
        if (tangent == null) continue;
        final p = tangent.position;
        canvas.drawLine(
          p + const Offset(-2, -2.5),
          p + const Offset(2, 2.5),
          paint
            ..color = const Color(0xFFFFDC98)
            ..strokeWidth = 1.4,
        );
      }
    }
    for (final x in [8.0, size.width - 8]) {
      canvas.drawCircle(
        Offset(x, 9),
        6,
        paint
          ..color = const Color(0xFFB67A37)
          ..strokeWidth = 3,
      );
      canvas.drawCircle(
        Offset(x, 9),
        5,
        paint
          ..color = const Color(0xFFFFD388)
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_RopeHeader oldDelegate) => false;
}

/// Same raised cream / gold button language as the landing screen, with a
/// real Material button and a 48 logical-pixel minimum target.
class HarborSceneAction extends StatelessWidget {
  const HarborSceneAction({
    required this.label,
    required this.onPressed,
    this.actionKey,
    this.primary = false,
    this.icon,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final Key? actionKey;
  final bool primary;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily:
                  Theme.of(context).textTheme.bodyMedium?.fontFamily ??
                  'Roboto',
            ),
          ),
        ),
      ],
    );
    final button = primary
        ? FilledButton(
            key: actionKey,
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: harborInk,
              shadowColor: Colors.transparent,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: content,
          )
        : OutlinedButton(
            key: actionKey,
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: harborInk,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              side: const BorderSide(color: Color(0xFFCFB78F)),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: content,
          );
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: onPressed == null
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: primary
                    ? const [Color(0xFFFFDB63), Color(0xFFF2B92C)]
                    : const [Color(0xFFFFFAEF), Color(0xFFF2E0C0)],
              ),
        boxShadow: onPressed == null
            ? null
            : [
                BoxShadow(
                  color: primary
                      ? const Color(0xFFB7832B)
                      : const Color(0xFFB8A080),
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: button,
    );
  }
}

/// Presentation-only star strip. Null/invalid ratings are not rendered.
/// Callers supply the best persisted result, not an inferred completion score.
class HarborRatingStars extends StatelessWidget {
  const HarborRatingStars({required this.stars, this.size = 13, super.key});
  final int? stars;
  final double size;
  @override
  Widget build(BuildContext context) {
    final value = stars;
    if (value == null || value < 1 || value > 3) return const SizedBox.shrink();
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    return Semantics(
      label: tr ? '$value / 3 yıldız' : '$value of 3 stars',
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xF0214053),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFC8AB73)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++)
                  Icon(
                    i < value ? Icons.star_rounded : Icons.star_border_rounded,
                    key: ValueKey('harbor-rating-star-$i'),
                    color: i < value
                        ? const Color(0xFFFFD059)
                        : const Color(0xFFE7CDA0),
                    size: size,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Slot marks are decoration: an empty unit is not a purchase or extra right.
class HarborEmptySlot extends CustomPainter {
  const HarborEmptySlot();
  @override
  void paint(Canvas canvas, Size size) {
    final frame = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1.5),
      const Radius.circular(5),
    );
    canvas.drawRRect(frame, Paint()..color = const Color(0xFFEBD8B6));
    final path = Path()..addRRect(frame);
    final paint = Paint()
      ..color = const Color(0xFF947E60)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15;
    for (final m in path.computeMetrics()) {
      for (double n = 0; n < m.length; n += 7) {
        canvas.drawPath(
          m.extractPath(n, (n + 4).clamp(0.0, m.length).toDouble()),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(HarborEmptySlot oldDelegate) => false;
}
