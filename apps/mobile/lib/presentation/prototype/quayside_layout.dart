// ignore: deprecated_member_use
import 'package:flutter/material.dart';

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
          bounds.maxWidth >= 900 && bounds.maxWidth >= bounds.maxHeight * 1.15;
      // A short screen needs the original full-height arena. The same
      // queue and wagon information is available in the header summary.
      final compact = MediaQuery.sizeOf(context).height < 640;
      if (compact && !wide && !sideDocks) {
        return Column(children: children);
      }
      final arenaIndex = children.indexWhere((w) => w is Flexible);
      if (arenaIndex < 2) return Column(children: children);
      final arena = (children[arenaIndex] as Flexible).child;
      final docks = children[arenaIndex - 1];
      final controls = children.sublist(1, arenaIndex - 1);
      final stations = children.sublist(arenaIndex + 1, children.length - 1);
      if (!wide) {
        return Column(
          children: [
            children.first,
            if (!compact) queue,
            ...controls,
            if (sideDocks)
              Expanded(child: _sideBoard(arena, docks))
            else ...[
              docks,
              Expanded(child: arena),
            ],
            if (!compact && bounds.maxHeight >= 520) wagonStrip,
            ...stations,
            children.last,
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
                    padding: const EdgeInsets.fromLTRB(8, 110, 4, 8),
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
                      if (!compact && bounds.maxHeight >= 520) wagonStrip,
                      children.last,
                    ],
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 110, 8, 8),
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF16445E), Color(0xFF092B40)],
        ),
        border: Border.all(color: const Color(0xFFE4BF81), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x663A3428),
            offset: Offset(0, 3),
            blurRadius: 4,
          ),
        ],
      ),
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: const Color(0xFFFFEBCD),
          disabledForegroundColor: const Color(0xFFB4C3CA),
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        child: Row(
          children: [
            Icon(icon, size: 26),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(7),
              decoration: const BoxDecoration(
                color: Color(0xFF124A65),
                shape: BoxShape.circle,
              ),
              child: Text(
                count,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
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
