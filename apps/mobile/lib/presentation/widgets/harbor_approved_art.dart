import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'harbor_final_art.dart';
import 'harbor_reward_art.dart';

/// Lets the genuine loss presentation retain its previously approved surfaces.
class FinalArtSkin extends InheritedWidget {
  const FinalArtSkin({required this.enabled, required super.child, super.key});
  final bool enabled;
  static bool enabledOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FinalArtSkin>()?.enabled ??
      true;
  @override
  bool updateShouldNotify(FinalArtSkin oldWidget) =>
      enabled != oldWidget.enabled;
}

/// Scoped to the four final result/placement screens. Approved menu, pause and
/// profile finishes intentionally keep their existing components.
class FinalArtBackdrop extends StatelessWidget {
  const FinalArtBackdrop({super.key});
  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/art/voyage_full_scene.webp',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              cacheWidth: 720,
              filterQuality: FilterQuality.medium,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x26062D49),
                    Color(0x3808344D),
                    Color(0xCF052D45),
                    Color(0xF005263D),
                  ],
                  stops: [0, .24, .50, 1],
                ),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(
                    'assets/art/premium_results/navy_wave_texture.webp',
                  ),
                  repeat: ImageRepeat.repeat,
                  opacity: .12,
                  scale: 1.5,
                ),
              ),
            ),
            const CustomPaint(painter: _SailorTrim()),
          ],
        ),
      ),
    ),
  );
}

class FinalArtFrame extends StatelessWidget {
  const FinalArtFrame({
    required this.child,
    this.paper = true,
    this.padding = const EdgeInsets.all(8),
    this.radius = 20,
    super.key,
  });
  final Widget child;
  final bool paper;
  final EdgeInsetsGeometry padding;
  final double radius;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFFFE9A0),
          Color(0xFFC48A30),
          Color(0xFFFFD772),
          Color(0xFF976024),
        ],
        stops: [0, .38, .65, 1],
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x80021C2C),
          offset: Offset(0, 4),
          blurRadius: 3,
        ),
      ],
    ),
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius - 3),
        border: Border.all(
          color: paper ? const Color(0xFFFFF6D9) : const Color(0xFF65A1AA),
          width: 1,
        ),
        image: FinalArtSkin.enabledOf(context)
            ? DecorationImage(
                image: AssetImage(
                  paper
                      ? 'assets/art/premium_results/parchment_texture.webp'
                      : 'assets/art/premium_results/navy_wave_texture.webp',
                ),
                repeat: ImageRepeat.repeat,
                scale: 1.5,
                opacity: paper ? .55 : .42,
              )
            : null,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: paper
              ? const [Color(0xFFFFF5DC), Color(0xFFF9E5B9), Color(0xFFE8C891)]
              : const [Color(0xFF216881), Color(0xFF104760), Color(0xFF082E49)],
          stops: const [0, .2, 1],
        ),
      ),
      child: CustomPaint(
        painter: FinalArtSkin.enabledOf(context) ? _PanelMotif(paper) : null,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

class FinalArtHeading extends StatelessWidget {
  const FinalArtHeading({
    required this.text,
    this.textKey,
    this.large = false,
    this.icon,
    super.key,
  });
  final String text;
  final Key? textKey;
  final bool large;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => FinalArtFrame(
    paper: false,
    radius: large ? 15 : 11,
    padding: EdgeInsets.symmetric(
      horizontal: large ? 12 : 8,
      vertical: large ? 7 : 4,
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 21, color: HarborFinalPalette.gold),
          const SizedBox(width: 7),
        ],
        Flexible(
          child: Text(
            text,
            key: textKey,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: HarborFinalPalette.cream,
              fontSize: large ? 23 : 16,
              height: 1.12,
              fontWeight: FontWeight.w900,
              shadows: const [
                Shadow(color: Color(0xFF031D30), offset: Offset(0, 2)),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class FinalArtButton extends StatelessWidget {
  const FinalArtButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.actionKey,
    this.primary = false,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Key? actionKey;
  final bool primary;
  @override
  Widget build(BuildContext context) => FinalArtFrame(
    paper: false,
    radius: 17,
    padding: EdgeInsets.zero,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        image: FinalArtSkin.enabledOf(context)
            ? const DecorationImage(
                image: AssetImage(
                  'assets/art/premium_results/navy_wave_texture.webp',
                ),
                repeat: ImageRepeat.repeat,
                opacity: .15,
                scale: 1.5,
              )
            : null,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: onPressed == null
              ? const [Color(0xFF637781), Color(0xFF344D5D)]
              : primary
              ? const [Color(0xFF73C777), Color(0xFF288A47), Color(0xFF145E38)]
              : const [Color(0xFF28728A), Color(0xFF10435F), Color(0xFF082E49)],
          stops: primary && onPressed != null ? const [0, .22, 1] : null,
        ),
      ),
      child: FilledButton(
        key: actionKey,
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: HarborFinalPalette.cream,
          disabledForegroundColor: const Color(0xFFC5D0D4),
          minimumSize: const Size(48, 46),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          // Preserve the theme's actual family when specifying weight/size.
          // A family-less ButtonStyle replaces it and falls back to Ahem in tests.
          textStyle: Theme.of(context).textTheme.labelLarge!
              .copyWith(fontSize: 15, fontWeight: FontWeight.w900),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 21),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.fontFamily,
                  height: 1.15,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class FinalArtRewardTile extends StatelessWidget {
  const FinalArtRewardTile({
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
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFCA9E50)),
      image: FinalArtSkin.enabledOf(context)
          ? const DecorationImage(
              image: AssetImage(
                'assets/art/premium_results/parchment_texture.webp',
              ),
              repeat: ImageRepeat.repeat,
              scale: 1.5,
              opacity: .32,
            )
          : null,
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFFBE9), Color(0xFFF2D7A0)],
      ),
    ),
    child: Row(
      children: [
        HarborRewardIcon(icon: icon, size: 38),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                key: valueKey,
                style: const TextStyle(
                  color: HarborFinalPalette.ink,
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  height: 1.12,
                ),
              ),
              if (label.isNotEmpty)
                Text(
                  label,
                  style: const TextStyle(
                    color: HarborFinalPalette.ink,
                    fontSize: 12,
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

enum FinalEmblemKind { trophy, anchor, shield }

class FinalArtEmblem extends StatelessWidget {
  const FinalArtEmblem({required this.kind, this.child, super.key});
  final FinalEmblemKind kind;
  final Widget? child;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 290,
    height: kind == FinalEmblemKind.shield
        ? 232
        : kind == FinalEmblemKind.trophy
        ? 174
        : 174,
    child: RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const CustomPaint(painter: _EmblemRays()),
          Image.asset(
            'assets/art/premium_results/${switch (kind) {
              FinalEmblemKind.trophy => 'gold_trophy',
              FinalEmblemKind.anchor => 'anchor_medallion',
              FinalEmblemKind.shield => 'level_shield',
            }}.webp',
            fit: BoxFit.contain,
            cacheWidth: 580,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
          ),
          if (child != null) child!,
        ],
      ),
    ),
  );
}

