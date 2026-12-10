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
import '../journey/journey_geography.dart';
import '../journey/journey_region_screens.dart';
import '../localization.dart';
import '../prototype/dense_harbor_screen.dart';
import '../prototype/development_level_entry.dart';
import '../prototype/harbor_scene_style.dart';
import '../prototype/prototype_l10n.dart';
import '../widgets/harbor_support_page.dart';
import '../widgets/player_progression_widgets.dart';
import '../widgets/premium_ui.dart';
import 'geographic_chart.dart';
import 'island_journey_route.dart';
import 'mode_screens.dart';

class JourneyMapScreen extends StatefulWidget {
  const JourneyMapScreen({super.key});
  @override
  State<JourneyMapScreen> createState() => _JourneyMapScreenState();
}

class _JourneyMapScreenState extends State<JourneyMapScreen> {
  bool _opening = false;
  Future<void> _open(Widget screen) async {
    if (_opening) return;
    setState(() => _opening = true);
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (mounted) setState(() => _opening = false);
  }

  @override
  Widget build(BuildContext context) {
    final campaign = PhysicalContentRouting.campaign();
    final app = AppScope.of(context);
    final p = PrototypeL10n(context);
    try {
      final progress = app.journeyProgress(campaign);
      final regions = _journeyRegions(campaign);
      final completed = campaign.levels
          .where((level) => campaign.completed(progress, level))
          .length;
      final stars = campaign.levels.fold<int>(
        0,
        (sum, level) => sum + (progress.bestStars(level) ?? 0),
      );
      return HarborSupportPage(
        title: 'Journey',
        icon: Icons.explore_rounded,
        compactHeader: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              p.tr ? 'Liman koleksiyonu' : 'Port collection',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: HarborSupportColors.text,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            _RegionTotals(
              regions: regions.length,
              completed: completed,
              total: campaign.levels.length,
              stars: stars,
              maximumStars:
                  campaign.levels.where((l) => l.stars != null).length *
                  JourneyStarAward.maximum,
              tr: p.tr,
            ),
            const SizedBox(height: 14),
            for (final region in regions) ...[
              Builder(
                builder: (context) {
                  final levels = [
                    for (final port in region.ports)
                      ...campaign.levelsInPort(port.id),
                  ];
                  final done = levels
                      .where((level) => campaign.completed(progress, level))
                      .length;
                  final earned = levels.fold<int>(
                    0,
                    (sum, level) => sum + (progress.bestStars(level) ?? 0),
                  );
                  final available = region.ports
                      .where(
                        (port) => campaign
                            .levelsInPort(port.id)
                            .any(
                              (level) => campaign.unlocked(progress, level.id),
                            ),
                      )
                      .toList();
                  // Prefer the next unfinished playable port, with replay of
                  // completed content still possible in the existing map.
                  final next =
                      available
                          .where(
                            (port) => campaign
                                .levelsInPort(port.id)
                                .any(
                                  (level) =>
                                      campaign.unlocked(progress, level.id) &&
                                      !campaign.completed(progress, level),
                                ),
                          )
                          .firstOrNull ??
                      available.firstOrNull;
                  return _RegionCollectionCard(
                    key: ValueKey('journey-region-${region.definition.id}'),
                    definition: region.definition,
                    tr: p.tr,
                    completed: done,
                    total: levels.length,
                    stars: earned,
                    maximumStars:
                        levels.where((l) => l.stars != null).length *
                        JourneyStarAward.maximum,
                    // Retain the old first-port test/navigation identity.
                    portKey: region.ports.firstOrNull?.id.value,
                    playable: next != null,
                    onStart: _opening
                        ? null
                        : () => _open(
                            region.definition.region == null
                                ? JourneyLevelsScreen(port: region.ports.first)
                                : JourneyRegionExplorationScreen(
                                    region: region.definition.region!,
                                  ),
                          ),
                  );
                },
              ),
              const SizedBox(height: 10),
            ],
            TextButton.icon(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const Dialog(
                  child: SingleChildScrollView(child: DevelopmentLevelEntry()),
                ),
              ),
              icon: const Icon(Icons.science_outlined),
              label: Text(
                p.tr ? 'Geliştirme örnekleri' : 'Development examples',
              ),
            ),
          ],
        ),
      );
    } on JourneyDataException {
      return ChapterSelectionScreen(subtitle: p.t('journeyDataError'));
    }
  }
}

