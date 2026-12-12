// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// The local harbor currency has one identity across the game. This icon is
/// decorative; the associated amount always comes from the existing wallet.
class HarborCoin extends StatelessWidget {
  const HarborCoin({this.size = 32, super.key});
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: const CustomPaint(painter: _HarborCoinPainter()),
    ),
  );
}

class _HarborCoinPainter extends CustomPainter {
  const _HarborCoinPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48, size.height / 48);
    final paint = Paint()..isAntiAlias = true;
    final shadow = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4, 8, 40, 36),
      const Radius.circular(20),
    );
    canvas.drawRRect(shadow, paint..color = const Color(0x55041B2A));
    canvas.drawCircle(
      const Offset(24, 25),
      19,
      paint..color = const Color(0xFF985919),
    );
    canvas.drawCircle(
      const Offset(24, 22),
      19,
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF6AE), Color(0xFFF9C64E), Color(0xFFC58122)],
        ).createShader(const Rect.fromLTWH(5, 3, 38, 38)),
    );
    paint.shader = null;
    canvas.drawCircle(
      const Offset(24, 22),
      15,
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFFAA691F),
    );
    canvas.drawCircle(
      const Offset(24, 22),
      13.5,
      paint
        ..strokeWidth = .8
        ..color = const Color(0xFFFFF1A0),
    );
    // Embossed anchor, without a dollar symbol or font-dependent glyph.
    final anchor = Path()
      ..moveTo(24, 15)
      ..lineTo(24, 31)
      ..moveTo(18, 20)
      ..lineTo(30, 20)
      ..moveTo(15, 24)
      ..quadraticBezierTo(16, 31, 24, 33)
      ..quadraticBezierTo(32, 31, 33, 24)
      ..moveTo(12.5, 26)
      ..lineTo(15, 23)
      ..lineTo(18, 26)
      ..moveTo(30, 26)
      ..lineTo(33, 23)
      ..lineTo(35.5, 26);
    paint
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2.3
      ..color = const Color(0xFF885013);
    canvas.drawPath(anchor, paint);
    canvas.drawCircle(const Offset(24, 12.5), 2.5, paint);
    canvas.drawArc(
      const Rect.fromLTWH(8, 6, 32, 32),
      3.8,
      1.1,
      false,
      paint
        ..strokeWidth = 1.7
        ..color = const Color(0xDFFFFFE3),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HarborCoinPainter oldDelegate) => false;
}

class HarborRewardIcon extends StatelessWidget {
  const HarborRewardIcon({required this.icon, this.size = 32, super.key});
  final IconData icon;
  final double size;
  @override
  Widget build(BuildContext context) {
    if (icon == Icons.monetization_on_rounded || icon == Icons.toll_rounded) {
      return HarborCoin(size: size);
    }
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF70E2F6), Color(0xFF1676A8)],
          ),
        ),
        child: Icon(icon, color: const Color(0xFFFFF4CD), size: size * .62),
      ),
    );
  }
}

/// Compact amount tiles are real text; no numbers are baked into artwork.
class HarborRewardTile extends StatelessWidget {
  const HarborRewardTile({
    required this.icon,
    required this.value,
    required this.label,
    this.valueKey,
    super.key,
  });
  final IconData icon;
  final String value, label;
  final Key? valueKey;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFFCED), Color(0xFFF2D89D)],
      ),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFD5AC5E)),
    ),
    child: Row(
      children: [
        HarborRewardIcon(icon: icon, size: 30),
        const SizedBox(width: 5),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                key: valueKey,
                style: const TextStyle(
                  color: Color(0xFF103850),
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  height: 1.1,
                ),
              ),
              if (label.isNotEmpty)
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF36566A),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class HarborAchievementTag extends StatelessWidget {
  const HarborAchievementTag({required this.label, super.key});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF2CD),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFFD9B66E)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.workspace_premium_rounded,
          size: 14,
          color: Color(0xFFAD762A),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xFF163650),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

/// On a normal phone the primary actions are always available. At extreme
/// text scales or very short heights the entire stage scrolls for accessibility.
class HarborResultLayout extends StatelessWidget {
  const HarborResultLayout({
    required this.content,
    required this.actions,
    required this.scrollKey,
    this.controller,
    super.key,
  });
  final Widget content, actions;
  final Key scrollKey;
  final ScrollController? controller;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final pinned =
          box.maxHeight >= 420 &&
          MediaQuery.textScalerOf(context).scale(14) <= 19;
      final footer = Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
        decoration: const BoxDecoration(
          color: Color(0xF2082B40),
          border: Border(top: BorderSide(color: Color(0xFFE4BF81), width: 1.2)),
        ),
        child: actions,
      );
      Widget scroll(Widget body) => SingleChildScrollView(
        key: scrollKey,
        controller: controller,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
        child: body,
      );
      if (!pinned)
        return scroll(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [content, const SizedBox(height: 8), footer],
          ),
        );
      return Column(
        children: [
          Expanded(child: scroll(content)),
          footer,
        ],
      );
    },
  );
}

/// Two compact stats per row on ordinary phones, one at large text scales.
class HarborResultMetricGrid extends StatelessWidget {
  const HarborResultMetricGrid({required this.metrics, super.key});
  final List<(IconData, String, String)> metrics;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns =
          box.maxWidth >= 230 &&
              MediaQuery.textScalerOf(context).scale(14) <= 19
          ? 2
          : 1;
      final width = (box.maxWidth - (columns - 1) * 6) / columns;
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (icon, label, value) in metrics)
            SizedBox(
              width: width,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7E4),
                  border: Border.all(color: const Color(0xFFE2C58C)),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  children: [
                    Icon(icon, color: const Color(0xFFAD762A), size: 19),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            value,
                            style: const TextStyle(
                              color: Color(0xFF163650),
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              height: 1.05,
                            ),
                          ),
                          Text(
                            label,
                            style: const TextStyle(
                              color: Color(0xFF36566A),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
