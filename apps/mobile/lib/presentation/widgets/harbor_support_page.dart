// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../localization.dart';
import 'harbor_stage.dart';
import 'premium_ui.dart';

/// ART-06 palette, scoped to settings, help and about only.
abstract final class HarborSupportColors {
  static const sea = Color(0xFF062B40);
  static const deep = Color(0xFF041D2D);
  static const panel = Color(0xFF103548);
  static const gold = Color(0xFFE7BD70);
  static const text = Color(0xFFF1E8D8);
  static const muted = Color(0xFFB4C5CE);
}

// Construct the local theme once, not on preference or slider rebuilds.
final _supportTheme = _createSupportTheme();

ThemeData _createSupportTheme() {
  final base = PremiumTheme.data;
  return base.copyWith(
    colorScheme: base.colorScheme.copyWith(
      primary: HarborSupportColors.gold,
      onPrimary: HarborSupportColors.deep,
      secondary: HarborSupportColors.gold,
      surface: HarborSupportColors.panel,
      onSurface: HarborSupportColors.text,
      onSurfaceVariant: HarborSupportColors.muted,
      outline: HarborSupportColors.gold,
    ),
    dividerColor: Colors.transparent,
    scaffoldBackgroundColor: HarborSupportColors.deep,
    sliderTheme: const SliderThemeData(
      activeTrackColor: HarborSupportColors.gold,
      thumbColor: HarborSupportColors.gold,
      inactiveTrackColor: Color(0xFF284B60),
      trackHeight: 4,
    ),
  );
}