Path _star(Offset center, double radius) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + i * math.pi / 5;
    final r = i.isEven ? radius : radius * .43;
    final pt = center + Offset(math.cos(a), math.sin(a)) * r;
    if (i == 0) {
      path.moveTo(pt.dx, pt.dy);
    } else {
      path.lineTo(pt.dx, pt.dy);
    }
  }
  return path..close();
}

/// Ship-shaped planked deck. The four real hit targets are separate widgets.
class FinalArtDeck extends StatelessWidget {
  const FinalArtDeck({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/art/premium_results/ship_deck.webp',
            fit: BoxFit.fill,
            cacheWidth: 600,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(38, 37, 38, 29),
          child: child,
        ),
      ],
    ),
  );
}

class FinalArtCargo extends StatelessWidget {
  const FinalArtCargo({
    required this.color,
    required this.number,
    this.units = 1,
    super.key,
  });
  final Color color;
  final int number, units;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _CargoMetal(color),
    child: Container(
      constraints: BoxConstraints(minWidth: units > 1 ? 43 : 33, minHeight: 31),
      padding: const EdgeInsets.fromLTRB(9, 7, 7, 4),
      child: Text(
        '$number',
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Color(0xFF08283B),
          fontSize: 15,
          fontWeight: FontWeight.w900,
          shadows: [Shadow(color: Color(0xCCFFF4D9), blurRadius: 2)],
        ),
      ),
    ),
  );
}

/// Subtle inlays sit behind content, never replace hit targets or text.
class _PanelMotif extends CustomPainter {
  const _PanelMotif(this.paper);
  final bool paper;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8;
    p.color = paper ? const Color(0x4B9D7638) : const Color(0x776BB0B6);
    for (final corner in [
      const Offset(4, 4),
      Offset(s.width - 4, 4),
      Offset(4, s.height - 4),
      Offset(s.width - 4, s.height - 4),
    ]) {
      c.save();
      c.translate(corner.dx, corner.dy);
      c.scale(
        corner.dx > s.width / 2 ? -1 : 1,
        corner.dy > s.height / 2 ? -1 : 1,
      );
      c.drawPath(
        Path()
          ..moveTo(0, 18)
          ..lineTo(0, 3)
          ..quadraticBezierTo(0, 0, 3, 0)
          ..lineTo(18, 0)
          ..moveTo(3, 14)
          ..quadraticBezierTo(12, 10, 8, 4)
          ..quadraticBezierTo(3, 2, 4, 8)
          ..quadraticBezierTo(6, 14, 15, 15),
        p,
      );
      c.drawCircle(const Offset(3, 3), 1.2, p);
      c.restore();
    }
    if (s.width > 190 && s.height > 75) {
      c.save();
      c.translate(s.width - 38, s.height - 34);
      p.color = paper ? const Color(0x13926028) : const Color(0x134DC9D3);
      c.drawCircle(Offset.zero, 23, p);
      c.drawCircle(Offset.zero, 19, p);
      for (var i = 0; i < 8; i++) {
        c.save();
        c.rotate(i * math.pi / 4);
        c.drawPath(
          Path()
            ..moveTo(-3, 0)
            ..lineTo(0, -27)
            ..lineTo(3, 0)
            ..close(),
          p,
        );
        c.restore();
      }
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_PanelMotif oldDelegate) => oldDelegate.paper != paper;
}

