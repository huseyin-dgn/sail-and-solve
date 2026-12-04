// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'dart:math' as math;

// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../localization.dart';
import '../theme/app_theme.dart';
import 'harbor_stage.dart';

/// Full-bleed portrait harbor scene. All controls are ordinary Flutter widgets.
/// At narrow viewports and large text scales the content remains scrollable.
class HarborLanding extends StatelessWidget {
  const HarborLanding({
    required this.header,
    required this.controls,
    this.welcome = false,
    super.key,
  });

  final Widget header;
  final List<Widget> controls;
  final bool welcome;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF073653),
    body: LayoutBuilder(
      builder: (context, viewport) {
        final width = harborStageWidth(viewport);
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final top = MediaQuery.paddingOf(context).top;
        final bottom = MediaQuery.paddingOf(context).bottom;
        final heroHeight =
            width * (welcome ? 1.11 : 1.22) +
            math.max(0.0, (scale - 1) * 66) +
            top;
        final horizontal = math.max(16.0, width * .09);
        return Center(
          child: SizedBox(
            key: const ValueKey('harbor-portrait-stage'),
            width: width,
            height: viewport.maxHeight,
            child: ColoredBox(
              color: const Color(0xFF007EAE),
              child: SingleChildScrollView(
                key: const ValueKey('harbor-landing-scroll'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(minHeight: heroHeight),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: ExcludeSemantics(
                              child: Image.asset(
                                'assets/art/landing_menu_hero.webp',
                                key: const ValueKey('full-bleed-harbor-art'),
                                fit: BoxFit.fill,
                                filterQuality: FilterQuality.medium,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: width,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(14, top + 8, 14, 0),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (!welcome) header,
                                  if (!welcome) const SizedBox(height: 6),
                                  SizedBox(
                                    width: width * (welcome ? .78 : .69),
                                    height: width * (welcome ? .39 : .34),
                                    child: Semantics(
                                      image: true,
                                      label: 'Sail & Solve',
                                      child: ExcludeSemantics(
                                        child: Image.asset(
                                          'assets/art/brand.png',
                                          key: const ValueKey('sail-brand-art'),
                                          fit: BoxFit.contain,
                                          filterQuality: FilterQuality.high,
                                        ),
                                      ),
                                    ),
                                  ),
                                  _HarborRibbon(
                                    text: welcome
                                        ? context.l10n.gameCategory
                                        : context.l10n.yourHarbor,
                                  ),
                                  // Intrinsic content height may grow; reserve
                                  // space for the illustration rather than clip
                                  // the player's name at large text scales.
                                  SizedBox(
                                    height: width * (welcome ? .50 : .49),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (welcome)
                            Positioned(top: top + 8, right: 12, child: header),
                        ],
                      ),
                    ),
                    Stack(
                      children: [
                        Positioned.fill(
                          child: ExcludeSemantics(
                            child: Image.asset(
                              'assets/art/landing_ocean.webp',
                              fit: BoxFit.fill,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                        ),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: math.max(
                              0.0,
                              viewport.maxHeight - heroHeight,
                            ),
                          ),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              horizontal,
                              8,
                              horizontal,
                              bottom + 46,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisSize: MainAxisSize.min,
                              children: controls,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _HarborRibbon extends StatelessWidget {
  const _HarborRibbon({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFEBA2), Color(0xFFFFC73A)],
      ),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFFFF1AC), width: 1.5),
      boxShadow: const [
        BoxShadow(color: Color(0xFFBA7400), offset: Offset(0, 3)),
        BoxShadow(
          color: Color(0x55003557),
          offset: Offset(0, 5),
          blurRadius: 7,
        ),
      ],
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: AppColors.ink,
          fontSize: 15,
          fontWeight: FontWeight.w900,
          letterSpacing: .4,
        ),
      ),
    ),
  );
}

/// White copy on the sea with an opaque dark backing for legibility.
class LandingNote extends StatelessWidget {
  const LandingNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xD9073653),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 12),
      ),
    ),
  );
}