/// Reuses the existing menu panorama and brand; no new image or network load.
class HarborSupportPage extends StatelessWidget {
  const HarborSupportPage({
    required this.title,
    required this.icon,
    required this.child,
    this.subtitle,
    this.compactHeader = false,
    this.header,
    super.key,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget child;
  final bool compactHeader;
  final Widget? header;

  @override
  Widget build(BuildContext context) => Theme(
    data: _supportTheme,
    child: Scaffold(
      backgroundColor: HarborSupportColors.deep,
      body: LayoutBuilder(
        builder: (context, viewport) {
          final width = harborStageWidth(viewport);
          final inset = width < 360 ? 12.0 : 16.0;
          return Center(
            child: SizedBox(
              key: const ValueKey('harbor-page-stage'),
              width: width,
              height: viewport.maxHeight,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [HarborSupportColors.sea, HarborSupportColors.deep],
                  ),
                ),
                child: SafeArea(
                  child: SingleChildScrollView(
                    key: const PageStorageKey('harbor-support-scroll'),
                    padding: const EdgeInsets.only(top: 8, bottom: 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (header != null)
                          header!
                        else if (compactHeader)
                          _CaptainHeader(width: width, title: title, icon: icon)
                        else ...[
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: inset),
                            child: Row(
                              children: [
                                IconButton(
                                  tooltip: context.l10n.back,
                                  style: IconButton.styleFrom(
                                    foregroundColor: HarborSupportColors.gold,
                                    backgroundColor: HarborSupportColors.panel,
                                    minimumSize: const Size(48, 48),
                                    side: const BorderSide(
                                      color: HarborSupportColors.gold,
                                    ),
                                    shape: const CircleBorder(),
                                  ),
                                  onPressed: () => Navigator.maybePop(context),
                                  icon: const Icon(Icons.arrow_back_rounded),
                                ),
                                const Expanded(
                                  child: HarborSupportLogo(height: 66),
                                ),
                                const SizedBox(width: 48),
                              ],
                            ),
                          ),
                          _SupportHeader(
                            width: width,
                            inset: inset,
                            title: title,
                            subtitle: subtitle,
                            icon: icon,
                          ),
                        ],
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            inset,
                            compactHeader ? 8 : 16,
                            inset,
                            0,
                          ),
                          child: child,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

/// Compact illustrated header, used only by the captain profile and gallery.
/// The existing compact harbor header, also used by lazy Journey slivers.
class HarborCompactHeader extends StatelessWidget {
  const HarborCompactHeader({
    required this.width,
    required this.title,
    required this.icon,
    super.key,
  });
  final double width;
  final String title;
  final IconData icon;
  @override
  Widget build(BuildContext context) =>
      _CaptainHeader(width: width, title: title, icon: icon);
}

class _CaptainHeader extends StatelessWidget {
  const _CaptainHeader({
    required this.width,
    required this.title,
    required this.icon,
  });
  final double width;
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final requested = width * MediaQuery.devicePixelRatioOf(context);
    final decodeWidth = requested <= 512
        ? 512
        : requested <= 768
        ? 768
        : 941;
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/art/menu_day_harbor.webp',
                  key: const ValueKey('support-harbor-art'),
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  cacheWidth: decodeWidth,
                  filterQuality: FilterQuality.low,
                  excludeFromSemantics: true,
                  errorBuilder: (context, error, stackTrace) =>
                      const ColoredBox(color: HarborSupportColors.sea),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xAA041D2D),
                        Colors.transparent,
                        HarborSupportColors.sea,
                      ],
                      stops: [0, .48, 1],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  IconButton(
                    tooltip: context.l10n.back,
                    onPressed: () => Navigator.maybePop(context),
                    style: IconButton.styleFrom(
                      foregroundColor: HarborSupportColors.gold,
                      backgroundColor: HarborSupportColors.deep,
                      minimumSize: const Size(48, 48),
                      side: const BorderSide(color: HarborSupportColors.gold),
                    ),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const Expanded(child: HarborSupportLogo(height: 54)),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            SizedBox(height: (width * .12).clamp(32.0, 56.0).toDouble()),
            Stack(
              alignment: Alignment.center,
              children: [
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 20,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: Size.fromHeight(14),
                      painter: _CaptainRopePainter(),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: HarborSupportColors.deep,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: HarborSupportColors.gold,
                            width: 1.5,
                          ),
                        ),
                        child: Icon(
                          icon,
                          color: HarborSupportColors.gold,
                          size: 18,
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFFFF2D0), Color(0xFFE8B95F)],
                          ),
                          border: Border.all(
                            color: const Color(0xFFFFE6A2),
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 8,
                          ),
                          child: Semantics(
                            header: true,
                            child: Text(
                              title,
                              key: const ValueKey('support-page-title'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: HarborSupportColors.deep,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _CaptainRopePainter extends CustomPainter {
  const _CaptainRopePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final path = Path()
      ..moveTo(0, y)
      ..lineTo(size.width, y);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF976026)
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFE8B95F)
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    final twist = Paint()
      ..color = const Color(0xFFB17A35)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, y - 3), Offset(x + 4, y + 3), twist);
    }
  }

  @override
  bool shouldRepaint(covariant _CaptainRopePainter oldDelegate) => false;
}

class HarborSupportLogo extends StatelessWidget {
  const HarborSupportLogo({required this.height, super.key});
  final double height;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Center(
      child: Image.asset(
        'assets/art/brand.png',
        height: height,
        fit: BoxFit.contain,
        cacheWidth: 512,
        filterQuality: FilterQuality.low,
        semanticLabel: 'Sail & Solve',
        errorBuilder: (context, error, stackTrace) => const Text(
          'Sail & Solve',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: HarborSupportColors.text,
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
      ),
    ),
  );
}

class _SupportHeader extends StatelessWidget {
  const _SupportHeader({
    required this.width,
    required this.inset,
    required this.title,
    required this.icon,
    this.subtitle,
  });

  final double width, inset;
  final String title;
  final String? subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final requested = width * MediaQuery.devicePixelRatioOf(context);
    final decodeWidth = requested <= 512
        ? 512
        : requested <= 768
        ? 768
        : 941;
    final artHeight = width * .40;
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: artHeight,
          child: RepaintBoundary(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/art/menu_day_harbor.webp',
                  key: const ValueKey('support-harbor-art'),
                  fit: BoxFit.cover,
                  cacheWidth: decodeWidth,
                  filterQuality: FilterQuality.low,
                  excludeFromSemantics: true,
                  errorBuilder: (context, error, stackTrace) =>
                      const ColoredBox(color: HarborSupportColors.sea),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.transparent,
                        HarborSupportColors.sea,
                      ],
                      stops: [0, .75, 1],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(inset, artHeight - 28, inset, 0),
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 23),
                child: HarborSupportPanel(
                  padding: 16,
                  child: Column(
                    children: [
                      const SizedBox(height: 14),
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          key: const ValueKey('support-page-title'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: HarborSupportColors.text,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 5),
                        Text(subtitle!, textAlign: TextAlign.center),
                      ],
                    ],
                  ),
                ),
              ),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: HarborSupportColors.deep,
                  shape: BoxShape.circle,
                  border: Border.all(color: HarborSupportColors.gold, width: 2),
                ),
                child: Icon(icon, color: HarborSupportColors.gold, size: 27),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class HarborSupportPanel extends StatelessWidget {
  const HarborSupportPanel({required this.child, this.padding = 16, super.key});
  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) => Material(
    color: HarborSupportColors.panel,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: HarborSupportColors.gold),
    ),
    child: SizedBox(
      width: double.infinity,
      child: Padding(padding: EdgeInsets.all(padding), child: child),
    ),
  );
}