class _SailorTrim extends CustomPainter {
  const _SailorTrim();
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final side in [-1.0, 1.0]) {
      c.save();
      if (side < 0) {
        c.translate(s.width, 0);
        c.scale(-1, 1);
      }
      final path = Path()
        ..moveTo(-8, 13)
        ..cubicTo(15, 16, 17, 40, 13, 60)
        ..cubicTo(10, 76, 14, 92, 22, 103);
      c.drawPath(
        path,
        p
          ..color = const Color(0x80072434)
          ..strokeWidth = 7,
      );
      c.drawPath(
        path,
        p
          ..color = const Color(0xFFB78B47)
          ..strokeWidth = 5,
      );
      c.drawPath(
        path,
        p
          ..color = const Color(0xFFF4D38E)
          ..strokeWidth = 2,
      );
      for (var i = 0; i < 14; i++) {
        final y = 18 + i * 5.5;
        final x = 11 + math.sin(i * .35) * 4;
        c.drawLine(
          Offset(x - 3, y),
          Offset(x + 2, y + 3),
          p
            ..color = const Color(0xFF8E682F)
            ..strokeWidth = .8,
        );
      }
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_SailorTrim oldDelegate) => false;
}

class _EmblemRays extends CustomPainter {
  const _EmblemRays();
  @override
  void paint(Canvas c, Size s) {
    final center = Offset(s.width / 2, s.height / 2);
    final p = Paint()..isAntiAlias = true;
    c.drawCircle(
      center,
      s.height * .5,
      p
        ..shader = const RadialGradient(
          colors: [Color(0x38FFD785), Color(0x00FFD785)],
        ).createShader(Offset.zero & s),
    );
    p.shader = null;
    for (var i = 0; i < 12; i++) {
      c.save();
      c.translate(center.dx, center.dy);
      c.rotate(i * math.pi / 6);
      c.drawPath(
        Path()
          ..moveTo(-2, -20)
          ..lineTo(-7, -s.height * .48)
          ..lineTo(7, -s.height * .48)
          ..lineTo(2, -20)
          ..close(),
        p..color = const Color(0x17FFE6AC),
      );
      c.restore();
    }
    for (final side in [-1.0, 1.0]) {
      c.drawPath(
        _star(center + Offset(side * s.width * .35, -s.height * .3), 3),
        p..color = const Color(0xFFEBD18F),
      );
    }
  }

  @override
  bool shouldRepaint(_EmblemRays oldDelegate) => false;
}

class _CargoMetal extends CustomPainter {
  const _CargoMetal(this.color);
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..isAntiAlias = true;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(1, 5, s.width - 5, s.height - 6),
      const Radius.circular(2),
    );
    c.drawRRect(
      body.shift(const Offset(2, 2)),
      p..color = const Color(0x55021B2B),
    );
    c.drawRRect(
      body,
      p
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(color, Colors.white, .25)!,
            color,
            Color.lerp(color, Colors.black, .2)!,
          ],
        ).createShader(Offset.zero & s),
    );
    p.shader = null;
    final top = Path()
      ..moveTo(1, 5)
      ..lineTo(6, 0)
      ..lineTo(s.width, 0)
      ..lineTo(s.width - 4, 5)
      ..close();
    c.drawPath(top, p..color = Color.lerp(color, Colors.white, .4)!);
    c.drawPath(
      Path()
        ..moveTo(s.width - 4, 5)
        ..lineTo(s.width, 0)
        ..lineTo(s.width, s.height - 5)
        ..lineTo(s.width - 4, s.height - 1)
        ..close(),
      p..color = Color.lerp(color, Colors.black, .32)!,
    );
    for (var x = 5.0; x < s.width - 7; x += 5) {
      c.drawLine(
        Offset(x, 8),
        Offset(x, s.height - 4),
        p
          ..strokeWidth = 1
          ..color = Color.lerp(color, Colors.black, .23)!,
      );
      c.drawLine(
        Offset(x + 1, 8),
        Offset(x + 1, s.height - 4),
        p..color = Color.lerp(color, Colors.white, .27)!,
      );
    }
    c.drawRRect(
      body,
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF193B4A),
    );
    c.drawLine(
      const Offset(3, 6),
      Offset(s.width - 5, 6),
      p..color = Color.lerp(color, Colors.white, .6)!,
    );
    p.style = PaintingStyle.fill;
    for (final x in [3.0, s.width - 6]) {
      for (final y in [8.0, s.height - 4]) {
        c.drawCircle(Offset(x, y), .8, p..color = const Color(0xFF234858));
      }
    }
  }

  @override
  bool shouldRepaint(_CargoMetal oldDelegate) => oldDelegate.color != color;
}
