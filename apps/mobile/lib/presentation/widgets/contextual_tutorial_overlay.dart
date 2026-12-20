import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/tutorial_controller.dart';
import '../../development/arena_layout.dart';
import '../prototype/dense_arena_canvas.dart';
import '../prototype/physical_cargo_token.dart';
import '../prototype/prototype_l10n.dart';

/// Reads the actual render transform. Paint/selection polygons stay untouched.
class ContextualTutorialOverlay extends StatefulWidget {
  const ContextualTutorialOverlay({
    required this.controller,
    required this.rootKey,
    required this.layout,
    required this.geometry,
    super.key,
  });
  final ContextualTutorialController controller;
  final GlobalKey rootKey;
  final ArenaLayout layout;
  final Listenable geometry;
  @override
  State<ContextualTutorialOverlay> createState() =>
      _ContextualTutorialOverlayState();
}

class _ContextualTutorialOverlayState extends State<ContextualTutorialOverlay>
    with WidgetsBindingObserver {
  Path? _path;
  Rect? _target;
  Rect _pause = Rect.zero, _bottom = Rect.zero, _ships = Rect.zero;
  Rect? _cargoEnvelope;
  List<Rect> _protected = const [];
  String? _capturedKey;
  bool _scheduled = false;
  ScrollPosition? _targetScroll;
  @override
  void initState() {
    super.initState();
    widget.geometry.addListener(_schedule);
    WidgetsBinding.instance.addObserver(this);
    _schedule();
  }

  @override
  void didUpdateWidget(covariant ContextualTutorialOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.geometry != widget.geometry) {
      oldWidget.geometry.removeListener(_schedule);
      widget.geometry.addListener(_schedule);
    }
    _schedule();
  }

  @override
  void didChangeMetrics() => _schedule();
  @override
  void dispose() {
    _targetScroll?.removeListener(_schedule);
    widget.geometry.removeListener(_schedule);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  RenderBox? _find(String key, {bool trackScroll = false}) {
    Element? found;
    void visit(Element element) {
      if (element.widget.key == ValueKey(key)) {
        found = element;
        return;
      }
      if (found == null) element.visitChildElements(visit);
    }

    final context = widget.rootKey.currentContext;
    if (context is Element) visit(context);
    final box = found?.findRenderObject();
    if (trackScroll) {
      final position = found
          ?.findAncestorStateOfType<ScrollableState>()
          ?.position;
      if (_targetScroll != position) {
        _targetScroll?.removeListener(_schedule);
        _targetScroll = position;
        _targetScroll?.addListener(_schedule);
      }
    }
    return box is RenderBox && box.hasSize && box.attached ? box : null;
  }

  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      final cue = widget.controller.cue;
      if (cue == null) {
        _targetScroll?.removeListener(_schedule);
        _targetScroll = null;
      }
      final root = widget.rootKey.currentContext?.findRenderObject();
      if (root is! RenderBox || !root.hasSize) return;
      final bounds = Offset.zero & root.size;
      Rect rect(RenderBox b) => MatrixUtils.transformRect(
        b.getTransformTo(root),
        Offset.zero & b.size,
      );
      var box = cue == null ? null : _find(cue.targetKey, trackScroll: true);
      var cargoShape = cue?.targetKey.startsWith('arena-') == true;
      final panel = cue?.targetKey.startsWith('consequence-transfer-') == true
          ? _find('vertical-area-panel')
          : null;
      final visible = panel == null ? bounds : rect(panel).intersect(bounds);
      final clippedTransfer =
          box != null &&
          panel != null &&
          (!visible.inflate(.5).contains(rect(box).topLeft) ||
              !visible.inflate(.5).contains(rect(box).bottomRight));
      if (box != null && (!rect(box).overlaps(bounds) || clippedTransfer)) {
        box = _find(
          cargoShape ? 'gameplay-cargo-picker' : 'vertical-area-panel',
        );
        cargoShape = false;
      }
      Path? path;
      if (box != null) {
        final placement = cue?.cargoId == null
            ? null
            : widget.layout.byId[cue!.cargoId];
        path = cargoShape && placement != null
            ? (placement.physicalFootprint != null
                  ? PhysicalCargoClipper(placement).getClip(box.size)
                  : Pro04CargoClipper(
                      long:
                          widget.controller.session.state.transfer
                              .locate(cue!.cargoId!)!
                              .cargo
                              .capacityUnits >
                          1,
                      vertical: placement.rotation.swapsAxes,
                    ).getClip(box.size))
            : (Path()..addRRect(
                RRect.fromRectAndRadius(
                  Offset.zero & box.size,
                  const Radius.circular(8),
                ),
              ));
        path = path.transform(box.getTransformTo(root).storage);
        final arena = cargoShape ? _find('dense-arena') : null;
        path = Path.combine(
          PathOperation.intersect,
          path,
          Path()
            ..addRect(arena == null ? bounds : rect(arena).intersect(bounds)),
        );
      }
      final pause = _find('dense-pause'),
          storage = _find('dense-storage'),
          picker = _find('gameplay-cargo-picker');
      final ships = _find('gameplay-berths');
      final center = _find('gameplay-control-center');
      // Measure all visible loads in one traversal. Keep optional help in an
      // empty aisle whenever one exists, including for non-cargo lessons.
      Rect? cargoEnvelope;
      void measure(Element element) {
        if (element.widget.key case ValueKey<String>(value: final key)
            when key.startsWith('arena-') && key != 'arena-camera') {
          final object = element.findRenderObject();
          if (object is RenderBox && object.attached && object.hasSize) {
            final r = rect(object).intersect(bounds);
            if (!r.isEmpty)
              cargoEnvelope = cargoEnvelope?.expandToInclude(r) ?? r;
          }
          return;
        }
        element.visitChildElements(measure);
      }

      widget.rootKey.currentContext?.visitChildElements(measure);
      final protected = <Rect>[
        if (cue?.cargoId != null)
          if (_find('arena-${cue!.cargoId!.value}') case final RenderBox cargo)
            rect(cargo),
        if (center != null)
          Rect.fromLTRB(0, 0, root.size.width, rect(center).top),
        for (final key in [
          'compact-harbor-summary',
          'gameplay-settings',
          'assistance-menu',
          'journey-checkpoint-menu',
          'gameplay-port-heading',
          'vertical-area-panel',
          'open-transformation',
          'future-wait',
          'future-next',
          'future-cancel',
        ])
          if (_find(key) case final RenderBox b) rect(b),
      ];
      setState(() {
        _capturedKey = cue?.targetKey;
        _path = path;
        _target = path?.getBounds();
        _pause = pause == null ? Rect.zero : rect(pause);
        _ships = ships == null ? Rect.zero : rect(ships);
        _protected = protected;
        _cargoEnvelope = cargoEnvelope;
        _bottom = storage == null ? Rect.zero : rect(storage);
        if (picker != null) _bottom = _bottom.expandToInclude(rect(picker));
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller, cue = c.cue;
    if (cue == null && !c.saveFailed) return const SizedBox.shrink();
    if (!c.saveFailed &&
        (_capturedKey != cue?.targetKey ||
            _target == null ||
            _target!.isEmpty)) {
      return const SizedBox.shrink();
    }
    final p = PrototypeL10n(context);
    final copy = cue == null
        ? null
        : p.contextualLesson(
            cue.lesson.id,
            selected: !cue.targetKey.startsWith('arena-'),
          );
    return Stack(
      children: [
        if (!c.saveFailed && _path != null)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                key: const ValueKey('contextual-highlight'),
                painter: _TutorialHighlight(_path!),
              ),
            ),
          ),
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final blocks = <Rect>[
                if (_target != null) _target!.inflate(6),
                _pause,
                _bottom,
                _ships,
                ..._protected,
              ];
              var placement = _TutorialCardPlacement(blocks);
              if (_cargoEnvelope case final Rect cargo) {
                final clear = _TutorialCardPlacement([...blocks, cargo]);
                if (clear.area(constraints.biggest) != null) placement = clear;
              }
              final area = placement.area(constraints.biggest);
              // Never fall back to covering a protected game control.
              if (area == null) return const SizedBox.shrink();
              return CustomSingleChildLayout(
                delegate: placement,
                child: _TutorialCard(
                  controller: c,
                  copy: copy,
                  compact: area.height < 112,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _TutorialHighlight extends CustomPainter {
  const _TutorialHighlight(this.path);
  final Path path;
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    path,
    Paint()
      ..color = const Color(0xFFFFD260)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2,
  );
  @override
  bool shouldRepaint(_TutorialHighlight old) => old.path != path;
}

/// One shared component; only copy and the small vector icon vary by mechanic.
class _TutorialCard extends StatelessWidget {
  const _TutorialCard({
    required this.controller,
    required this.copy,
    required this.compact,
  });
  final ContextualTutorialController controller;
  final ({String mechanic, String title, String body})? copy;
  final bool compact;
  IconData get icon => switch (controller.cue?.lesson) {
    ContextualLesson.selection => Icons.touch_app_rounded,
    ContextualLesson.shipping => Icons.directions_boat_rounded,
    ContextualLesson.layers => Icons.layers_rounded,
    ContextualLesson.balance => Icons.balance_rounded,
    ContextualLesson.storage => Icons.inventory_2_rounded,
    ContextualLesson.transfer => Icons.swap_horiz_rounded,
    ContextualLesson.linked => Icons.link_rounded,
    ContextualLesson.future => Icons.schedule_rounded,
    ContextualLesson.undo => Icons.undo_rounded,
    ContextualLesson.outcome => Icons.flag_rounded,
    null => Icons.info_outline_rounded,
  };
  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context), c = controller;
    final text = Theme.of(context).textTheme;
    final content = SingleChildScrollView(
      key: const ValueKey('contextual-copy-scroll'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!c.saveFailed && !compact)
            Text(
              copy!.mechanic,
              style: text.labelSmall?.copyWith(
                color: const Color(0xFF6FE2D7),
                fontWeight: FontWeight.w700,
              ),
            ),
          Semantics(
            liveRegion: true,
            header: true,
            child: Text(
              c.saveFailed
                  ? p.tutorialSaveError
                  : compact && c.cue?.lesson == ContextualLesson.future
                  ? (p.tr ? 'Bekle' : 'Wait')
                  : copy!.title,
              key: ValueKey('contextual-title-${c.cue?.lesson.id ?? 'save'}'),
              style: text.titleSmall?.copyWith(
                fontSize: compact ? 13 : null,
                color: const Color(0xFFFFD980),
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
          ),
          if (!c.saveFailed && compact)
            Text(
              copy!.mechanic,
              style: text.labelSmall?.copyWith(
                color: const Color(0xFF6FE2D7),
                fontWeight: FontWeight.w700,
              ),
            ),
          if (!c.saveFailed)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                copy!.body,
                style: text.bodySmall?.copyWith(
                  color: const Color(0xFFF0F7F8),
                  height: 1.2,
                ),
              ),
            ),
        ],
      ),
    );
    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Tooltip(
          message: c.saveFailed ? p.tutorialRetry : p.tutorialSkipHint,
          child: TextButton(
            key: const ValueKey('contextual-skip'),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF85ECE1),
              backgroundColor: Colors.transparent,
              textStyle: text.labelMedium,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: const Size(44, 44),
            ),
            onPressed: c.saveFailed ? c.retrySave : c.skipContextual,
            child: Text(c.saveFailed ? p.tutorialRetry : p.tutorialSkip),
          ),
        ),
        IconButton(
          key: const ValueKey('contextual-close'),
          tooltip: p.tutorialCloseHint,
          style: IconButton.styleFrom(backgroundColor: Colors.transparent),
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          onPressed: c.closeContextual,
          icon: const Icon(
            Icons.close_rounded,
            color: Color(0xFFF0F7F8),
            size: 18,
          ),
        ),
      ],
    );
    return Material(
      key: const ValueKey('contextual-tutorial-card'),
      color: const Color(0xFF0B2E46),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE7BD70)),
      ),
      child: Container(
        padding: compact
            ? const EdgeInsets.symmetric(horizontal: 4)
            : const EdgeInsets.fromLTRB(8, 6, 4, 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF174E62), Color(0xFF0B2E46)],
          ),
        ),
        child: compact
            ? Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Icon(icon, color: const Color(0xFFFFD980), size: 18),
                  ),
                  Expanded(child: content),
                  controls,
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          margin: const EdgeInsets.only(right: 7),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0C344C),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFF3F9EAA)),
                          ),
                          child: Icon(
                            icon,
                            color: const Color(0xFFFFD980),
                            size: 19,
                          ),
                        ),
                        Expanded(child: content),
                      ],
                    ),
                  ),
                  Align(alignment: Alignment.centerRight, child: controls),
                ],
              ),
      ),
    );
  }
}