class HarborSupportHeading extends StatelessWidget {
  const HarborSupportHeading(this.title, {required this.icon, super.key});
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: HarborSupportColors.gold, size: 22),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            color: HarborSupportColors.gold,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );
}

/// Only mounts controls/answers when open. The caller's model remains the
/// source of truth, so collapsing never clears saved preferences.
class HarborSupportSection extends StatelessWidget {
  const HarborSupportSection({
    required this.title,
    required this.icon,
    required this.children,
    this.subtitle,
    super.key,
  });
  final String title;
  final IconData icon;
  final List<Widget> children;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => HarborSupportPanel(
    padding: 0,
    child: ExpansionTile(
      maintainState: false,
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      iconColor: HarborSupportColors.gold,
      collapsedIconColor: HarborSupportColors.gold,
      textColor: HarborSupportColors.text,
      collapsedTextColor: HarborSupportColors.text,
      expansionAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(duration: Duration(milliseconds: 140)),
      leading: Icon(icon, color: HarborSupportColors.gold, size: 26),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: const TextStyle(color: HarborSupportColors.muted),
            ),
      children: children,
    ),
  );
}

class HarborSupportAction extends StatelessWidget {
  const HarborSupportAction({
    required this.label,
    required this.onPressed,
    this.icon,
    this.leading,
    this.subtitle,
    this.captainStyle = false,
    super.key,
  });
  final String label;
  final String? subtitle;
  final IconData? icon;
  final Widget? leading;
  final VoidCallback onPressed;
  final bool captainStyle;

  @override
  Widget build(BuildContext context) {
    final button = OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: captainStyle
            ? Colors.transparent
            : HarborSupportColors.panel,
        foregroundColor: HarborSupportColors.text,
        side: const BorderSide(color: HarborSupportColors.gold),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        minimumSize: Size(48, captainStyle ? 48 : 56),
        padding: EdgeInsets.symmetric(
          horizontal: captainStyle ? 12 : 14,
          vertical: captainStyle ? 7 : 12,
        ),
      ),
      child: Row(
        children: [
          if (leading != null || icon != null) ...[
            leading ??
                Icon(
                  icon,
                  color: HarborSupportColors.gold,
                  size: captainStyle ? 28 : 26,
                ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: captainStyle ? 15 : null,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      color: HarborSupportColors.muted,
                      fontSize: captainStyle ? 11 : 13,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Icon(
            Icons.chevron_right_rounded,
            color: HarborSupportColors.gold,
          ),
        ],
      ),
    );
    if (!captainStyle) return button;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF154D63), Color(0xFF082E44)],
        ),
      ),
      child: button,
    );
  }
}
