import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../prototype/harbor_scene_style.dart';
import '../prototype/prototype_l10n.dart';
import 'mode_screens.dart';

/// Full-screen art contains no baked controls, ratings or completion states.
/// A node is only a view of a ChapterSummary and never authorizes a level.
class IslandJourneyRoute extends StatefulWidget {
  const IslandJourneyRoute({
    required this.subtitle,
    required this.levels,
    this.portShortcuts = const [],
    this.navigation,
    this.onPrevious,
    this.onNext,
    this.footer,
    super.key,
  });

  final String subtitle;
  final List<ChapterSummary> levels, portShortcuts;
  final Widget? navigation, footer;
  final VoidCallback? onPrevious, onNext;

  @override
  State<IslandJourneyRoute> createState() => _IslandJourneyRouteState();
}

class _IslandJourneyRouteState extends State<IslandJourneyRoute> {
  static const points = <Offset>[
    Offset(.20, .346),
    Offset(.59, .304),
    Offset(.43, .402),
    Offset(.69, .446),
    Offset(.52, .522),
    Offset(.32, .643),
    Offset(.51, .728),
    Offset(.77, .802),
  ];
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context);
    final pageCount = math.max(1, (widget.levels.length + 7) ~/ 8);
    final page = _page.clamp(0, pageCount - 1).toInt();
    final levels = widget.levels.skip(page * 8).take(8).toList(growable: false);
    final completed = widget.levels.where((l) => l.completed).length;
    void previous() {
      if (page > 0) {
        setState(() => _page = page - 1);
      } else {
        widget.onPrevious?.call();
      }
    }

    void next() {
      if (page + 1 < pageCount) {
        setState(() => _page = page + 1);
      } else {
        widget.onNext?.call();
      }
    }

    final canPrevious = page > 0 || widget.onPrevious != null;
    final canNext = page + 1 < pageCount || widget.onNext != null;
    return Scaffold(
      backgroundColor: const Color(0xFF073653),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) {
            final width = math.min(bounds.maxWidth, 500.0);
            final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
            // A continuous portrait scene, not a card list followed by a map.
            final height = math.max(
              bounds.maxHeight,
              math.max(width * 1.68, largeText ? 730.0 : 570.0),
            );
            const hitSize = 48.0;
            final faceSize = (width * .104).clamp(36.0, 42.0).toDouble();
            return Center(
              child: SizedBox(
                width: width,
                child: SingleChildScrollView(
                  physics: height > bounds.maxHeight
                      ? const ClampingScrollPhysics()
                      : const NeverScrollableScrollPhysics(),
                  child: SizedBox(
                    key: const ValueKey('island-journey-map'),
                    width: width,
                    height: height,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragEnd: (details) {
                        final velocity = details.primaryVelocity ?? 0;
                        if (velocity < -120 && canNext) next();
                        if (velocity > 120 && canPrevious) previous();
                      },
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const RepaintBoundary(
                            child: Image(
                              image: AssetImage(
                                'assets/art/pro04_ref_journey.webp',
                              ),
                              fit: BoxFit.fill,
                              excludeFromSemantics: true,
                            ),
                          ),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _IslandPath(
                                  points.take(levels.length).toList(),
                                ),
                              ),
                            ),
                          ),
                          for (var i = 0; i < levels.length; i++)
                            Positioned(
                              left: points[i].dx * width - hitSize / 2,
                              top: points[i].dy * height - hitSize / 2,
                              width: hitSize,
                              height: hitSize,
                              child: _IslandLevelNode(
                                key: ValueKey(levels[i].id),
                                chapter: levels[i],
                                faceSize: faceSize,
                                number:
                                    levels[i].displayNumber ?? page * 8 + i + 1,
                              ),
                            ),
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: DecoratedBox(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0xE610354C),
                                    Color(0x0010354C),
                                  ],
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        IconButton.filledTonal(
                                          tooltip: p.tr
                                              ? 'Geri dön'
                                              : 'Go back',
                                          onPressed: () =>
                                              Navigator.maybePop(context),
                                          icon: const Icon(
                                            Icons.arrow_back_rounded,
                                          ),
                                        ),
                                        const Expanded(
                                          child: Text(
                                            'Journey',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 24,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        if (widget.footer != null)
                                          IconButton.filledTonal(
                                            tooltip: p.tr
                                                ? 'Geliştirme örnekleri'
                                                : 'Development examples',
                                            onPressed: () => showDialog<void>(
                                              context: context,
                                              builder: (_) => Dialog(
                                                child: SingleChildScrollView(
                                                  child: widget.footer!,
                                                ),
                                              ),
                                            ),
                                            icon: const Icon(
                                              Icons.science_outlined,
                                            ),
                                          )
                                        else
                                          const SizedBox(width: 48),
                                      ],
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xDC183F53),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        '${widget.subtitle} · $completed/${widget.levels.length}',
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    if (widget.portShortcuts.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          alignment: WrapAlignment.center,
                                          children: [
                                            for (final port
                                                in widget.portShortcuts)
                                              SizedBox(
                                                width: (width / 2 - 15)
                                                    .clamp(110.0, 220.0)
                                                    .toDouble(),
                                                child: ChapterCard(
                                                  chapter: port,
                                                  compact: true,
                                                  key: ValueKey(port.id),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 12,
                            right: 12,
                            bottom: 12,
                            child:
                                widget.navigation ??
                                Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xE9183F53),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: const Color(0xFF7297A0),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      IconButton(
                                        key: const ValueKey(
                                          'island-page-previous',
                                        ),
                                        tooltip: p.tr
                                            ? 'Önceki bölümler'
                                            : 'Previous levels',
                                        color: Colors.white,
                                        disabledColor: Colors.white38,
                                        onPressed: canPrevious
                                            ? previous
                                            : null,
                                        icon: const Icon(
                                          Icons.chevron_left_rounded,
                                        ),
                                      ),
                                      Text(
                                        '${page + 1}/$pageCount',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      IconButton(
                                        key: const ValueKey('island-page-next'),
                                        tooltip: p.tr
                                            ? 'Sonraki bölümler'
                                            : 'Next levels',
                                        color: Colors.white,
                                        disabledColor: Colors.white38,
                                        onPressed: canNext ? next : null,
                                        icon: const Icon(
                                          Icons.chevron_right_rounded,
                                        ),
                                      ),
                                    ],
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
      ),
    );
  }
}

