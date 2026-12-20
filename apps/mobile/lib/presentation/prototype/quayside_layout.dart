// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'consequence_widgets.dart';

/// Keeps one live arena and one coordinate transform in both orientations.
/// The input list retains the existing portrait order; in landscape only the
/// composition changes, never the command controllers or the arena geometry.
class QuaysideLayout extends StatelessWidget {
  const QuaysideLayout({
    required this.children,
    required this.actions,
    required this.mechanics,
    this.queue = const SizedBox.shrink(),
    this.wagonStrip = const SizedBox.shrink(),
    this.sideDocks = false,
    super.key,
  });
  final List<Widget> children;
  final Widget actions, mechanics, queue, wagonStrip;
  final bool sideDocks;

  Widget _sideBoard(Widget arena, Widget docks) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(child: arena),
      SizedBox(width: 144, child: docks),
    ],
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final wide =
          bounds.maxWidth >= bounds.maxHeight * 1.15 &&
          (bounds.maxWidth >= 900 ||
              (bounds.maxHeight < 450 && bounds.maxWidth >= 600));
      // A short screen needs the original full-height arena. The same
      // queue and wagon information is available in the header summary.
      final compact = MediaQuery.sizeOf(context).height < 640;

      final arenaIndex = children.indexWhere((w) => w is Flexible);
      if (arenaIndex < 2) return Column(children: children);
      final arena = (children[arenaIndex] as Flexible).child;
      final docks = children[arenaIndex - 1];
      final controls = children.sublist(1, arenaIndex - 1);
      final stations = children.sublist(arenaIndex + 1, children.length - 1);
      if (!wide) {
        final areas = controls.whereType<ConsequenceControls>().toList();
        return Column(
          children: [
            children.first,
            ...controls.where((w) => w is! ConsequenceControls),
            if (!sideDocks) docks,
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (areas.isNotEmpty)
                    SizedBox(
                      key: const ValueKey('vertical-area-panel'),
                      width: bounds.maxWidth < 350
                          ? 56
                          : bounds.maxWidth < 390
                          ? 64
                          : 76,
                      child: areas.single,
                    ),
                  Expanded(child: sideDocks ? _sideBoard(arena, docks) : arena),
                ],
              ),
            ),
            ...stations,
            children.last,
            SizedBox(
              height: compact
                  ? 44
                  : bounds.maxWidth < 600
                  ? 52
                  : 58,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final w in (actions as Column).children)
                      SizedBox(width: bounds.maxWidth / 3, child: w),
                  ],
                ),
              ),
            ),
          ],
        );
      }
      return Column(
        key: const ValueKey('quayside-landscape'),
        children: [
          children.first,
          if (!compact) queue,
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 180,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 4, 8),
                    child: SingleChildScrollView(
                      child: Column(
                        children: [mechanics, ...controls, ...stations],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      if (sideDocks)
                        Expanded(child: _sideBoard(arena, docks))
                      else ...[
                        docks,
                        Expanded(child: arena),
                      ],
                      children.last,
                    ],
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 8, 8),
                    child: SingleChildScrollView(child: actions),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class QuaysideControl extends StatelessWidget {
  const QuaysideControl({
    required this.label,
    required this.icon,
    required this.count,
    required this.onPressed,
    super.key,
  });
  final String label, count;
  final IconData icon;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) {
    final hint = icon == Icons.lightbulb_outline;
    final colors = icon == Icons.undo_rounded
        ? const [Color(0xFF66DEFF), Color(0xFF159CF5), Color(0xFF0056BE)]
        : hint
        ? const [Color(0xFFC3A2FF), Color(0xFF8651F5), Color(0xFF4721B7)]
        : const [Color(0xFF65F0BB), Color(0xFF0DBB77), Color(0xFF007B4A)];
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: onPressed == null
                    ? colors
                          .map(
                            (c) => Color.lerp(c, const Color(0xFF8294A5), .55)!,
                          )
                          .toList()
                    : colors,
              ),
              border: Border.all(color: const Color(0xFFBCDFFF), width: 2.5),
              boxShadow: const [
                BoxShadow(color: Color(0xDD072A40), offset: Offset(0, 4)),
                BoxShadow(color: Color(0xFF4A8FA8), offset: Offset(0, 2)),
              ],
            ),
            child: TextButton(
              onPressed: onPressed,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const EdgeInsets.symmetric(horizontal: 7),
                foregroundColor: const Color(0xFFFFF0D2),
                disabledForegroundColor: const Color(0xFFE3EDF5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: SizedBox(
                height: 36,
                child: Row(
                  children: [
                    Icon(
                      hint ? Icons.lightbulb_rounded : icon,
                      size: 28,
                      color: hint ? const Color(0xFFFFE166) : null,
                      shadows: const [
                        Shadow(color: Color(0x77052A48), offset: Offset(0, 2)),
                      ],
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 2,
                          style: TextStyle(
                            fontFamily: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.fontFamily,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (count.isNotEmpty)
            Positioned(
              right: 0,
              top: -4,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFED9D), Color(0xFFFFBA25)],
                  ),
                  boxShadow: const [
                    BoxShadow(color: Color(0x885C3B09), offset: Offset(0, 2)),
                  ],
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFA96E24)),
                ),
                child: Text(
                  count,
                  style: const TextStyle(
                    color: Color(0xFF073B59),
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class QuaysideMechanics extends StatelessWidget {
  const QuaysideMechanics({
    required this.title,
    required this.labels,
    super.key,
  });
  final String title;
  final List<(String, IconData, Color)> labels;
  @override
  Widget build(BuildContext context) => labels.isEmpty
      ? const SizedBox.shrink()
      : Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFEBC6),
            border: Border.all(color: const Color(0xFFD3A252), width: 2),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF62422B),
                  fontWeight: FontWeight.w900,
                ),
              ),
              for (final (label, icon, color) in labels)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(icon, color: Colors.white, size: 23),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          label,
                          style: const TextStyle(
                            color: Color(0xFF143A53),
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
}
