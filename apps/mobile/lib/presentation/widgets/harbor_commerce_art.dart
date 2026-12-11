// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'components.dart';
import 'harbor_stage.dart';

const commerceNavy = Color(0xFF103C56);
const commerceGold = Color(0xFFF3C96C);
const commerceCream = Color(0xFFFFEED0);
const _wood = Color(0xFF85502A);
const _green = Color(0xFF176A44);

/// ART-24: presentation only. The parent retains all commerce authorization,
/// confirmation, pending-transaction and provider behavior.
class HarborCommercePage extends StatelessWidget {
  const HarborCommercePage({
    required this.title,
    required this.child,
    super.key,
  });
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: commerceNavy,
    body: HarborStage(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x18082B42), Color(0xD9082B42)],
                stops: [0.08, 0.50],
              ),
            ),
          ),
          SafeArea(
            child: ListView(
              key: const ValueKey('art24-store-scroll'),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
              children: [
                const Row(
                  children: [
                    AppBackButton(),
                    SizedBox(width: 8),
                    Expanded(child: HarborPageLogo(height: 52)),
                    SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 10),
                _MarketSign(title: title),
                const SizedBox(height: 12),
                child,
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _MarketSign extends StatelessWidget {
  const _MarketSign({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF092D43),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: commerceGold, width: 2),
      boxShadow: const [
        BoxShadow(color: Color(0x66042132), offset: Offset(0, 4)),
      ],
    ),
    child: Column(
      children: [
        const SizedBox(
          height: 35,
          width: double.infinity,
          child: RepaintBoundary(child: CustomPaint(painter: _AwningPainter())),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 5, 12, 12),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Image.asset(
                  'assets/art/game_crates.webp',
                  width: 62,
                  height: 58,
                  fit: BoxFit.contain,
                  cacheWidth: 128,
                  filterQuality: FilterQuality.low,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.storefront_rounded,
                    color: commerceGold,
                    size: 44,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  key: const ValueKey('art24-title'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: commerceCream,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .5,
                  ),
                ),
              ),
              const Icon(Icons.anchor_rounded, color: commerceGold, size: 24),
            ],
          ),
        ),
      ],
    ),
  );
}

class _AwningPainter extends CustomPainter {
  const _AwningPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final w = size.width / 8;
    for (var i = 0; i < 8; i++) {
      final x = w * i;
      final path = Path()
        ..moveTo(x, 2)
        ..lineTo(x + w, 2)
        ..lineTo(x + w, size.height - 8)
        ..quadraticBezierTo(x + w / 2, size.height + 4, x, size.height - 8)
        ..close();
      paint.color = i.isEven
          ? const Color(0xFFB84432)
          : const Color(0xFFFFDFA1);
      canvas.drawPath(path, paint);
    }
    paint.color = _wood;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 4), paint);
  }

  @override
  bool shouldRepaint(covariant _AwningPainter oldDelegate) => false;
}

/// Cream cargo manifest cards. Keep the live controls, do not create products.
class HarborCommerceCard extends StatelessWidget {
  const HarborCommerceCard({
    required this.title,
    required this.icon,
    required this.children,
    super.key,
  });
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: commerceCream,
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF4DE), Color(0xFFF0D7AB)],
        ),
        border: Border.all(color: commerceGold, width: 2),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(color: Color(0x55032132), offset: Offset(0, 3)),
        ],
      ),
      child: Theme(
        data: base.copyWith(
          textTheme: base.textTheme.apply(
            bodyColor: commerceNavy,
            displayColor: commerceNavy,
          ),
          listTileTheme: const ListTileThemeData(
            textColor: commerceNavy,
            iconColor: commerceNavy,
            contentPadding: EdgeInsets.symmetric(horizontal: 4),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: _green,
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFF82908C),
              disabledForegroundColor: Colors.white,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Color(0xFFB78C43)),
              ),
            ),
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(
              foregroundColor: commerceNavy,
              minimumSize: const Size(48, 48),
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF164D6C), Color(0xFF092C42)],
                  ),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: commerceGold),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      Icon(icon, color: commerceGold, size: 24),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            color: commerceCream,
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              DefaultTextStyle.merge(
                style: const TextStyle(color: commerceNavy),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ART-26: render the actual AssistanceQueries result. No additional rights,
/// clock mutations, commands, or purchases originate in this widget.
class HarborAssistanceRow extends StatelessWidget {
  const HarborAssistanceRow({
    required this.kind,
    required this.label,
    required this.remaining,
    required this.available,
    super.key,
  });
  final AssistanceKind kind;
  final String label;
  final int remaining;
  final bool available;

  @override
  Widget build(BuildContext context) {
    final icon = switch (kind) {
      AssistanceKind.hint => Icons.lightbulb_rounded,
      AssistanceKind.undo => Icons.undo_rounded,
      AssistanceKind.storageCapacity => Icons.warehouse_rounded,
      AssistanceKind.retrieval => Icons.move_to_inbox_rounded,
      AssistanceKind.checkpoint => Icons.bookmark_rounded,
      AssistanceKind.moves => Icons.add_circle_outline_rounded,
      AssistanceKind.time => Icons.timer_rounded,
    };
    final color = available ? commerceNavy : const Color(0xFF647278);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: available ? const Color(0xFFFFF2DB) : const Color(0xFFE3D8C4),
        border: Border.all(
          color: available ? const Color(0xFFD0A355) : const Color(0xFFBAAD94),
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: available
                    ? const [Color(0xFF287A9D), commerceNavy]
                    : const [Color(0xFF899696), Color(0xFF657474)],
              ),
              border: Border.all(color: commerceGold),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(icon, color: commerceCream, size: 22),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$label ($remaining)',
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
          ),
          if (!available) ...[
            const SizedBox(width: 4),
            Icon(Icons.lock_outline_rounded, color: color, size: 17),
          ],
        ],
      ),
    );
  }
}
