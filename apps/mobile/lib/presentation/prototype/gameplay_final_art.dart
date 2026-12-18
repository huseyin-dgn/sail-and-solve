// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../widgets/avatar_visuals.dart';
import '../widgets/harbor_reward_art.dart';
import '../widgets/harbor_stage.dart';

class GameplayHeader extends StatelessWidget {
  const GameplayHeader({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final app = context
        .dependOnInheritedWidgetOfExactType<AppScope>()
        ?.notifier;
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    final profile = app?.profile;
    final compact = MediaQuery.sizeOf(context).height < 640;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: _capsule,
                  child: Row(
                    children: [
                      if (profile != null)
                        ClipOval(
                          child: Image.asset(
                            profile.avatar.artAsset,
                            width: compact ? 28 : 36,
                            height: compact ? 28 : 36,
                            cacheWidth: 72,
                          ),
                        ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${profile?.name ?? (tr ? 'Kaptan' : 'Captain')} · ${tr ? 'Seviye' : 'Level'} ${app?.playerXp.level ?? '—'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: const Color(0xFFFFF0D2),
                                fontSize: compact ? 9 : 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            LinearProgressIndicator(
                              value: app?.playerXp.fraction ?? 0,
                              minHeight: 4,
                              color: const Color(0xFFFFCF45),
                              backgroundColor: const Color(0xFF062B47),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 5),
              SizedBox(
                key: const ValueKey('gameplay-logo'),
                width: compact ? 68 : 82,
                child: HarborPageLogo(height: compact ? 32 : 40),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        decoration: _capsule,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          children: [
                            const HarborCoin(size: 20),
                            const SizedBox(width: 3),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${app?.playerProgression.wallet.balance ?? '—'}',
                                  style: const TextStyle(
                                    color: Color(0xFFFFF0D2),
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 30,
                              height: 32,
                              child: IconButton(
                                key: const ValueKey('gameplay-store'),
                                padding: EdgeInsets.zero,
                                tooltip: tr ? 'Mağaza' : 'Store',
                                onPressed: app == null
                                    ? null
                                    : () => Navigator.pushNamed(
                                        context,
                                        '/store',
                                      ),
                                icon: const Icon(
                                  Icons.add_circle,
                                  color: Color(0xFF65D977),
                                  size: 26,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 30,
                      child: IconButton(
                        key: const ValueKey('gameplay-settings'),
                        padding: EdgeInsets.zero,
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFF123C67),
                          side: const BorderSide(
                            color: Color(0xFF91BDE4),
                            width: 1.5,
                          ),
                        ),
                        tooltip: tr ? 'Ayarlar' : 'Settings',
                        onPressed: () =>
                            Navigator.pushNamed(context, '/settings'),
                        icon: const Icon(
                          Icons.settings,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        child,
      ],
    );
  }
}

final _capsule = BoxDecoration(
  borderRadius: BorderRadius.circular(18),
  gradient: const LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF235C88), Color(0xFF082B4B)],
  ),
  border: Border.all(color: const Color(0xFF80AED6), width: 1.5),
  boxShadow: const [BoxShadow(color: Color(0x99032139), offset: Offset(0, 2))],
);

class GameplayArenaStage extends StatelessWidget {
  const GameplayArenaStage({required this.child, this.camera, super.key});
  final Widget child;
  final Matrix4? camera;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      color: const Color(0xFFCBD0CA),
      border: Border.all(color: const Color(0xFF647C91), width: 2),
      boxShadow: const [
        BoxShadow(
          color: Color(0xFF173C63),
          offset: Offset(0, 4),
          blurRadius: 3,
        ),
      ],
    ),
    child: CustomPaint(
      painter: camera == null
          ? const GameplayStoneGrid()
          : ProjectedQuayFloor(camera!),
      foregroundPainter: const GameplayPlatformRim(),
      child: Padding(padding: const EdgeInsets.all(8), child: child),
    ),
  );
}

class GameplayPlatformRim extends CustomPainter {
  const GameplayPlatformRim({this.scale = 1});
  final double scale;
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(scale);
    final s = Size(size.width / scale, size.height / scale);
    final p = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke;
    final edge = RRect.fromRectAndRadius(
      (Offset.zero & s).deflate(3),
      const Radius.circular(12),
    );
    c.drawRRect(
      edge,
      p
        ..strokeWidth = 5
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFD0DEEA), Color(0xFF6F879A), Color(0xFFBAC9D4)],
        ).createShader(Offset.zero & s),
    );
    p.shader = null;
    c.drawRRect(
      edge.deflate(2),
      p
        ..strokeWidth = 1
        ..color = const Color(0xFF5D7081),
    );
    // Short safety tabs on the metal rim, never an extra cargo cell or target.
    c.save();
    c.clipRRect(edge);
    p.style = PaintingStyle.fill;
    for (final y in [0.0, s.height - 6]) {
      for (final x in [s.width * .16, s.width * .48, s.width * .80]) {
        c.drawRect(
          Rect.fromLTWH(x, y, 20, 6),
          p..color = const Color(0xFF566574),
        );
        c.drawPath(
          Path()
            ..moveTo(x + 2, y)
            ..lineTo(x + 11, y)
            ..lineTo(x + 6, y + 6)
            ..lineTo(x - 3, y + 6)
            ..close(),
          p..color = const Color(0xFFFFCE52),
        );
      }
    }
    c.restore();
    c.restore();
  }

  @override
  bool shouldRepaint(GameplayPlatformRim oldDelegate) =>
      oldDelegate.scale != scale;
}

