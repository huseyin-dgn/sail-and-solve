// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../localization.dart';
import '../theme/app_theme.dart';
import '../widgets/components.dart';
import '../widgets/harbor_illustration.dart';
import '../widgets/local_actions.dart';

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
      HarborView view,
      IconData icon,
      Color color,
    })
  >
  get _steps => [
    (
      title: context.l10n.onboardingTrainTitle,
      description: context.l10n.onboardingTrainDescription,
      view: HarborView.train,
      icon: Icons.train_rounded,
      color: AppColors.sun,
    ),
    (
      title: context.l10n.onboardingStorageTitle,
      description: context.l10n.onboardingStorageDescription,
      view: HarborView.storage,
      icon: Icons.inventory_2_outlined,
      color: AppColors.coral,
    ),
    (
      title: context.l10n.onboardingShipTitle,
      description: context.l10n.onboardingShipDescription,
      view: HarborView.ship,
      icon: Icons.directions_boat_rounded,
      color: AppColors.green,
    ),
    (
      title: context.l10n.onboardingRouteTitle,
      description: context.l10n.onboardingRouteDescription,
      view: HarborView.route,
      icon: Icons.route_rounded,
      color: AppColors.sun,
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
    body: OceanBackground(
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
                  child: Row(
                    children: [
                      const AppBackButton(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          context.l10n.guideHeading,
                          style: const TextStyle(
                            fontSize: 12,
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(context.l10n.skip),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _steps.length,
                    onPageChanged: (value) => setState(() => _index = value),
                    itemBuilder: (context, index) {
                      final step = _steps[index];
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            InfoChip(
                              context.l10n.onboardingBadge(index + 1),
                              icon: step.icon,
                              color: step.color,
                            ),
                            HarborIllustration(view: step.view, height: 250),
                            GameCard(
                              child: Column(
                                children: [
                                  Text(
                                    step.title,
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium,
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    step.description,
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyLarge,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  child: Column(
                    children: [
                      Semantics(
                        label: context.l10n.onboardingStep(
                          _index + 1,
                          _steps.length,
                        ),
                        liveRegion: true,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            _steps.length,
                            (index) => AnimatedContainer(
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 180),
                              width: index == _index ? 28 : 8,
                              height: 8,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                color: index == _index
                                    ? AppColors.ink
                                    : AppColors.paper,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      PrimaryButton(
                        label: _index == _steps.length - 1
                            ? context.l10n.readyContinue
                            : context.l10n.continueLabel,
                        onPressed: _next,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
