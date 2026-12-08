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
import '../widgets/premium_ui.dart';
import 'geographic_chart.dart';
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

      return Theme(
        data: PremiumTheme.data,
        child: PremiumPage(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Journey',
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(color: PremiumPalette.text),
              ),
              const SizedBox(height: 6),
              Text(
                p.tr ? 'Liman koleksiyonu' : 'Port collection',
                style: const TextStyle(
                  color: PremiumPalette.gold,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 12),
              PremiumPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AspectRatio(
                      aspectRatio: 2,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          key: ValueKey('journey-world-overview'),
                          painter: GeographicChart(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${campaign.levels.where((l) => campaign.completed(progress, l)).length}/${campaign.levels.length}',
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      p.tr
                          ? 'Gerçek coğrafya · Temsili oyun rotaları'
                          : 'Real geography · Illustrative game routes',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: PremiumPalette.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              for (final port in campaign.ports) ...[
                _PortCollectionCard(
                  key: ValueKey(port.id.value),
                  title: p.t(port.nameKey),
                  region: oceanRegionName(port.order, p.tr),
                  order: port.order,
                  completed: campaign
                      .levelsInPort(port.id)
                      .where((l) => campaign.completed(progress, l))
                      .length,
                  total: campaign.levelsInPort(port.id).length,
                  onStart: accessible(port) ? () => open(port) : null,
                  label: p.t(
                    accessible(port) ? 'journeyOpen' : 'journeyLocked',
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextButton.icon(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const Dialog(
                    child: SingleChildScrollView(
                      child: DevelopmentLevelEntry(),
                    ),
                  ),
                ),
                icon: const Icon(Icons.science_outlined),
                label: Text(
                  p.tr ? 'Geliştirme örnekleri' : 'Development examples',
                ),
              ),
            ],
          ),
        ),
      );
    } on JourneyDataException {
      return ChapterSelectionScreen(subtitle: p.t('journeyDataError'));
    }
  }
}

class _PortCollectionCard extends StatelessWidget {
  const _PortCollectionCard({
    required this.title,
    required this.region,
    required this.order,
    required this.completed,
    required this.total,
    required this.onStart,
    required this.label,
    super.key,
  });
  final String title, region, label;
  final int order, completed, total;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) => PremiumPanel(
    padding: 12,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(
            'assets/art/port_scene_${order % 4 + 1}.webp',
            height: 116,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                '${order + 1}. $title',
                style: const TextStyle(
                  color: PremiumPalette.text,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(
              onStart == null
                  ? Icons.lock_outline_rounded
                  : Icons.anchor_rounded,
              color: PremiumPalette.gold,
            ),
          ],
        ),
        Text(region, style: const TextStyle(color: PremiumPalette.muted)),
        const SizedBox(height: 10),
        LinearProgressIndicator(value: total == 0 ? 0 : completed / total),
        const SizedBox(height: 5),
        Text('$completed/$total', textAlign: TextAlign.end),
        const SizedBox(height: 8),
        FilledButton(onPressed: onStart, child: Text(label)),
      ],
    ),
  );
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
        region: port.order,
        subtitle: '${p.t(port.nameKey)} · ${oceanRegionName(port.order, p.tr)}',
        onPrevious: current > 0 || index > 0 ? previous : null,
        onNext: current + 1 < pages || index + 1 < ports.length ? next : null,
        navigation: Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: PremiumPalette.panel,
            border: Border.all(color: PremiumPalette.line),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                key: const ValueKey('pro04-port-previous'),
                style: TextButton.styleFrom(
                  foregroundColor: PremiumPalette.gold,
                  disabledForegroundColor: PremiumPalette.muted,
                ),
                onPressed: current > 0 || index > 0 ? previous : null,
                icon: const Icon(Icons.chevron_left),
                label: Text(p.tr ? 'Geri' : 'Previous'),
              ),
              Text(
                '${index + 1}/${ports.length} · ${current + 1}/$pages',
                style: const TextStyle(
                  color: PremiumPalette.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
              TextButton.icon(
                key: const ValueKey('pro04-port-next'),
                style: TextButton.styleFrom(
                  foregroundColor: PremiumPalette.gold,
                  disabledForegroundColor: PremiumPalette.muted,
                ),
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
