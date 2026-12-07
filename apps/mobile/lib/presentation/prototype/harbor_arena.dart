import 'dart:math' as math;

// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/harbor_session.dart';
import 'prototype_l10n.dart';

Color cargoColor(EntityId? id) => switch (id?.value) {
  'red' || 'physical-advanced-v1/red' => const Color(0xFFEF735B),
  'blue' || 'physical-advanced-v1/blue' => const Color(0xFF5989E8),
  'yellow' || 'gold' || 'physical-advanced-v1/gold' => const Color(0xFFF6BD43),
  'physical-advanced-v1/raw-red' => const Color(0xFF913F64),
  'physical-advanced-v1/raw-blue' => const Color(0xFF47538D),
  'physical-advanced-v1/raw-gold' => const Color(0xFF9A7038),
  'green' => const Color(0xFF67A85B),
  'white' || 'cream' => const Color(0xFFE4DFCF),
  'teal' => const Color(0xFF48BEAB),
  _ => const Color(0xFFB7C4CE),
};

/// Geometry is presentation-only. Cargo membership always comes from Core.
final class _Layout {
  _Layout(GameState state, this.width, double textScale) {
    storageHeaderHeight = math.max(42, textScale * 40);
    final wagons = state.transfer.yard.activeTrains
        .expand((t) => t.activeWagons)
        .toList();
    final columns = width >= 860
        ? 3
        : width >= 570
        ? 2
        : 1;
    final wagonWidth = (width - 32 - (columns - 1) * 16) / columns;
    for (var i = 0; i < wagons.length; i++) {
      final wagon = wagons[i];
      final box = Rect.fromLTWH(
        16 + i % columns * (wagonWidth + 16),
        205 + i ~/ columns * 210,
        wagonWidth,
        180,
      );
      wagonBoxes[wagon.id] = box;
      for (final c in wagon.cargo) {
        final access = wagon.accessFor(c.id)!;
        final col = (access.position?.column ?? 0) ~/ 2;
        final row = access.position?.row ?? 0;
        cargo[c.id] = Rect.fromLTWH(
          box.left + col * wagonWidth / 4,
          box.top + 8 + row * 66 - access.layer * 7 + (col.isOdd ? 5 : 0),
          wagonWidth / 4,
          64,
        );
      }
    }
    final rows = (wagons.length / columns).ceil();
    storageY = 225 + rows * 210;
    final storageColumns = math.max(4, (width / 85).floor());
    for (var i = 0; i < state.transfer.storage.cargo.length; i++) {
      cargo[state.transfer.storage.cargo[i].id] = Rect.fromLTWH(
        16 + i % storageColumns * (width - 32) / storageColumns,
        storageY + storageHeaderHeight + i ~/ storageColumns * 65,
        (width - 32) / storageColumns,
        64,
      );
    }
    for (var i = 0; i < state.transfer.fleet.loadingPoints.length; i++) {
      final ship = state.transfer.fleet.loadingPoints[i].ship;
      if (ship == null) continue;
      for (final c in ship.loadedCargo) {
        cargo[c.id] = Rect.fromLTWH((i + .5) * width / 3 - 28, 100, 56, 48);
      }
    }
    height = storageY + storageHeaderHeight + 160;
  }
  final double width;
  final cargo = <EntityId, Rect>{};
  final wagonBoxes = <EntityId, Rect>{};
  late final double storageHeaderHeight;
  late final double storageY;
  late final double height;
}

