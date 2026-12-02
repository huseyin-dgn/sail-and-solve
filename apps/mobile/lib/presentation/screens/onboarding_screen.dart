// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../localization.dart';
import '../theme/app_theme.dart';
import '../widgets/components.dart';
import '../widgets/harbor_stage.dart';
import '../widgets/local_actions.dart';
import '../widgets/voyage_page.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;
  List<
    ({
      String title,
      String description,
      String artwork,
      IconData icon,
      Color color,
    })
  >
  get _steps => [
    (
      title: context.l10n.onboardingTrainTitle,
      description: context.l10n.onboardingTrainDescription,
      artwork: 'assets/art/guide_train_scene.webp',
      icon: Icons.train_rounded,
      color: AppColors.sun,
    ),
    (
      title: context.l10n.onboardingStorageTitle,
      description: context.l10n.onboardingStorageDescription,
      artwork: 'assets/art/guide_storage_scene.webp',
      icon: Icons.inventory_2_outlined,
      color: AppColors.green,
    ),
    (
      title: context.l10n.onboardingShipTitle,
      description: context.l10n.onboardingShipDescription,
      artwork: 'assets/art/guide_ship_scene.webp',
      icon: Icons.directions_boat_rounded,
      color: const Color(0xFFC7B6FF),
    ),
    (
      title: context.l10n.onboardingRouteTitle,
      description: context.l10n.onboardingRouteDescription,
      artwork: 'assets/art/guide_route_scene.webp',
      icon: Icons.route_rounded,
      color: AppColors.coral,
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (_index == _steps.length - 1) {
      final saved = await runLocalAction(
        context,
        AppScope.of(context).completeOnboarding,
      );
      if (saved && mounted) Navigator.pop(context);
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(_index + 1);
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF073653),
    body: LayoutBuilder(
      builder: (context, viewport) => Center(
        child: SizedBox(
          width: harborStageWidth(viewport),
          height: viewport.maxHeight,
          child: ClipRect(
            child: PageView.builder(
              controller: _controller,
              itemCount: _steps.length,
              onPageChanged: (value) => setState(() => _index = value),
              itemBuilder: (context, index) {
                final step = _steps[index];
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    ExcludeSemantics(
                      child: Image.asset(
                        step.artwork,
                        key: ValueKey('guide-scene-$index'),
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                    SafeArea(
                      child: LayoutBuilder(
                        builder: (context, bounds) {
                          // Reserve a minimum illustration area, then use the
                          // remaining height above the panel. The caption stays
                          // over the lower water area instead of the train/ship.
                          // Short screens and large text can still scroll.
                          final artSpace = (bounds.maxWidth * .80)
                              .clamp(96.0, 350.0).toDouble();
                          final gap = bounds.maxHeight < 480
                              ? 96.0
                              : artSpace.clamp(0.0, bounds.maxHeight * .34)
                                  .toDouble();
                          final captionBottomGap = bounds.maxHeight < 480
                              ? 12.0
                              : (bounds.maxHeight * .055)
                                  .clamp(18.0, 48.0).toDouble();
                          return SingleChildScrollView(
                            key: PageStorageKey('guide-scroll-$index'),
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: (bounds.maxHeight - 28)
                                    .clamp(0.0, double.infinity).toDouble(),
                              ),
                              child: IntrinsicHeight(
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        const AppBackButton(),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            context.l10n.guideHeading,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                              shadows: [Shadow(
                                                color: Color(0xAA073653),
                                                offset: Offset(0, 2),
                                                blurRadius: 3,
                                              )],
                                            ),
                                          ),
                                        ),
                                        TextButton(
                                          style: TextButton.styleFrom(
                                            foregroundColor: Colors.white,
                                            textStyle: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          onPressed: () => Navigator.pop(context),
                                          child: Text(context.l10n.skip),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: step.color,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(step.icon, size: 18,
                                              color: AppColors.ink),
                                          const SizedBox(width: 7),
                                          Flexible(
                                            child: Text(
                                              context.l10n.onboardingBadge(index + 1),
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.ink,
                                                height: 1.2,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(height: gap),
                                    const Spacer(),
                                    VoyagePanel(
                                      padding: 16,
                                      child: Column(
                                        children: [
                                          Text(
                                            step.title,
                                            textAlign: TextAlign.center,
                                            style: Theme.of(context)
                                                .textTheme.headlineMedium?.copyWith(
                                                  fontSize: 21,
                                                  height: 1.18,
                                                ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            step.description,
                                            textAlign: TextAlign.center,
                                            style: Theme.of(context)
                                                .textTheme.bodyLarge?.copyWith(
                                                  fontSize: 14,
                                                  height: 1.4,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(height: captionBottomGap),
                                    const SizedBox(height: 14),
                                    Semantics(
                                      label: context.l10n.onboardingStep(
                                        index + 1, _steps.length),
                                      liveRegion: true,
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: List.generate(
                                          _steps.length,
                                          (dot) => Container(
                                            width: dot == index ? 13 : 9,
                                            height: dot == index ? 13 : 9,
                                            margin: const EdgeInsets.symmetric(horizontal: 4),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: dot == index
                                                  ? AppColors.sun
                                                  : AppColors.paper,
                                              border: Border.all(color: Colors.white),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    PrimaryButton(
                                      label: index == _steps.length - 1
                                          ? context.l10n.readyContinue
                                          : context.l10n.continueLabel,
                                      onPressed: _next,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}
