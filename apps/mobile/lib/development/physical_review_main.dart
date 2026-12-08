// Separate technical launch target. Never writes player progress or replaces
// the app's existing Journey/Endless routes.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../application/harbor_session.dart';
import '../presentation/localization.dart';
import '../presentation/prototype/dense_harbor_screen.dart';
import '../presentation/theme/app_theme.dart';
import 'dense_arena_levels.dart';
import 'physical_development_content.dart';

void main() {
  const endless = bool.fromEnvironment('PHYSICAL_ENDLESS');
  const holding = !bool.fromEnvironment('PHYSICAL_DIRECT');
  const manualBalance = !bool.fromEnvironment('PHYSICAL_LEGACY_BALANCE');
  const liveRenewal = bool.fromEnvironment('PHYSICAL_LIVE_RENEWAL');
  const earlyRenewal = bool.fromEnvironment('PHYSICAL_EARLY_RENEWAL');
  const mystery = bool.fromEnvironment('PHYSICAL_MYSTERY_FLOW');
  const advancedMystery = bool.fromEnvironment('PHYSICAL_ADVANCED_MYSTERY');
  const rolling = bool.fromEnvironment('PHYSICAL_ROLLING_RENEWAL');
  const dynamicContent = bool.fromEnvironment('PHYSICAL_DYNAMIC_CONTENT');
  const stage = int.fromEnvironment('PHYSICAL_STAGE');
  const layoutVariant = int.fromEnvironment('PHYSICAL_LAYOUT_VARIANT');
  const advancedDynamic = bool.fromEnvironment('PHYSICAL_ADVANCED_DYNAMIC');
  final configuration = advancedDynamic
      ? (endless
            ? PhysicalDevelopmentContent.advancedDynamicEndless(
                holding: holding,
                manualBalance: manualBalance,
              )
            : PhysicalDevelopmentContent.advancedDynamicJourney(
                stage: stage,
                layoutVariant: layoutVariant,
                holding: holding,
                manualBalance: manualBalance,
              ).configuration)
      : dynamicContent
      ? (endless
            ? PhysicalDevelopmentContent.dynamicEndless()
            : PhysicalDevelopmentContent.dynamicJourney(stage: stage)
                  .configuration)
      : mystery && !advancedMystery && !rolling
      ? PhysicalDevelopmentContent.mysteryFlow().configuration
      : endless
      ? PhysicalDevelopmentContent.endless(
          holding: holding,
          manualBalance: manualBalance,
          liveRenewal:
              liveRenewal || earlyRenewal || advancedMystery || rolling,
          earlyRenewal: earlyRenewal || advancedMystery || rolling,
          mysteryCargo: advancedMystery || rolling,
          rollingRenewal: rolling,
        )
      : PhysicalDevelopmentContent.journey(
          holding: holding,
          manualBalance: manualBalance,
          mysteryCargo: advancedMystery,
        ).configuration;
  runApp(
    MaterialApp(
      theme: AppTheme.light,
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: _PhysicalReviewHost(configuration: configuration),
    ),
  );
}

class _PhysicalReviewHost extends StatefulWidget {
  const _PhysicalReviewHost({required this.configuration});
  final GameConfiguration configuration;

  @override
  State<_PhysicalReviewHost> createState() => _PhysicalReviewHostState();
}

class _PhysicalReviewHostState extends State<_PhysicalReviewHost> {
  int _run = 0;

  @override
  Widget build(BuildContext context) => _PhysicalReview(
    key: ValueKey(_run),
    configuration: widget.configuration,
    run: _run,
    onRestart: () => setState(() => _run++),
  );
}

class _PhysicalReview extends StatefulWidget {
  const _PhysicalReview({
    required this.configuration,
    required this.run,
    required this.onRestart,
    super.key,
  });
  final GameConfiguration configuration;
  final int run;
  final VoidCallback onRestart;

  @override
  State<_PhysicalReview> createState() => _PhysicalReviewState();
}

class _PhysicalReviewState extends State<_PhysicalReview> {
  late final HarborSession _session;
  late DenseArenaLevel _level;

  @override
  void initState() {
    super.initState();
    final config = widget.configuration;
    final journal = config.endless == null
        ? null
        : EndlessJournal(
            initialConfiguration: config,
            sessionId: EntityId('physical-review-${widget.run}'),
          );
    _session = HarborSession(
      configuration: config,
      endlessJournal: journal,
      autoTick: false,
    );
    _level = PhysicalDevelopmentContent.level(_session.state.configuration);
  }

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _session,
    builder: (context, _) {
      final current = _session.state.configuration;
      if (!identical(current, _level.configuration)) {
        _level = PhysicalDevelopmentContent.level(current);
      }
      return DenseHarborScreen(
        level: _level,
        session: _session,
        developmentTools: true,
        onJourneyRestart: widget.onRestart,
      );
    },
  );
}
