// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/app_session.dart';
import '../../application/journey_controller.dart';
import '../../development/journey_campaign.dart';
import '../app_scope.dart';
import '../prototype/dense_harbor_screen.dart';
import '../prototype/development_level_entry.dart';
import '../prototype/prototype_l10n.dart';
import '../widgets/journey_route_art.dart';
import 'mode_screens.dart';

class JourneyMapScreen extends StatelessWidget {
  const JourneyMapScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final campaign = JourneyDevelopmentCampaign.catalog,
        app = AppScope.of(context),
        p = PrototypeL10n(context);
    try {
      final progress = app.journeyProgress(campaign);
      bool accessible(JourneyPort port) => campaign
          .levelsInPort(port.id)
          .any((l) => campaign.unlocked(progress, l.id));
      void open(JourneyPort port) {
        if (accessible(port))
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => JourneyLevelsScreen(port: port),
            ),
          );
      }

      return ChapterSelectionScreen(
        subtitle: p.t('journeyDevelopment'),
        overview: SizedBox(
          height: 240,
          child: JourneyRouteArt(
            portLabels: campaign.ports
                .map((port) => p.t(port.nameKey))
                .toList(),
            unlocked: campaign.ports.map(accessible).toList(),
            onPort: (i) => open(campaign.ports[i]),
          ),
        ),
        chapters: [
          for (final port in campaign.ports)
            ChapterSummary(
              id: port.id.value,
              title: p.t(port.nameKey),
              description:
                  '${campaign.levelsInPort(port.id).where((l) => campaign.completed(progress, l)).length}/${campaign.levelsInPort(port.id).length}',
              actionLabel: p.t(
                accessible(port) ? 'journeyOpen' : 'journeyLocked',
              ),
              onStart: accessible(port) ? () => open(port) : null,
            ),
        ],
        footer: const DevelopmentLevelEntry(),
      );
    } on JourneyDataException {
      return ChapterSelectionScreen(subtitle: p.t('journeyDataError'));
    }
  }
}

class JourneyLevelsScreen extends StatelessWidget {
  const JourneyLevelsScreen({required this.port, super.key});
  final JourneyPort port;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context),
        campaign = JourneyDevelopmentCampaign.catalog,
        p = PrototypeL10n(context);
    try {
      final progress = app.journeyProgress(campaign);
      return ChapterSelectionScreen(
        subtitle: '${p.t(port.nameKey)} - ${p.t('journeyDevelopment')}',
        chapters: [
          for (final level in campaign.levelsInPort(port.id))
            ChapterSummary(
              id: level.id.value,
              title: '${level.order + 1}. ${p.t(level.nameKey)}',
              description:
                  '${p.t(campaign.completed(progress, level)
                      ? 'journeyCompleted'
                      : campaign.unlocked(progress, level.id)
                      ? 'journeyOpen'
                      : 'journeyLocked')}${progress.bestMoves(level) == null ? '' : ' - ${p.t('journeyBest')}: ${progress.bestMoves(level)}'}',
              actionLabel: p.t(
                campaign.completed(progress, level)
                    ? 'restart'
                    : campaign.unlocked(progress, level.id)
                    ? 'journeyOpen'
                    : 'journeyLocked',
              ),
              onStart: campaign.unlocked(progress, level.id)
                  ? () => Navigator.pushNamed(
                      context,
                      '/journey-level',
                      arguments: level.id.value,
                    )
                  : null,
            ),
        ],
      );
    } on JourneyDataException {
      return ChapterSelectionScreen(subtitle: p.t('journeyDataError'));
    }
  }
}

class JourneyPlayScreen extends StatefulWidget {
  const JourneyPlayScreen({
    required this.app,
    required this.levelId,
    this.clock,
    this.autoTick = true,
    super.key,
  });
  final AppSession app;
  final EntityId levelId;
  final GameClock? clock;
  final bool autoTick;
  @override
  State<JourneyPlayScreen> createState() => _JourneyPlayScreenState();
}

class _JourneyPlayScreenState extends State<JourneyPlayScreen> {
  JourneyController? controller;
  Object? error;
  bool leaving = false;
  @override
  void initState() {
    super.initState();
    try {
      controller = JourneyController(
        app: widget.app,
        campaign: JourneyDevelopmentCampaign.catalog,
        levelId: widget.levelId,
        clock: widget.clock,
        autoTick: widget.autoTick,
      );
    } catch (e) {
      error = e;
    }
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  Future<void> exit() async {
    final c = controller;
    if (c != null &&
        (!c.harbor.state.isTerminal ||
            c.saveStatus != JourneySaveStatus.saved)) {
      c.harbor.pause();
      final p = PrototypeL10n(context);
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(p.t('journeyExit')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(p.t('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(p.t('journeyLevels')),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    if (mounted) {
      setState(() => leaving = true);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = controller, p = PrototypeL10n(context);
    if (c == null)
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(p.t('journeyLocked')),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(p.t('journeyLevels')),
                ),
              ],
            ),
          ),
        ),
      );
    return PopScope(
      canPop: leaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) exit();
      },
      child: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          if (!c.validOwner)
            return Scaffold(
              body: SafeArea(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(p.t('journeyProfileChanged')),
                      TextButton(
                        onPressed: exit,
                        child: Text(p.t('journeyLevels')),
                      ),
                    ],
                  ),
                ),
              ),
            );
          final level = c.launch.attempt.level;
          return DenseHarborScreen(
            key: ValueKey(c.harbor.state.sessionId),
            session: c.harbor,
            level: JourneyDevelopmentCampaign.level(level.id),
            journeyTitle: '${level.order + 1}. ${p.t(level.nameKey)}',
            onJourneyRestart: () {
              if (c.saveStatus != JourneySaveStatus.saving &&
                  c.saveStatus != JourneySaveStatus.failed)
                c.restart();
            },
            onJourneyExit: exit,
            journeyResult: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(p.t(level.nameKey)),
                if (c.harbor.configuration.timePolicy != null)
                  Text(
                    '${(c.harbor.state.activeElapsedMilliseconds / 1000).toStringAsFixed(1)} s',
                  ),
                Text(
                  p.t(switch (c.saveStatus) {
                    JourneySaveStatus.saving => 'journeySaving',
                    JourneySaveStatus.failed => 'journeySaveFailed',
                    JourneySaveStatus.saved => 'journeySaved',
                    _ => 'journeySaving',
                  }),
                ),
                if (c.saveStatus == JourneySaveStatus.failed)
                  TextButton(
                    key: const ValueKey('journey-retry-save'),
                    onPressed: c.retrySave,
                    child: Text(p.t('journeyRetry')),
                  ),
                if (c.next != null)
                  FilledButton(
                    key: const ValueKey('journey-next'),
                    onPressed: c.advance,
                    child: Text(p.t('journeyNext')),
                  ),
                if (c.saveStatus == JourneySaveStatus.saved &&
                    c.campaign.complete(c.progress))
                  Text(p.t('journeyFinished')),
              ],
            ),
          );
        },
      ),
    );
  }
}
