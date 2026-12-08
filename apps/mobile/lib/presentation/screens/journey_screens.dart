// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_content/content_pack.dart';
import 'package:game_core/game_core.dart';

import '../../application/app_session.dart';
import '../../application/journey_controller.dart';
import '../../development/beta_campaign.dart';
import '../../development/dense_arena_levels.dart';
import '../../development/generated_arena_level.dart';
import '../../development/physical_content_routing.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../prototype/dense_harbor_screen.dart';
import '../prototype/development_level_entry.dart';
import '../prototype/harbor_scene_style.dart';
import '../prototype/prototype_l10n.dart';
import '../widgets/player_progression_widgets.dart';
import 'island_journey_route.dart';
import 'mode_screens.dart';

class JourneyMapScreen extends StatelessWidget {
  const JourneyMapScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final campaign = PhysicalContentRouting.campaign(),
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

      return IslandJourneyRoute(
        subtitle: p.t('journeyDevelopment'),
        levels: [
          for (final level in campaign.levels)
            ChapterSummary(
              id: level.id.value,
              title: p.t(level.nameKey),
              displayNumber: level.order + 1,
              completed: campaign.completed(progress, level),
              bestStars: progress.bestStars(level),
              levelVersion: level.version,
              description: p.t(
                campaign.completed(progress, level)
                    ? 'journeyCompleted'
                    : campaign.unlocked(progress, level.id)
                    ? 'journeyOpen'
                    : 'journeyLocked',
              ),
              actionLabel: p.t(
                campaign.unlocked(progress, level.id)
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
        portShortcuts: [
          for (final port in campaign.ports)
            ChapterSummary(
              id: port.id.value,
              title: p.t(port.nameKey),
              completed: campaign
                  .levelsInPort(port.id)
                  .every((level) => campaign.completed(progress, level)),
              displayNumber: port.order + 1,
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
  const JourneyLevelsScreen({required this.port, this.page = 0, super.key});
  final JourneyPort port;
  final int page;
  static const _pageSize = 8;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context),
        campaign = PhysicalContentRouting.campaign(),
        p = PrototypeL10n(context);
    try {
      final progress = app.journeyProgress(campaign);
      final ports = campaign.ports;
      final index = ports.indexWhere((entry) => entry.id == port.id);
      final allLevels = campaign.levelsInPort(port.id);
      int pagesFor(JourneyPort entry) {
        final count = campaign.levelsInPort(entry.id).length;
        return count == 0 ? 1 : (count + _pageSize - 1) ~/ _pageSize;
      }

      final pages = pagesFor(port);
      final current = page.clamp(0, pages - 1).toInt();
      void browse(int nextPort, int nextPage) {
        if (nextPort < 0 || nextPort >= ports.length) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute<void>(
            builder: (_) =>
                JourneyLevelsScreen(port: ports[nextPort], page: nextPage),
          ),
        );
      }

      void previous() {
        if (current > 0) {
          browse(index, current - 1);
        } else if (index > 0) {
          browse(index - 1, pagesFor(ports[index - 1]) - 1);
        }
      }

      void next() {
        if (current + 1 < pages) {
          browse(index, current + 1);
        } else if (index + 1 < ports.length) {
          browse(index + 1, 0);
        }
      }

      return IslandJourneyRoute(
        subtitle: p.t(port.nameKey),
        onPrevious: current > 0 || index > 0 ? previous : null,
        onNext: current + 1 < pages || index + 1 < ports.length ? next : null,
        navigation: Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: const Color(0xE7F7EAD0),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                key: const ValueKey('pro04-port-previous'),
                onPressed: current > 0 || index > 0 ? previous : null,
                icon: const Icon(Icons.chevron_left),
                label: Text(p.tr ? 'Geri' : 'Previous'),
              ),
              Text(
                '${index + 1}/${ports.length} · ${current + 1}/$pages',
                style: const TextStyle(
                  color: Color(0xFF123C58),
                  fontWeight: FontWeight.w700,
                ),
              ),
              TextButton.icon(
                key: const ValueKey('pro04-port-next'),
                onPressed: current + 1 < pages || index + 1 < ports.length
                    ? next
                    : null,
                icon: const Icon(Icons.chevron_right),
                label: Text(p.tr ? 'İleri' : 'Next'),
              ),
            ],
          ),
        ),
        levels: [
          for (final level
              in allLevels.skip(current * _pageSize).take(_pageSize))
            ChapterSummary(
              id: level.id.value,
              title: p.t(level.nameKey),
              completed: campaign.completed(progress, level),
              bestStars: progress.bestStars(level),
              levelVersion: level.version,
              displayNumber: level.order + 1,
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
    this.remotePack,
    this.clock,
    this.autoTick = true,
    super.key,
  });
  final AppSession app;
  final ContentPack? remotePack;
  bool get beta => remotePack != null || levelId.value.startsWith('beta-v1/');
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
  final _remoteLevels = <EntityId, DenseArenaLevel>{};
  DenseArenaLevel _arena(EntityId id) {
    final pack = widget.remotePack;
    if (pack != null) {
      return _remoteLevels.putIfAbsent(
        id,
        () => verifiedGeneratedArena(
          pack.entries.firstWhere((e) => e.level.configuration.id == id).level,
        ),
      );
    }
    return widget.beta
        ? BetaCampaign.level(id)
        : PhysicalContentRouting.journeyLevel(id);
  }

  @override
  void initState() {
    super.initState();
    try {
      controller = JourneyController(
        app: widget.app,
        campaign:
            widget.remotePack?.campaign() ??
            (widget.beta
                ? BetaCampaign.catalog
                : PhysicalContentRouting.campaign()),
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
            level: _arena(level.id),
            journeyTitle:
                '${level.order + 1}. ${widget.beta ? context.l10n.betaLevel : p.t(level.nameKey)}',
            onJourneyRestart: () {
              if (c.saveStatus != JourneySaveStatus.saving &&
                  c.saveStatus != JourneySaveStatus.failed)
                c.restart();
            },
            onJourneyExit: exit,
            journeyResult: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(widget.beta ? context.l10n.betaLevel : p.t(level.nameKey)),
                PlayerSettlementSummary(
                  settlement: c.settlement,
                  saved: c.saveStatus == JourneySaveStatus.saved,
                ),
                if (c.starPresentation?.award case final award?)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: award.count > 0
                        ? HarborRatingStars(
                            key: const ValueKey('journey-stars'),
                            stars: award.count,
                            size: 27,
                          )
                        : Text(
                            p.tr ? 'Yıldızlar: 0/3' : 'Stars: 0/3',
                            key: const ValueKey('journey-stars'),
                          ),
                  ),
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
