// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../development/physical_content_routing.dart';
import '../app_scope.dart';
import '../prototype/prototype_l10n.dart';
import '../widgets/harbor_stage.dart';
import '../widgets/harbor_support_page.dart';
import 'harbor_information.dart';
import 'journey_geography.dart';
import 'journey_map.dart';
import 'journey_visual_widgets.dart';

/// ART-10 is a destination of its own; visiting geography never starts an arena.
class JourneyRegionExplorationScreen extends StatefulWidget {
  const JourneyRegionExplorationScreen({required this.region, super.key});
  final JourneyRegion region;
  @override
  State<JourneyRegionExplorationScreen> createState() =>
      _JourneyRegionExplorationScreenState();
}

class _JourneyRegionExplorationScreenState
    extends State<JourneyRegionExplorationScreen> {
  bool _opening = false;
  String? _selected;
  Future<void> _open() async {
    if (_opening) return;
    setState(() => _opening = true);
    await Navigator.push<void>(
      context,
      _journeyRoute(
        context,
        JourneyRegionLevelsScreen(
          region: widget.region,
          initialLocationId: _selected,
        ),
      ),
    );
    if (mounted) setState(() => _opening = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context), app = AppScope.of(context);
    final campaign = PhysicalContentRouting.campaign();
    final data = JourneyRegionProgress(
      widget.region,
      campaign,
      app.journeyProgress(campaign),
    );
    return HarborSupportPage(
      key: ValueKey('journey-exploration-${widget.region.id}'),
      title: 'Journey',
      icon: Icons.explore_rounded,
      compactHeader: true,
      header: const JourneyIllustratedHeader(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _RegionTitle(widget.region, p.tr),
          const SizedBox(height: 12),
          SizedBox(
            height: 130,
            child: JourneyGeographicMap(
              region: widget.region,
              tr: p.tr,
              world: true,
            ),
          ),
          const JourneyZoomConnection(),
          JourneyOrnament(title: p.t('journeyRegionRoute')),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, box) => SizedBox(
              // Keep a readable annotation area on the smallest phones.
              // This page already scrolls; never shrink map text to fit it.
              height: (box.maxWidth / widget.region.mapAspectRatio + 42).clamp(
                MediaQuery.sizeOf(context).width <= 340 ? 320.0 : 160.0,
                390.0,
              ),
              child: JourneyGeographicMap(
                key: const ValueKey('journey-geographic-chart'),
                progress: data,
                region: widget.region,
                tr: p.tr,
                selectedLocationId:
                    _selected ??
                    journeyLevelLocations[data.nextPlayable?.id.value] ??
                    widget.region.locations.firstOrNull?.id,
                onLocationSelected: (location) {
                  setState(() => _selected = location.id);
                  _open();
                },
              ),
            ),
          ),
          if (_selected != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                widget.region.locations
                    .firstWhere((l) => l.id == _selected)
                    .name
                    .resolve(p.tr),
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: 12),
          _ProgressPanel(data, p.tr),
          const SizedBox(height: 12),
          JourneyGoldAction(
            buttonKey: const ValueKey('journey-open-route'),
            onPressed: _opening ? null : _open,
            label: p.t('journeyOpenRegionRoute'),
          ),
          const SizedBox(height: 12),
          Text(
            widget.region.description.resolve(p.tr),
            style: const TextStyle(
              color: HarborSupportColors.muted,
              fontSize: 12,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

Route<void> _journeyRoute(BuildContext context, Widget screen) =>
    PageRouteBuilder<void>(
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      reverseTransitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      pageBuilder: (context, animation, secondaryAnimation) => screen,
      transitionsBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(opacity: animation, child: child),
    );

class _RegionTitle extends StatelessWidget {
  const _RegionTitle(this.region, this.tr);
  final JourneyRegion region;
  final bool tr;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      region.title.resolve(tr),
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: HarborSupportColors.text,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _ProgressPanel extends StatelessWidget {
  const _ProgressPanel(this.data, this.tr);
  final JourneyRegionProgress data;
  final bool tr;
  @override
  Widget build(BuildContext context) =>
      JourneyProgressPlaque(data: data, tr: tr);
}

/// ART-11: one lazy list and one shared geographic data set. Only the play
/// controls can reach the existing named gameplay route and authorization gate.
class JourneyRegionLevelsScreen extends StatefulWidget {
  const JourneyRegionLevelsScreen({
    required this.region,
    this.initialLocationId,
    super.key,
  });
  final JourneyRegion region;
  final String? initialLocationId;
  @override
  State<JourneyRegionLevelsScreen> createState() =>
      _JourneyRegionLevelsScreenState();
}

class _JourneyRegionLevelsScreenState extends State<JourneyRegionLevelsScreen> {
  final _scroll = ScrollController();
  final _header = GlobalKey();
  String? _selected;
  bool _launching = false;
  double _extent = 140;
  int _revealGeneration = 0;
  bool _selectedInitialPlayable = false;
  @override
  void initState() {
    super.initState();
    _selected = widget.initialLocationId;
    if (_selected != null)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted)
          _reveal(widget.region.locations.firstWhere((l) => l.id == _selected));
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_selectedInitialPlayable) return;
    _selectedInitialPlayable = true;
    final campaign = PhysicalContentRouting.campaign();
    final data = JourneyRegionProgress(
      widget.region,
      campaign,
      AppScope.of(context).journeyProgress(campaign),
    );
    _selected ??= journeyLevelLocations[data.nextPlayable?.id.value];
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _reveal(JourneyLocation location) {
    setState(() => _selected = location.id);
    final generation = ++_revealGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _revealGeneration) return;
      final height = (_header.currentContext?.findRenderObject() as RenderBox?)
          ?.size
          .height;
      if (height == null || !_scroll.hasClients) return;
      final index = widget.region.locations.indexWhere(
        (l) => l.id == location.id,
      );
      final offset = (height + index * _extent).clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      );
      _scroll.animateTo(
        offset,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _play(JourneyLevel level) async {
    if (_launching) return;
    final campaign = PhysicalContentRouting.campaign();
    // Recheck current owner progress at tap time, including after returning
    // from another screen. JourneyController retains final authorization.
    if (!campaign.unlocked(
      AppScope.of(context).journeyProgress(campaign),
      level.id,
    ))
      return;
    setState(() => _launching = true);
    await Navigator.pushNamed(
      context,
      '/journey-level',
      arguments: level.id.value,
    );
    if (mounted) setState(() => _launching = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context),
        app = AppScope.of(context),
        campaign = PhysicalContentRouting.campaign();
    final data = JourneyRegionProgress(
      widget.region,
      campaign,
      app.journeyProgress(campaign),
    );
    final factor = MediaQuery.textScalerOf(context).scale(14) / 14;
    _extent = 84 + (factor - 1).clamp(0.0, 2.0) * 80;
    return Theme(
      data: Theme.of(context).copyWith(
        scaffoldBackgroundColor: HarborSupportColors.deep,
        colorScheme: Theme.of(context).colorScheme.copyWith(
          primary: HarborSupportColors.gold,
          onSurface: HarborSupportColors.text,
          surface: HarborSupportColors.panel,
        ),
        textTheme: Theme.of(context).textTheme.apply(
          bodyColor: HarborSupportColors.text,
          displayColor: HarborSupportColors.text,
        ),
      ),
      child: Scaffold(
        key: ValueKey('journey-level-selection-${widget.region.id}'),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                child: JourneyGoldAction(
                  buttonKey: const ValueKey('journey-start-next'),
                  label: p.t('journeyStartVoyage'),
                  icon: Icons.sailing_rounded,
                  onPressed: data.nextPlayable == null || _launching
                      ? null
                      : () => _play(data.nextPlayable!),
                ),
              ),
            ),
          ),
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, viewport) => Center(
              child: SizedBox(
                width: harborStageWidth(viewport),
                child: CustomScrollView(
                  key: PageStorageKey('journey-levels-${widget.region.id}'),
                  controller: _scroll,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        key: _header,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const JourneyIllustratedHeader(compact: true),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: _RegionTitle(widget.region, p.tr),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: SizedBox(
                              height: 176,
                              child: JourneyGeographicMap(
                                region: widget.region,
                                tr: p.tr,
                                compact: true,
                                progress: data,
                                selectedLocationId: _selected,
                                onLocationSelected: _reveal,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: JourneyProgressPlaque(
                              data: data,
                              tr: p.tr,
                              selection: true,
                            ),
                          ),
                          if (data.nextPlayable case final next?)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: TextButton.icon(
                                key: const ValueKey('journey-first-playable'),
                                style: TextButton.styleFrom(
                                  foregroundColor: HarborSupportColors.gold,
                                  textStyle: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                onPressed: () => _reveal(
                                  widget.region.locations.singleWhere(
                                    (location) =>
                                        location.id ==
                                        journeyLevelLocations[next.id.value],
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.arrow_downward_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  '${p.tr ? 'Başlayabileceğin bölüm' : 'Your next chapter'}: ${widget.region.locations.singleWhere((location) => location.id == journeyLevelLocations[next.id.value]).name.resolve(p.tr)}',
                                  style: const TextStyle(fontFamily: 'Roboto'),
                                ),
                              ),
                            ),
                          if (_selected != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              child: Text(
                                widget.region.locations
                                    .firstWhere((l) => l.id == _selected)
                                    .name
                                    .resolve(p.tr),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: HarborSupportColors.gold,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      sliver: SliverFixedExtentList(
                        itemExtent: _extent,
                        delegate: SliverChildBuilderDelegate((context, index) {
                          final location = widget.region.locations[index],
                              level = data.levelFor(location);
                          final open =
                              level != null &&
                              campaign.unlocked(data.progress, level.id);
                          final completed =
                              level != null &&
                              campaign.completed(data.progress, level);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: _LocationCard(
                              region: widget.region,
                              location: location,
                              tr: p.tr,
                              selected: location.id == _selected,
                              level: level,
                              open: open,
                              completed: completed,
                              stars: level == null
                                  ? 0
                                  : data.progress.bestStars(level) ?? 0,
                              onSelect: () {
                                setState(() => _selected = location.id);
                                _scroll.animateTo(
                                  0,
                                  duration:
                                      MediaQuery.disableAnimationsOf(context)
                                      ? Duration.zero
                                      : const Duration(milliseconds: 180),
                                  curve: Curves.easeOut,
                                );
                              },
                              onPlay: open && !_launching
                                  ? () => _play(level)
                                  : null,
                              onInformation: () => showJourneyHarborInformation(
                                context,
                                widget.region,
                                location,
                                p.tr,
                              ),
                            ),
                          );
                        }, childCount: widget.region.locations.length),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          '${p.tr ? 'Tüm konumlar' : 'All locations'} (${widget.region.locations.length})',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: HarborSupportColors.muted,
                            fontSize: 12,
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
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({
    required this.region,
    required this.location,
    required this.tr,
    required this.selected,
    required this.level,
    required this.open,
    required this.completed,
    required this.stars,
    required this.onSelect,
    required this.onPlay,
    required this.onInformation,
  });
  final JourneyLocation location;
  final JourneyRegion region;
  final bool tr, selected, open, completed;
  final JourneyLevel? level;
  final int stars;
  final VoidCallback onSelect;
  final VoidCallback? onPlay;
  final VoidCallback onInformation;
  @override
  Widget build(BuildContext context) {
    final status = level == null
        ? (tr ? 'Planlanan' : 'Planned')
        : completed
        ? (tr ? 'Tamamlandı' : 'Completed')
        : open
        ? (tr ? 'Açık' : 'Available')
        : (tr ? 'Kilitli' : 'Locked');
    final accent = open || selected
        ? HarborSupportColors.gold
        : const Color(0xFF8BA2AE);
    return Semantics(
      label: '${location.displayOrder}. ${location.name.resolve(tr)} · $status',
      child: Material(
        key: ValueKey(level?.id.value ?? 'planned-${location.id}'),
        color: HarborSupportColors.deep,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(color: accent, width: 1.1),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              SizedBox(
                width: box.maxWidth * .40,
                child: InkWell(
                  onTap: onSelect,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (location.sceneAsset case final asset?)
                        Semantics(
                          image: true,
                          label:
                              '${location.name.resolve(tr)} · ${tr ? 'Stilize liman illüstrasyonu' : 'Stylized harbor illustration'}',
                          child: Image.asset(
                            asset,
                            fit: BoxFit.cover,
                            alignment: Alignment.centerLeft,
                            cacheWidth: 480,
                            filterQuality: FilterQuality.low,
                            errorBuilder: (context, error, stack) =>
                                JourneyLocationThumbnail(
                                  region: region,
                                  location: location,
                                  tr: tr,
                                ),
                          ),
                        )
                      else
                        JourneyLocationThumbnail(
                          region: region,
                          location: location,
                          tr: tr,
                        ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [
                                  Colors.transparent,
                                  HarborSupportColors.deep.withValues(
                                    alpha: .15,
                                  ),
                                  HarborSupportColors.deep,
                                ],
                                stops: const [0, .72, 1],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (location.sceneAsset == null)
                        Positioned(
                          left: 4,
                          bottom: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            color: HarborSupportColors.deep.withValues(
                              alpha: .85,
                            ),
                            child: Text(
                              tr ? 'Harita kesiti' : 'Map inset',
                              style: const TextStyle(
                                color: HarborSupportColors.text,
                                fontSize: 9,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(3, 5, 6, 5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: InkWell(
                          onTap: onSelect,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              '${location.displayOrder}. ${location.name.resolve(tr)}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: HarborSupportColors.deep,
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (level?.stars != null)
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.star_rounded,
                                          color: HarborSupportColors.gold,
                                          size: 17,
                                        ),
                                        Text(
                                          ' $stars / 3',
                                          style: const TextStyle(
                                            color: HarborSupportColors.text,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        if (completed)
                                          const Padding(
                                            padding: EdgeInsets.only(left: 4),
                                            child: Icon(
                                              Icons
                                                  .check_circle_outline_rounded,
                                              color: HarborSupportColors.gold,
                                              size: 13,
                                            ),
                                          ),
                                      ],
                                    ),
                                  )
                                else
                                  Text(
                                    status,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: HarborSupportColors.muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                if (level?.stars != null && !open && !completed)
                                  Text(
                                    status,
                                    maxLines: 1,
                                    style: const TextStyle(
                                      color: HarborSupportColors.muted,
                                      fontSize: 9,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            key: ValueKey('journey-harbor-info-${location.id}'),
                            tooltip: tr ? 'Limanın hikâyesi' : 'Harbor story',
                            onPressed: onInformation,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 36,
                              height: 36,
                            ),
                            visualDensity: VisualDensity.compact,
                            style: IconButton.styleFrom(
                              backgroundColor: HarborSupportColors.gold,
                              foregroundColor: HarborSupportColors.deep,
                              minimumSize: const Size(36, 36),
                              maximumSize: const Size(36, 36),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              side: const BorderSide(
                                color: Color(0xFFFFE3A6),
                                width: 1.2,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(
                              Icons.menu_book_rounded,
                              size: 20,
                              color: HarborSupportColors.deep,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 7),
                child: Tooltip(
                  message: '${location.name.resolve(tr)} · $status',
                  child: FilledButton(
                    onPressed: onPlay,
                    style: FilledButton.styleFrom(
                      backgroundColor: HarborSupportColors.gold,
                      foregroundColor: HarborSupportColors.deep,
                      disabledBackgroundColor: const Color(0xFF48616E),
                      disabledForegroundColor: const Color(0xFFBBCBD2),
                      minimumSize: const Size(48, 48),
                      maximumSize: const Size(48, 48),
                      padding: EdgeInsets.zero,
                      shape: const CircleBorder(),
                      side: BorderSide(
                        color: open
                            ? const Color(0xFFFFEFC7)
                            : const Color(0xFF819BA8),
                        width: 1,
                      ),
                    ),
                    child: Icon(
                      open ? Icons.play_arrow_rounded : Icons.lock_rounded,
                      size: 23,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