class _IslandLevelNode extends StatelessWidget {
  const _IslandLevelNode({
    required this.chapter,
    required this.number,
    required this.faceSize,
    super.key,
  });
  final ChapterSummary chapter;
  final int number;
  final double faceSize;

  @override
  Widget build(BuildContext context) {
    final locked = chapter.onStart == null;
    final label = '$number. ${chapter.title} · ${chapter.description}';
    final rim = locked ? const Color(0xFFD4D4CF) : const Color(0xFFFFE4A2);
    final score = chapter.bestStars;
    final rating = !locked && chapter.completed && chapter.starsKnown &&
            score != null && score >= 1 && score <= 3
        ? score
        : null;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: Tooltip(
            message: label,
            child: Semantics(
              button: true,
              enabled: !locked,
              label: label,
              child: Center(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: Size.square(faceSize),
                    maximumSize: Size.square(faceSize),
                    fixedSize: Size.square(faceSize),
                    visualDensity: VisualDensity.standard,
                    tapTargetSize: MaterialTapTargetSize.padded,
                    padding: EdgeInsets.zero,
                    shape: CircleBorder(side: BorderSide(color: rim, width: 1.8)),
                    backgroundColor: chapter.completed
                        ? const Color(0xFFF0C34E)
                        : const Color(0xFFD6534F),
                    disabledBackgroundColor: const Color(0xFF8A9198),
                    foregroundColor: chapter.completed
                        ? const Color(0xFF173E53)
                        : Colors.white,
                    disabledForegroundColor: Colors.white,
                    elevation: 2,
                    shadowColor: const Color(0x99153444),
                  ),
                  onPressed: chapter.onStart,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$number',
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          height: 1.02,
                        ),
                      ),
                      if (rating == null)
                        Icon(
                          locked
                              ? Icons.lock_rounded
                              : chapter.completed
                                  ? Icons.check_rounded
                                  : Icons.play_arrow_rounded,
                          size: 11,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (rating != null)
          Positioned(
            top: 24 - faceSize / 2 - 14,
            left: -5,
            right: -5,
            child: IgnorePointer(
              child: Center(child: HarborRatingStars(stars: rating, size: 12)),
            ),
          ),
      ],
    );
  }
}

class _IslandPath extends CustomPainter {
  const _IslandPath(this.points);
  final List<Offset> points;
  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    Offset pos(Offset p) => Offset(p.dx * size.width, p.dy * size.height);
    final path = Path()..moveTo(pos(points.first).dx, pos(points.first).dy);
    for (var i = 1; i < points.length; i++) {
      final a = pos(points[i - 1]), b = pos(points[i]);
      path.cubicTo(
        a.dx + (b.dx - a.dx) * .68,
        a.dy,
        b.dx - (b.dx - a.dx) * .55,
        b.dy,
        b.dx,
        b.dy,
      );
    }
    final shadow = Paint()
      ..color = const Color(0x55313E38)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final stroke = Paint()
      ..color = const Color(0xFFFFEED2)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final metric in path.computeMetrics()) {
      for (double at = 0; at < metric.length; at += 13) {
        final dash = metric.extractPath(at, math.min(at + 7, metric.length));
        canvas.drawPath(dash.shift(const Offset(0, 2)), shadow);
        canvas.drawPath(dash, stroke);
      }
    }
  }

  @override
  bool shouldRepaint(_IslandPath oldDelegate) =>
      oldDelegate.points.length != points.length ||
      List.generate(
        points.length,
        (i) => points[i] != oldDelegate.points[i],
      ).any((x) => x);
}
