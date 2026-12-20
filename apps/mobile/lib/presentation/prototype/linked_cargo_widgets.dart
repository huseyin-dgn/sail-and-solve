// SDK compatibility export, consistent with the existing app.
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../development/arena_layout.dart';
import 'prototype_l10n.dart';

class LinkedCargoBadge extends StatelessWidget {
  const LinkedCargoBadge({
    required this.group,
    required this.cargoId,
    required this.selected,
    super.key,
  });
  final LinkedCargoGroup group;
  final EntityId cargoId;
  final bool selected;
  @override
  Widget build(BuildContext context) => Positioned(
    left: 1,
    top: 1,
    child: IgnorePointer(
      child: Semantics(
        label:
            '${PrototypeL10n(context).t('linkedGroup')} ${group.memberIds.length}',
        child: Container(
          key: ValueKey('linked-badge-${cargoId.value}'),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFD541) : const Color(0xFFFFF4D9),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.link, color: Color(0xFF08345D), size: 12),
              Text(
                '${group.memberIds.indexOf(cargoId) + 1}/${group.memberIds.length}',
                textScaler: TextScaler.noScaling,
                style: const TextStyle(color: Color(0xFF08345D), fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class LinkedCargoConnections extends CustomPainter {
  LinkedCargoConnections({
    required this.layout,
    required this.groups,
    required Set<EntityId> visibleIds,
    this.selectedGroupId,
  }) : visibleIds = Set.of(visibleIds);
  final ArenaLayout layout;
  final List<LinkedCargoGroup> groups;
  final Set<EntityId> visibleIds;
  final EntityId? selectedGroupId;
  @override
  void paint(Canvas canvas, Size size) {
    for (final group in groups) {
      if (!group.memberIds.every(visibleIds.contains)) continue;
      final unit = group.memberIds
          .map((id) {
            final placement = layout.byId[id]!;
            return math.min(placement.width, placement.height) * .045;
          })
          .reduce(math.min);
      final paint = Paint()
        ..isAntiAlias = true
        ..strokeCap = StrokeCap.round
        ..color = group.id == selectedGroupId
            ? const Color(0xFFFFD541)
            : const Color(0xDD08345D)
        ..strokeWidth = unit;
      for (var i = 1; i < group.memberIds.length; i++) {
        Offset center(EntityId id) {
          final p = layout.byId[id]!;
          return Offset(p.x + p.width / 2, p.roofY + p.height / 2);
        }

        final a = center(group.memberIds[i - 1]),
            b = center(group.memberIds[i]);
        canvas.drawLine(
          a,
          b,
          Paint()
            ..isAntiAlias = true
            ..strokeCap = StrokeCap.round
            ..strokeWidth = unit * 2.5
            ..color = const Color(0xDFFFFFF1),
        );
        canvas.drawLine(a, b, paint);
        final middle = Offset.lerp(a, b, .5)!;
        canvas.save();
        canvas.translate(middle.dx, middle.dy);
        canvas.rotate(math.atan2(b.dy - a.dy, b.dx - a.dx));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(-unit * 3, -unit * 1.5, unit, unit * 1.5),
            Radius.circular(unit * 1.5),
          ),
          paint..style = PaintingStyle.stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(-unit, -unit * 1.5, unit * 3, unit * 1.5),
            Radius.circular(unit * 1.5),
          ),
          paint,
        );
        paint.style = PaintingStyle.fill;
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(LinkedCargoConnections old) =>
      old.layout != layout ||
      old.groups != groups ||
      old.selectedGroupId != selectedGroupId ||
      old.visibleIds.length != visibleIds.length ||
      !old.visibleIds.containsAll(visibleIds);
}

Future<LinkedCargoDistribution?> chooseLinkedDistribution(
  BuildContext context, {
  required LinkedCargoOptions options,
  required List<LinkedCargoDistribution> distributions,
  required List<GameDockView> docks,
}) => showDialog<LinkedCargoDistribution>(
  context: context,
  builder: (context) {
    final p = PrototypeL10n(context);
    String label(LinkedCargoDistribution distribution) => [
      for (var i = 0; i < options.group!.memberIds.length; i++)
        '${i + 1} → ${String.fromCharCode(65 + docks.indexWhere((dock) => dock.ship?.id == distribution.assignments[options.group!.memberIds[i]]))}',
    ].join('  ·  ');
    return AlertDialog(
      scrollable: true,
      title: Text(p.t('linkedChoose')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < distributions.length; i++)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                key: ValueKey('linked-distribution-$i'),
                onPressed: () => Navigator.pop(context, distributions[i]),
                child: Text(label(distributions[i])),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(p.t('cancel')),
        ),
      ],
    );
  },
);