/// Presentation-only regions. Never changes campaign IDs, level identities,
/// versions, save keys, unlock conditions or the existing level-map routes.
/// Port assignments are transitional until the geographic level catalog exists.
class _RegionDefinition {
  const _RegionDefinition(
    this.id,
    this.tr,
    this.en,
    this.portIds, {
    this.region,
  });
  final JourneyRegion? region;
  final String id, tr, en;
  final List<String> portIds;

  String get artwork => id == 'unassigned'
      ? 'assets/art/menu_journey_coast.webp'
      : 'assets/art/journey_region_$id.webp';
}

// The approved ART-09 port grouping remains intact. Geographic level bindings
// are explicit and independent of these presentation-only campaign port IDs.
const _regionPorts = <String, List<String>>{
  'turkey': [
    'port-foundations',
    'port-mechanics',
    'advanced-dynamic-port-v1',
    'physical-production-port-1',
  ],
  'aegean': ['physical-production-port-2'],
  'mediterranean': ['physical-production-port-3'],
  'northern_europe': ['physical-production-port-4'],
};
final _regionDefinitions = [
  for (final region in journeyRegions)
    _RegionDefinition(
      region.id,
      region.title.tr,
      region.title.en,
      _regionPorts[region.id] ?? const [],
      region: region,
    ),
];

class _JourneyRegion {
  const _JourneyRegion(this.definition, this.ports);
  final _RegionDefinition definition;
  final List<JourneyPort> ports;
}

List<_JourneyRegion> _journeyRegions(JourneyCampaign campaign) {
  final assigned = <String>{};
  final regions = <_JourneyRegion>[
    for (final definition in _regionDefinitions)
      _JourneyRegion(definition, [
        for (final port in campaign.ports)
          if (definition.portIds.contains(port.id.value) &&
              assigned.add(port.id.value))
            port,
      ]),
  ];
  final remaining = campaign.ports
      .where((port) => !assigned.contains(port.id.value))
      .toList();
  // Future content must not disappear simply because it is not yet mapped.
  if (remaining.isNotEmpty) {
    regions.add(
      _JourneyRegion(
        const _RegionDefinition(
          'unassigned',
          'Diğer Rotalar',
          'Other Routes',
          [],
        ),
        remaining,
      ),
    );
  }
  return regions;
}

class _RegionTotals extends StatelessWidget {
  const _RegionTotals({
    required this.regions,
    required this.completed,
    required this.total,
    required this.stars,
    required this.maximumStars,
    required this.tr,
  });
  final int regions, completed, total, stars, maximumStars;
  final bool tr;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: const ValueKey('journey-region-summary'),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: HarborSupportColors.gold, width: 1.4),
      color: HarborSupportColors.deep,
    ),
    child: Padding(
      padding: const EdgeInsets.all(9),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final items = [
            _RegionStat(
              icon: Icons.anchor_rounded,
              label: tr ? 'Ana bölgeler' : 'Regions',
              value: '$regions',
            ),
            _RegionStat(
              icon: Icons.star_rounded,
              label: tr ? 'Yıldızlar' : 'Stars',
              value: '$stars / $maximumStars',
            ),
            _RegionStat(
              icon: Icons.extension_rounded,
              label: tr ? 'Bölümler' : 'Levels',
              value: '$completed / $total',
            ),
          ];
          final stacked =
              bounds.maxWidth < 240 ||
              MediaQuery.textScalerOf(context).scale(12) > 17;
          return stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final item in items)
                      Padding(padding: const EdgeInsets.all(4), child: item),
                  ],
                )
              : Row(
                  children: [for (final item in items) Expanded(child: item)],
                );
        },
      ),
    ),
  );
}

class _RegionStat extends StatelessWidget {
  const _RegionStat({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label, value;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: HarborSupportColors.gold, size: 22),
      const SizedBox(height: 3),
      Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: HarborSupportColors.muted),
      ),
      Text(
        value,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: HarborSupportColors.text,
        ),
      ),
    ],
  );
}

class _RegionCollectionCard extends StatelessWidget {
  const _RegionCollectionCard({
    required this.definition,
    required this.tr,
    required this.completed,
    required this.total,
    required this.stars,
    required this.maximumStars,
    required this.onStart,
    required this.playable,
    this.portKey,
    super.key,
  });
  final _RegionDefinition definition;
  final bool tr, playable;
  final int completed, total, stars, maximumStars;
  final VoidCallback? onStart;
  final String? portKey;