class HarborArena extends StatelessWidget {
  const HarborArena({
    required this.session,
    required this.progress,
    required this.onCargo,
    required this.onShip,
    super.key,
  });
  final HarborSession session;
  final double progress;
  final ValueChanged<EntityId> onCargo;
  final ValueChanged<EntityId> onShip;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final state = session.state;
      final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final layout = _Layout(state, bounds.maxWidth, textScale);
      final before = session.transition?.before;
      final oldLayout = before == null
          ? null
          : _Layout(before, bounds.maxWidth, textScale);
      final events = session.transition?.result.events ?? <GameEvent>[];
      final moving = events
          .where((e) => e.kind == GameEventKind.cargoMoved)
          .firstOrNull
          ?.subjectId;
      final p = PrototypeL10n(context);
      final view = session.view;
      final noMotion = MediaQuery.disableAnimationsOf(context);
      return SizedBox(
        height: layout.height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _GroundPainter(layout, p)),
              ),
              for (var i = 0; i < view.loadingPoints.length; i++)
                Positioned(
                  left: i * bounds.maxWidth / 3 + 4,
                  top: 14,
                  width: bounds.maxWidth / 3 - 8,
                  height: 172,
                  child: _Dock(
                    view: view.loadingPoints[i],
                    index: i,
                    progress: progress,
                    arriving: events.any(
                      (e) =>
                          e.kind == GameEventKind.shipArrived &&
                          e.ownerId == view.loadingPoints[i].id,
                    ),
                    onTap: session.canInteract
                        ? () => onShip(view.loadingPoints[i].id)
                        : null,
                  ),
                ),
              for (final e in events.where(
                (e) => e.kind == GameEventKind.shipDeparted,
              ))
                if (before != null)
                  Builder(
                    builder: (context) {
                      final index = before.transfer.fleet.loadingPoints
                          .indexWhere((d) => d.id == e.ownerId);
                      final ship = before.transfer.fleet
                          .pointById(e.ownerId!)
                          ?.ship;
                      if (ship == null) return const SizedBox.shrink();
                      return Positioned(
                        left:
                            index * bounds.maxWidth / 3 +
                            8 +
                            progress * bounds.maxWidth,
                        top: 38 - progress * 60,
                        width: bounds.maxWidth / 3 - 16,
                        height: 90,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: 1 - progress,
                            child: CustomPaint(
                              painter: _ShipPainter(
                                ship.id.value,
                                ship.loadedCargo,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              for (final e in events.where(
                (e) => e.kind == GameEventKind.wagonDeparted,
              ))
                if (oldLayout?.wagonBoxes[e.subjectId] case final Rect box)
                  Positioned.fromRect(
                    rect: box.shift(Offset(-progress * bounds.maxWidth, 0)),
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: 1 - progress,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xFF598078)
                                .withValues(alpha: .3),
                            border: Border.all(
                              color: const Color(0xFF244C53),
                              width: 3,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ),
              for (final wagon in view.activeWagons)
                for (final c in wagon.cargo)
                  if (c.id != moving)
                    AnimatedPositioned.fromRect(
                      key: ValueKey('position-${c.id.value}'),
                      rect: layout.cargo[c.id]!,
                      duration: noMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 450),
                      child: _CargoTile(
                        cargo: c,
                        blocked: wagon.accessFor(c.id)!.blockedBy.isNotEmpty,
                        onTap: session.canInteract ? () => onCargo(c.id) : null,
                      ),
                    ),
              for (final c in view.storage.cargo)
                if (c.id != moving)
                  Positioned.fromRect(
                    rect: layout.cargo[c.id]!,
                    child: _CargoTile(
                      cargo: c,
                      blocked: !view.storage.canRemove(c.id),
                      onTap: session.canInteract ? () => onCargo(c.id) : null,
                    ),
                  ),
              for (final entry in layout.wagonBoxes.entries)
                Positioned(
                  left: entry.value.left + 10,
                  top: entry.value.bottom - 24,
                  width: entry.value.width - 20,
                  child: Text(
                    '${p.t('wagon')} ${int.parse(entry.key.value.split('-').last) + 1}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF234A51),
                    ),
                  ),
                ),
              Positioned(
                left: 18,
                top: layout.storageY - 14,
                right: 18,
                child: Text(
                  '${p.t('depot')}  ${view.storage.usedCapacity}/${view.storage.capacity}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF234A51),
                  ),
                ),
              ),
              if (moving != null && before != null && oldLayout != null)
                Builder(
                  builder: (context) {
                    final from = oldLayout.cargo[moving];
                    var to = layout.cargo[moving];
                    final located = state.transfer.locate(moving);
                    if (to == null &&
                        located?.kind == CargoLocationKind.departedShip) {
                      final dock = before.transfer.fleet.loadingPoints
                          .indexWhere(
                            (d) => d.ship?.id == located!.address.ownerId,
                          );
                      if (dock >= 0)
                        to = Rect.fromLTWH(
                          (dock + .5) * bounds.maxWidth / 3 - 28,
                          75,
                          56,
                          48,
                        );
                    }
                    final item = before.transfer.locate(moving)?.cargo;
                    if (from == null || to == null || item == null)
                      return const SizedBox.shrink();
                    final rect = Rect.lerp(
                      from,
                      to,
                      Curves.easeInOutCubic.transform(progress),
                    )!.shift(Offset(0, -math.sin(progress * math.pi) * 70));
                    return Positioned.fromRect(
                      rect: rect,
                      child: IgnorePointer(
                        child: ExcludeSemantics(
                          child: _CargoTile(cargo: item, blocked: false),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _CargoTile extends StatelessWidget {
  const _CargoTile({required this.cargo, required this.blocked, this.onTap});
  final CargoContainer cargo;
  final bool blocked;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context);
    final label =
        '${p.color(cargo.properties.colorId)} • ${p.t('capacity')} ${cargo.capacityUnits} • ${p.t('weight')} ${cargo.weight}${blocked ? ' • ${p.t('blocked')}' : ''}';
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          key: ValueKey(cargo.id.value),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedOpacity(
            opacity: blocked ? .68 : 1,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 250),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(3, 2, 3, 8),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: CargoPainter(
                        cargoColor(cargo.properties.colorId),
                        cargo.capacityUnits,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    bottom: 6,
                    child: Text(
                      '${cargo.capacityUnits}',
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        shadows: [Shadow(color: Colors.black54, blurRadius: 2)],
                      ),
                    ),
                  ),
                  if (blocked)
                    const Positioned(
                      right: 9,
                      bottom: 6,
                      child: Icon(
                        Icons.lock_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CargoPainter extends CustomPainter {
  const CargoPainter(this.color, this.units);
  final Color color;
  final int units;
  @override
  void paint(Canvas c, Size s) {
    final inset = units == 1 ? s.width * .13 : 0.0;
    final x = inset, w = s.width - inset * 2, h = s.height;
    Path face(List<Offset> points) => Path()..addPolygon(points, true);
    c.drawOval(
      Rect.fromLTWH(2, h - 6, s.width - 2, 8),
      Paint()..color = const Color(0x330A4050),
    );
    c.drawPath(
      face([
        Offset(x, 14),
        Offset(x + w - 12, 4),
        Offset(x + w - 12, h - 10),
        Offset(x, h),
      ]),
      Paint()..color = color,
    );
    c.drawPath(
      face([
        Offset(x, 14),
        Offset(x + 12, 0),
        Offset(x + w, 0),
        Offset(x + w - 12, 14),
      ]),
      Paint()..color = Color.lerp(color, Colors.white, .32)!,
    );
    c.drawPath(
      face([
        Offset(x + w - 12, 14),
        Offset(x + w, 0),
        Offset(x + w, h - 22),
        Offset(x + w - 12, h - 10),
      ]),
      Paint()..color = Color.lerp(color, Colors.black, .2)!,
    );
    final stroke = Paint()
      ..color = const Color(0x330A4050)
      ..strokeWidth = 1.4;
    for (var i = 1; i < 6; i++) {
      final dx = x + (w - 12) * i / 6;
      c.drawLine(Offset(dx, 18), Offset(dx, h - 5 - (dx - x) / w * 9), stroke);
    }
  }

  @override
  bool shouldRepaint(CargoPainter old) =>
      old.color != color || old.units != units;
}

class _Dock extends StatelessWidget {
  const _Dock({
    required this.view,
    required this.index,
    required this.progress,
    required this.arriving,
    this.onTap,
  });
  final GameDockView view;
  final int index;
  final double progress;
  final bool arriving;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context);
    final ship = view.ship;
    return Semantics(
      button: true,
      label: ship == null
          ? p.t('emptyDock')
          : '${p.t('ship')} ${String.fromCharCode(65 + index)}',
      child: InkWell(
        key: ValueKey(view.id.value),
        onTap: onTap,
        child: Column(
          children: [
            Text(
              String.fromCharCode(65 + index),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
              ),
            ),
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: ship == null
                    ? const Icon(Icons.anchor_rounded, color: Colors.white54)
                    : Opacity(
                        opacity: arriving ? progress : 1,
                        child: Transform.translate(
                          offset: Offset(
                            arriving ? -(1 - progress) * 100 : 0,
                            0,
                          ),
                          child: CustomPaint(
                            painter: _ShipPainter(
                              ship.id.value,
                              ship.loadedCargo,
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            if (ship != null) ...[
              Text(
                '${ship.usedCapacity}/${ship.totalCapacity}',
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              LinearProgressIndicator(
                value: ship.usedCapacity / ship.totalCapacity,
                color: const Color(0xFFFFD364),
                backgroundColor: const Color(0x550B5775),
              ),
              const SizedBox(height: 4),
              Text(
                p.color(
                  ship.matching.visibleConditions
                      .whereType<ColorMatch>()
                      .firstOrNull
                      ?.colorId,
                ),
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ShipPainter extends CustomPainter {
  const _ShipPainter(this.name, this.cargo);
  final String name;
  final List<CargoContainer> cargo;
  @override
  void paint(Canvas c, Size s) {
    final hull = Path()
      ..moveTo(s.width * .05, s.height * .5)
      ..lineTo(s.width * .85, s.height * .36)
      ..quadraticBezierTo(
        s.width * 1.05,
        s.height * .51,
        s.width * .88,
        s.height * .72,
      )
      ..lineTo(s.width * .2, s.height * .87)
      ..close();
    c.drawOval(
      Rect.fromLTWH(0, s.height * .48, s.width, s.height * .45),
      Paint()..color = const Color(0x55075972),
    );
    c.drawPath(hull, Paint()..color = const Color(0xFF163D5C));
    c.save();
    c.translate(0, -8);
    c.drawPath(hull, Paint()..color = const Color(0xFFF8F0CF));
    c.restore();
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          s.width * .12,
          s.height * .16,
          s.width * .21,
          s.height * .4,
        ),
        const Radius.circular(4),
      ),
      Paint()..color = Colors.white,
    );
    c.drawRect(
      Rect.fromLTWH(s.width * .12, s.height * .16, s.width * .21, 6),
      Paint()..color = const Color(0xFFEA7B60),
    );
    c.drawRect(
      Rect.fromLTWH(s.width * .17, s.height * .32, s.width * .1, 5),
      Paint()..color = const Color(0xFF75C5DB),
    );
    for (var i = 0; i < cargo.length; i++) {
      c.save();
      c.translate(
        s.width * (.37 + i % 3 * .15),
        s.height * (.35 + i ~/ 3 * .15),
      );
      CargoPainter(
        cargoColor(cargo[i].properties.colorId),
        cargo[i].capacityUnits,
      ).paint(c, Size(s.width * .17, s.height * .23));
      c.restore();
    }
    for (var i = 0; i < 4; i++) {
      c.drawCircle(
        Offset(s.width * (.3 + i * .13), s.height * .73 - i * 2),
        2,
        Paint()..color = const Color(0xFFFFD36E),
      );
    }
  }

  @override
  bool shouldRepaint(_ShipPainter old) =>
      old.name != name || old.cargo != cargo;
}

class _GroundPainter extends CustomPainter {
  const _GroundPainter(this.layout, this.copy);
  final _Layout layout;
  final PrototypeL10n copy;
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1D9EBB), Color(0xFF74D5D5)],
        ).createShader(Offset.zero & s),
    );
    final ripple = Paint()
      ..color = Colors.white.withValues(alpha: .2)
      ..strokeWidth = 2;
    for (double y = 26; y < 200; y += 32) {
      for (double x = 15; x < s.width; x += 68) {
        c.drawLine(Offset(x, y), Offset(x + 27, y - 4), ripple);
      }
    }
    final quay = Path()
      ..moveTo(0, 184)
      ..lineTo(s.width, 160)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(quay, Paint()..color = const Color(0xFFEBD5AC));
    c.drawLine(
      const Offset(0, 184),
      Offset(s.width, 160),
      Paint()
        ..color = const Color(0xFF927D64)
        ..strokeWidth = 8,
    );
    for (final box in layout.wagonBoxes.values) {
      c.drawLine(
        Offset(0, box.bottom - 8),
        Offset(s.width, box.bottom - 8),
        Paint()
          ..color = const Color(0xFFB1A28B)
          ..strokeWidth = 2,
      );
      c.drawLine(
        Offset(0, box.bottom + 6),
        Offset(s.width, box.bottom + 6),
        Paint()
          ..color = const Color(0xFFB1A28B)
          ..strokeWidth = 2,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(12)),
        Paint()..color = const Color(0xFF7D9990),
      );
      c.drawRRect(
        RRect.fromRectAndRadius(box.deflate(4), const Radius.circular(10)),
        Paint()..color = const Color(0xFFB3C3A9),
      );
      for (final x in [box.left + 22, box.right - 22]) {
        c.drawCircle(
          Offset(x, box.bottom + 2),
          8,
          Paint()..color = const Color(0xFF31515A),
        );
      }
    }
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          8,
          layout.storageY - 25,
          s.width - 16,
          layout.storageHeaderHeight + 160,
        ),
        const Radius.circular(16),
      ),
      Paint()..color = const Color(0xFFD9BA88),
    );
    // Separate quay furniture: bollards, ropes and a small crane silhouette.
    for (var i = 0; i < 3; i++) {
      final x = (i + .5) * s.width / 3;
      c.drawOval(
        Rect.fromCenter(center: Offset(x, 172), width: 20, height: 9),
        Paint()..color = const Color(0xFF345567),
      );
    }
  }

  @override
  bool shouldRepaint(_GroundPainter old) => old.layout != layout;
}