class _TutorialCardPlacement extends SingleChildLayoutDelegate {
  _TutorialCardPlacement(this.blocks);
  final List<Rect> blocks;
  Rect? area(Size size) {
    return _area(size, 3, 54) ?? _area(size, 0, 44);
  }

  Rect? _area(Size size, double clearance, double minHeight) {
    final bounds = Rect.fromLTWH(4, 4, size.width - 8, size.height - 8);
    var free = <Rect>[bounds];
    for (final raw in blocks.where((r) => !r.isEmpty)) {
      final block = raw.inflate(clearance).intersect(bounds);
      if (block.isEmpty) continue;
      final next = <Rect>[];
      for (final r in free) {
        if (!r.overlaps(block)) {
          next.add(r);
          continue;
        }
        if (block.left > r.left)
          next.add(Rect.fromLTRB(r.left, r.top, block.left, r.bottom));
        if (block.right < r.right)
          next.add(Rect.fromLTRB(block.right, r.top, r.right, r.bottom));
        if (block.top > r.top)
          next.add(Rect.fromLTRB(r.left, r.top, r.right, block.top));
        if (block.bottom < r.bottom)
          next.add(Rect.fromLTRB(r.left, block.bottom, r.right, r.bottom));
      }
      free = next
          .where((r) => r.width >= 180 && r.height >= minHeight)
          .toList();
    }
    if (free.isEmpty) return null;
    // Readable regular card first; a scrollable horizontal strip is the safe
    // short-gap alternative. Neither changes the underlying game layout.
    double score(Rect r) => math.min(r.width, 328) * math.min(r.height, 180);
    free.sort((a, b) => score(b).compareTo(score(a)));
    final r = free.first;
    return Rect.fromLTWH(
      r.left,
      r.top,
      math.min(r.width, 328),
      math.min(r.height, 180),
    );
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final r = area(constraints.biggest)!;
    return BoxConstraints(maxWidth: r.width, maxHeight: r.height);
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) => area(size)!.topLeft;
  @override
  bool shouldRelayout(_TutorialCardPlacement old) => old.blocks != blocks;
}
