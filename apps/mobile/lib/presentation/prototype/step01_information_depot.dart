// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// The gameplay header is the only permanent level information row.
class LevelInformationC extends StatelessWidget {
  const LevelInformationC({required this.header, super.key});
  final Widget header;
  @override
  Widget build(BuildContext context) => header;
}

class GameplayHeaderAD extends StatelessWidget {
  const GameplayHeaderAD({
    required this.title,
    required this.badge,
    required this.information,
    required this.actions,
    this.compact = false,
    super.key,
  });
  final Widget title, information;
  final String? badge;
  final List<Widget> actions;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final landscape = size.width > size.height;
    final shortPortrait = !landscape && size.height < 740;
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
    final titleHeight = largeText ? 64.0 : 48.0;
    final baseHeight = landscape
        ? 96.0
        : shortPortrait
        ? 92.0
        : size.width < 600
        ? 112.0
        : 128.0;
    final bridgeHeight = baseHeight < titleHeight + 44
        ? titleHeight + 44
        : baseHeight;
    Widget badgePill() => Container(
      key: const ValueKey('gameplay-level-badge-pill'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFE9A0), Color(0xFFE8BA51)],
        ),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0xFFAA7C2F)),
      ),
      child: Text(
        badge!,
        key: const ValueKey('gameplay-level-badge'),
        style: const TextStyle(
          fontFamily: 'Roboto',
          color: Color(0xFF173B55),
          fontSize: 12,
          height: 1.05,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
    if (compact) {
      final scaler = MediaQuery.textScalerOf(context);
      final height = (scaler.scale(16) * 1.15 + scaler.scale(12) * 1.05 + 8)
          .clamp(48.0, double.infinity);
      final text = title is Text ? title as Text : null;
      return SizedBox(
        key: const ValueKey('gameplay-control-center'),
        height: height,
        child: Row(
          children: [
            SizedBox(width: 44, height: 44, child: information),
            Expanded(
              child: Container(
                key: const ValueKey('gameplay-port-heading'),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: ShapeDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF29759A), Color(0xFF06213F)],
                  ),
                  shape: BeveledRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: const BorderSide(color: Color(0xFFFFD260), width: 2),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.anchor_rounded,
                              size: 16,
                              color: Color(0xFFFFD260),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: text == null
                                  ? title
                                  : Text(
                                      text.data ?? '',
                                      key: text.key,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: text.style?.copyWith(fontSize: 16),
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (badge != null)
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: badgePill(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            for (final action in actions)
              SizedBox(width: 44, height: 44, child: action),
          ],
        ),
      );
    }
    return SizedBox(
      key: const ValueKey('gameplay-control-center'),
      height: bridgeHeight,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/art/gameplay_final/bridge.webp'),
            fit: BoxFit.cover,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              right: 0,
              child: SizedBox(width: 44, height: 44, child: information),
            ),
            if (actions.length > 1)
              Positioned(
                top: 0,
                right: 44,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final action in actions.take(actions.length - 1))
                      SizedBox(width: 44, height: 44, child: action),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                height: titleHeight,
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        key: const ValueKey('gameplay-port-heading'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: ShapeDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF29759A), Color(0xFF06213F)],
                          ),
                          shape: BeveledRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: const BorderSide(
                              color: Color(0xFFFFD260),
                              width: 2,
                            ),
                          ),
                        ),
                        child: LayoutBuilder(
                          builder: (context, bounds) {
                            final text = title is Text ? title as Text : null;
                            final direction = Directionality.of(context);
                            final scaler = MediaQuery.textScalerOf(context);
                            double measure(String value, TextStyle style) =>
                                (TextPainter(
                                  text: TextSpan(text: value, style: style),
                                  textDirection: direction,
                                  textScaler: scaler,
                                )..layout()).width;
                            final titleWidth = text == null
                                ? bounds.maxWidth
                                : measure(
                                    text.data ?? '',
                                    DefaultTextStyle.of(context).style
                                        .merge(text.style),
                                  );
                            final badgeWidth = badge == null
                                ? 0
                                : measure(
                                        badge!,
                                        const TextStyle(
                                          fontFamily: 'Roboto',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ) +
                                      18;
                            final stacked =
                                badge != null &&
                                titleWidth + badgeWidth + 36 > bounds.maxWidth;
                            final name = Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.anchor_rounded,
                                  size: 18,
                                  color: Color(0xFFFFD260),
                                ),
                                const SizedBox(width: 5),
                                Flexible(child: title),
                              ],
                            );
                            if (stacked)
                              return Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    flex: 3,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: name,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Flexible(
                                    flex: 2,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: badgePill(),
                                    ),
                                  ),
                                ],
                              );
                            return Row(
                              children: [
                                Expanded(
                                  child: Center(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: name,
                                    ),
                                  ),
                                ),
                                if (badge != null) ...[
                                  const SizedBox(width: 10),
                                  badgePill(),
                                ],
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                    SizedBox(width: 44, height: 44, child: actions.last),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Design B: full-size empty wells, also shared by the live cargo cells.
class DepotSlotB extends StatelessWidget {
  const DepotSlotB({this.child, super.key});
  final Widget? child;
  @override
  Widget build(BuildContext context) => Container(
    width: 54,
    height: 44,
    margin: const EdgeInsets.symmetric(horizontal: 3),
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFE2C28A), Color(0xFFFFF4D8)],
      ),
      border: Border.all(
        color: child == null
            ? const Color(0xFFBE9658)
            : const Color(0xFF547E85),
        width: 1.5,
      ),
      boxShadow: const [
        BoxShadow(color: Color(0x66FFFFFF), offset: Offset(0, 1)),
        BoxShadow(
          color: Color(0x22936C32),
          offset: Offset(0, -1),
          blurRadius: 2,
        ),
      ],
    ),
    child: child,
  );
}