  @override
  Widget build(BuildContext context) {
    final open = playable;
    final planned = total == 0;
    final title = tr ? definition.tr : definition.en;
    final accent = open ? HarborSupportColors.gold : const Color(0xFF8296A2);
    final status = planned
        ? (tr ? 'Hazırlanıyor' : 'Coming soon')
        : open
        ? (tr ? 'Açık' : 'Available')
        : (tr ? 'Kilitli' : 'Locked');
    final button = KeyedSubtree(
      key: ValueKey(portKey ?? 'planned-${definition.id}'),
      child: FilledButton(
        onPressed: onStart,
        style: FilledButton.styleFrom(
          backgroundColor: open
              ? HarborSupportColors.gold
              : const Color(0xFF435866),
          foregroundColor: open
              ? HarborSupportColors.deep
              : const Color(0xFFB9C6CB),
          disabledBackgroundColor: const Color(0xFF435866),
          disabledForegroundColor: const Color(0xFFB9C6CB),
          minimumSize: const Size(48, 48),
          padding: EdgeInsets.zero,
          shape: const CircleBorder(),
        ),
        child: Tooltip(
          message: '$title · $status',
          child: Icon(
            open ? Icons.play_arrow_rounded : Icons.lock_rounded,
            size: 25,
          ),
        ),
      ),
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: accent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
            child: Text(
              title,
              style: const TextStyle(
                color: HarborSupportColors.deep,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        const SizedBox(height: 7),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (planned)
                    Text(
                      '$status · ${definition.region?.plannedLevelCount ?? 0} ${tr ? 'planlanan' : 'planned'}',
                      style: const TextStyle(
                        color: HarborSupportColors.muted,
                        fontSize: 12,
                      ),
                    )
                  else ...[
                    Text(
                      '${tr ? 'Bölüm' : 'Level'}: $completed / $total',
                      style: const TextStyle(
                        color: HarborSupportColors.text,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: completed / total,
                        minHeight: 7,
                        color: accent,
                        backgroundColor: HarborSupportColors.deep,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Icon(Icons.star_rounded, size: 17, color: accent),
                        Text(
                          '$stars / $maximumStars',
                          style: const TextStyle(
                            color: HarborSupportColors.text,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    if (!open)
                      Text(
                        status,
                        style: const TextStyle(
                          color: HarborSupportColors.muted,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 4),
            button,
          ],
        ),
      ],
    );
    Widget art(int decodeWidth) =>
        definition.region != null && definition.region!.coverAsset == null
        ? ColoredBox(
            color: HarborSupportColors.sea,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.explore_rounded,
                    color: HarborSupportColors.gold,
                    size: 32,
                  ),
                  Padding(
                    padding: const EdgeInsets.all(6),
                    child: Text(
                      tr
                          ? 'Bölge görseli hazırlanıyor'
                          : 'Region artwork pending',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: HarborSupportColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        : RepaintBoundary(
            child: Image.asset(
              definition.artwork,
              fit: BoxFit.cover,
              cacheWidth: decodeWidth,
              filterQuality: FilterQuality.low,
              excludeFromSemantics: true,
              errorBuilder: (context, error, stackTrace) => const ColoredBox(
                color: HarborSupportColors.sea,
                child: Center(
                  child: Icon(
                    Icons.anchor_rounded,
                    color: HarborSupportColors.gold,
                  ),
                ),
              ),
            ),
          );
    return Material(
      color: HarborSupportColors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: accent, width: open ? 1.6 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onStart,
        child: LayoutBuilder(
          builder: (context, bounds) {
            final narrow =
                bounds.maxWidth < 285 ||
                MediaQuery.textScalerOf(context).scale(15) > 21;
            if (narrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: 120, child: art(400)),
                  Padding(padding: const EdgeInsets.all(10), child: details),
                ],
              );
            }
            final artWidth = bounds.maxWidth * .40;
            final decodeWidth =
                (artWidth * MediaQuery.devicePixelRatioOf(context))
                    .clamp(160, 400)
                    .round();
            // Only two decode buckets, so screen resizing does not fill the cache.
            return Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: artWidth,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      art(decodeWidth <= 200 ? 200 : 400),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              HarborSupportColors.panel,
                            ],
                            stops: [.76, 1],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(artWidth + 2, 10, 8, 10),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 100),
                    child: details,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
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
