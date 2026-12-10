import 'dart:math' as math;

// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'premium_ui.dart';

/// Independent welcome layout: one offline artwork, live localized controls.
/// Landscape and large accessibility text can scroll without shrinking targets.
class WelcomeLanding extends StatelessWidget {
  const WelcomeLanding({
    required this.header,
    required this.controls,
    super.key,
  });

  static const artwork = 'assets/art/sail_solve_welcome.webp';
  final Widget header;
  final List<Widget> controls;

  int _decodeWidth(double width, double height, double dpr) {
    final pixels = math.max(width, height * 941 / 1671) * dpr;
    if (pixels <= 512) return 512;
    if (pixels <= 768) return 768;
    return 941;
  }

  ThemeData _controlsTheme(BuildContext context) {
    final theme = Theme.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    const textStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
    return theme.copyWith(
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFFE6B96F),
          foregroundColor: const Color(0xFF102B3C),
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          textStyle: textStyle.copyWith(fontWeight: FontWeight.w700),
          shape: shape,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: const Color(0xF217374D),
          foregroundColor: const Color(0xFFF5F2EB),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          textStyle: textStyle,
          side: const BorderSide(color: Color(0xFF7793A5)),
          shape: shape,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xE619384D),
          foregroundColor: const Color(0xFFF5F2EB),
          minimumSize: const Size(48, 48),
          shape: const CircleBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PremiumPalette.background,
    body: LayoutBuilder(
      builder: (context, bounds) {
        final width = math.min(
          bounds.maxWidth,
          math.min(560.0, math.max(320.0, bounds.maxHeight * .66)),
        );
        final height = math.max(bounds.maxHeight, width * 1.68);
        final side = math.max(16.0, width * .085);
        final top = MediaQuery.paddingOf(context).top;
        return Center(
          child: SizedBox(
            key: const ValueKey('harbor-portrait-stage'),
            width: width,
            height: bounds.maxHeight,
            child: ClipRect(
              child: SingleChildScrollView(
                key: const ValueKey('harbor-landing-scroll'),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: height),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: Semantics(
                            image: true,
                            label: 'Sail & Solve',
                            child: Image.asset(
                              artwork,
                              key: const ValueKey('full-bleed-harbor-art'),
                              fit: BoxFit.cover,
                              alignment: Alignment.topCenter,
                              cacheWidth: _decodeWidth(
                                width,
                                height,
                                MediaQuery.devicePixelRatioOf(context),
                              ),
                              excludeFromSemantics: true,
                              filterQuality: FilterQuality.low,
                              errorBuilder: (context, error, stack) =>
                                  const ColoredBox(
                                    color: PremiumPalette.background,
                                    child: Align(
                                      alignment: Alignment(0, -.65),
                                      child: PremiumBrand(),
                                    ),
                                  ),
                            ),
                          ),
                        ),
                      ),
                      SafeArea(
                        child: Theme(
                          data: _controlsTheme(context),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              side,
                              8,
                              side,
                              math.max(16.0, height * .07),
                            ),
                            child: SizedBox(
                              width: double.infinity,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Align(
                                    alignment: Alignment.topRight,
                                    child: header,
                                  ),
                                  SizedBox(
                                    height: math.max(
                                      12.0,
                                      height * .48 - 56 - top,
                                    ),
                                  ),
                                  ...controls,
                                ],
                              ),
                            ),
                          ),
                        ),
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
  );
}