/// The restored viewport platform uses the cargo camera for its decorative
/// stone pitch; extending the floor never creates a new cargo/hit surface.
class ProjectedQuayFloor extends CustomPainter {
  ProjectedQuayFloor(Matrix4 camera) : camera = Matrix4.copy(camera);
  final Matrix4 camera;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final visible = MatrixUtils.transformRect(
      Matrix4.inverted(camera),
      Rect.fromLTWH(8, 4, size.width, size.height),
    );
    final left = (visible.left / 10).floor() * 10.0 - 10;
    final top = (visible.top / 10).floor() * 10.0 - 10;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(-8, -4);
    canvas.transform(camera.storage);
    canvas.translate(left, top);
    const GameplayStoneGrid(
      cellSize: 10,
    ).paint(canvas, Size(visible.right - left + 20, visible.bottom - top + 20));
    canvas.restore();
  }

  @override
  bool shouldRepaint(ProjectedQuayFloor old) => old.camera != camera;
}

class GameplayStoneGrid extends CustomPainter {
  const GameplayStoneGrid({this.cellSize = 40});
  final double cellSize;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(cellSize * .3),
      ),
    );
    final p = Paint()..isAntiAlias = true;
    canvas.drawRect(Offset.zero & size, p..color = const Color(0xFFADA99F));
    final gap = cellSize * .025;
    for (var row = 0; row * cellSize < size.height; row++) {
      for (var col = 0; col * cellSize < size.width; col++) {
        final tile = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            col * cellSize + gap,
            row * cellSize + gap,
            cellSize - gap * 2,
            cellSize - gap * 2,
          ),
          Radius.circular(cellSize * .07),
        );
        final warm = (row + col) % 3 != 0;
        canvas.drawRRect(
          tile,
          p
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: warm
                  ? const [Color(0xFFF0E7D6), Color(0xFFD6CDBE)]
                  : const [Color(0xFFE8E7DE), Color(0xFFCBCBC2)],
            ).createShader(tile.outerRect),
        );
        p.shader = null;
        canvas.drawRRect(
          tile.deflate(gap * .4),
          p
            ..style = PaintingStyle.stroke
            ..strokeWidth = gap * .65
            ..color = const Color(0xAAFFF9E9),
        );
        p.style = PaintingStyle.fill;
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(GameplayStoneGrid oldDelegate) =>
      oldDelegate.cellSize != cellSize;
}

class GameplayRails extends CustomPainter {
  const GameplayRails();
  @override
  void paint(Canvas c, Size s) {
    final p = Paint();
    for (double x = 0; x < s.width; x += 18) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, s.height - 20, 8, 18),
          const Radius.circular(2),
        ),
        p..color = const Color(0xFF746C65),
      );
    }
    for (final y in [s.height - 17, s.height - 4]) {
      c.drawRect(
        Rect.fromLTWH(0, y, s.width, 4),
        p..color = const Color(0xFF3B424C),
      );
      c.drawRect(
        Rect.fromLTWH(0, y, s.width, 1.5),
        p..color = const Color(0xFFC5D9E8),
      );
    }
  }

  @override
  bool shouldRepaint(GameplayRails oldDelegate) => false;
}
