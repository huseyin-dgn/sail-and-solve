// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Static, lightweight finishes shared by the approved harbor UI screens.
/// Text, amounts and actions are always rendered as real Flutter widgets.
abstract final class HarborFinalPalette {
  static const navy = Color(0xFF053B59);
  static const ink = Color(0xFF092E4D);
  static const cream = Color(0xFFFFF0D2);
  static const gold = Color(0xFFFFC84B);
  static const blue = [Color(0xFF126382), Color(0xFF053B59), Color(0xFF052A42)];
  static const paper = [
    Color(0xFFFFF8E8),
    Color(0xFFFFE9C2),
    Color(0xFFEFD3A0),
  ];
  static const green = [
    Color(0xFF2DAD4A),
    Color(0xFF08772C),
    Color(0xFF075920),
  ];
  static const red = [Color(0xFFDC4934), Color(0xFFAE261D), Color(0xFF831D18)];
  static const yellow = [
    Color(0xFFFFF0A3),
    Color(0xFFFFCB4C),
    Color(0xFFECA92C),
  ];
  static const disabled = [Color(0xFFADB9BF), Color(0xFF788B93)];

  static BoxDecoration frame(
    List<Color> colors, {
    double radius = 20,
    bool shadow = true,
    Color edge = gold,
  }) => BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: colors,
    ),
    border: Border.all(color: edge, width: 2),
    borderRadius: BorderRadius.circular(radius),
    boxShadow: shadow
        ? const [
            BoxShadow(
              color: Color(0x6600192B),
              offset: Offset(0, 3),
              blurRadius: 3,
            ),
          ]
        : null,
  );
}

/// Double rim and a shallow depth cue, without shader effects or animation.
class HarborFinalFrame extends StatelessWidget {
  const HarborFinalFrame({
    required this.child,
    this.colors = HarborFinalPalette.blue,
    this.radius = 20,
    this.padding = const EdgeInsets.all(10),
    this.shadow = true,
    super.key,
  });
  final Widget child;
  final List<Color> colors;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool shadow;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: HarborFinalPalette.frame(
      colors,
      radius: radius,
      shadow: shadow,
    ),
    child: Padding(
      padding: const EdgeInsets.all(3),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0x88FFF6C7)),
          borderRadius: BorderRadius.circular(radius - 3),
        ),
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

class HarborFinalButton extends StatelessWidget {
  const HarborFinalButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.actionKey,
    this.colors = HarborFinalPalette.blue,
    this.foreground = HarborFinalPalette.cream,
    this.fontSize = 16,
    this.height = 48,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Key? actionKey;
  final List<Color> colors;
  final Color foreground;
  final double fontSize, height;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: HarborFinalPalette.frame(
      onPressed == null ? HarborFinalPalette.disabled : colors,
      radius: 26,
      shadow: onPressed != null,
    ),
    child: Padding(
      padding: const EdgeInsets.all(3),
      child: FilledButton(
        key: actionKey,
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: foreground,
          disabledForegroundColor: HarborFinalPalette.cream,
          minimumSize: Size(48, height),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(23),
            side: const BorderSide(color: Color(0x99FFF3C8)),
          ),
          textStyle: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            shadows: const [
              Shadow(color: Color(0x44000000), offset: Offset(0, 1)),
            ],
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 24),
              const SizedBox(width: 8),
              Container(width: 1, height: 25, color: const Color(0x55FFF1C6)),
              const SizedBox(width: 8),
            ],
            Expanded(child: Text(label, textAlign: TextAlign.center)),
          ],
        ),
      ),
    ),
  );
}

/// Light disc with explicit foreground: never inherits the cream-on-cream
/// icon style from a route's theme.
class HarborFinalCircle extends StatelessWidget {
  const HarborFinalCircle({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 48,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: HarborFinalPalette.paper,
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x5500192B),
            offset: Offset(0, 3),
            blurRadius: 3,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon, size: 25),
          style: IconButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            foregroundColor: HarborFinalPalette.ink,
            disabledForegroundColor: const Color(0xFF71828B),
            padding: EdgeInsets.zero,
            side: const BorderSide(color: HarborFinalPalette.gold, width: 2),
            shape: const CircleBorder(),
          ),
        ),
      ),
    ),
  );
}

class HarborFinalProgress extends StatelessWidget {
  const HarborFinalProgress({
    required this.value,
    this.complete = false,
    super.key,
  });
  final double value;
  final bool complete;
  @override
  Widget build(BuildContext context) => Semantics(
    value: '${(value.clamp(0.0, 1.0) * 100).round()}%',
    child: Container(
      height: 13,
      decoration: BoxDecoration(
        color: const Color(0xFFBAC3C5),
        border: Border.all(color: const Color(0xFFFFF4DA)),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(1),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: value.clamp(0.0, 1.0).toDouble(),
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: complete
                      ? HarborFinalPalette.green
                      : HarborFinalPalette.yellow,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
