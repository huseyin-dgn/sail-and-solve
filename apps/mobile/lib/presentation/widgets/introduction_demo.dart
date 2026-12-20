import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../development/physical_content_routing.dart';
import '../journey/journey_geography.dart';
import '../journey/journey_map.dart' show JourneyMapGeometry;
import '../localization.dart';

/// Read-only catalog bindings. No game session, commands, wallet or save access.
final introductionPorts = [
  for (final level in PhysicalContentRouting.campaign().levels.take(3))
    for (final region in journeyRegions)
      for (final location in region.locations)
        if (journeyLevelLocations[level.id.value] == location.id)
          (region: region, location: location),
];

/// Ephemeral demonstrations: replacing the page disposes all state and motion.
class IntroductionDemo extends StatefulWidget {
  const IntroductionDemo({required this.page, super.key});
  final int page;
  @override
  State<IntroductionDemo> createState() => _IntroductionDemoState();
}

class _IntroductionDemoState extends State<IntroductionDemo>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _motion;
  Future<JourneyMapGeometry>? _map;
  bool _reduced = false, _foreground = true, _resume = false, _entered = false;
  bool _upperMoved = false;
  int _loaded = 0, _movingCargo = -1, _port = 0, _previousPort = 0;
  int? _mode;
  String? _notice;
  bool _invalid = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    )..addStatusListener(_finished);
    if (widget.page == 3)
      _map = JourneyMapGeometry.load(
        introductionPorts.first.region.geometryAsset('overview'),
      );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    final enabled = TickerMode.valuesOf(context).enabled;
    _reduced = reduced;
    if (reduced && _motion.isAnimating) {
      _motion.stop();
      _motion.value = 1;
      _finishDemo();
    }
    if (!enabled && _motion.isAnimating) {
      _resume = true;
      _motion.stop();
    }
    if (enabled && _resume && _foreground && !reduced) {
      _resume = false;
      _motion.forward();
    }
    if (widget.page == 0 && !_entered) {
      _entered = true;
      if (!_reduced && enabled) _play(1800);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground && _motion.isAnimating) {
      _resume = true;
      _motion.stop();
    } else if (_foreground &&
        _resume &&
        !_reduced &&
        TickerMode.valuesOf(context).enabled) {
      _resume = false;
      _motion.forward();
    }
  }

  void _play(int milliseconds) {
    if (_reduced) {
      _motion.value = 1;
      _finishDemo();
      return;
    }
    _motion.duration = Duration(milliseconds: milliseconds);
    if (_foreground && TickerMode.valuesOf(context).enabled)
      _motion.forward(from: 0);
    else {
      _motion.value = 0;
      _resume = true;
    }
  }

  void _finished(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) _finishDemo();
  }

  void _finishDemo() {
    if (!mounted) return;
    setState(() {
      if (widget.page == 0 && !_reduced) _notice = null;
      if (widget.page == 2 && _movingCargo == 0) {
        _upperMoved = true;
        _notice = context.l10n.introPathClear;
      }
      _movingCargo = -1;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _motion.removeStatusListener(_finished);
    _motion.dispose();
    super.dispose();
  }

  void _cargo(int index) {
    if (_movingCargo >= 0) return;
    if ((_loaded & (1 << index)) != 0) return;
    final expected = _loaded == 0 ? 0 : 1;
    setState(() {
      _invalid = index != expected;
      _notice = _invalid
          ? context.l10n.introWrongCargo
          : context.l10n.introCargoLoaded;
      if (!_invalid) {
        _loaded |= 1 << index;
        _movingCargo = index;
      }
    });
    _play(_invalid ? 220 : 560);
  }

  Widget _image(String asset) => Image.asset(
    asset.startsWith('assets/') ? asset : 'assets/art/$asset',
    fit: BoxFit.contain,
    cacheWidth: 640,
    excludeFromSemantics: true,
  );
  Widget _target(String key, String label, VoidCallback onTap, Widget child) =>
      Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          key: ValueKey(key),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: child,
          ),
        ),
      );
  Widget _caption(String text, {Key? key}) => Text(
    text,
    key: key,
    textAlign: TextAlign.center,
    style: const TextStyle(
      fontFamily: 'Roboto',
      fontSize: 13,
      height: 1.15,
      fontWeight: FontWeight.w700,
      color: Color(0xFFF2F9F7),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return RepaintBoundary(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF216C7F), Color(0xFF103854), Color(0xFF082B44)],
          ),
          border: Border.all(color: const Color(0xFF4F9DAB)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x55041225),
              blurRadius: 14,
              offset: Offset(0, 7),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: AnimatedBuilder(
            animation: _motion,
            builder: (context, _) => LayoutBuilder(
              builder: (context, bounds) {
                final t = Curves.easeInOut.transform(_motion.value),
                    w = bounds.maxWidth,
                    h =
                        bounds.maxHeight -
                        MediaQuery.textScalerOf(context).scale(13) *
                            (MediaQuery.textScalerOf(context).scale(13) > 18.2
                                ? 4.6
                                : 2.6) -
                        18;
                return Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(painter: _OceanDepth(t)),
                    ),
                    if (widget.page == 0) ...[
                      Positioned(
                        top: 12,
                        left: 24,
                        right: 24,
                        height: h * .29,
                        child: Opacity(
                          opacity: _reduced ? 1 : .65 + .35 * t,
                          child: _image('brand.png'),
                        ),
                      ),
                      Positioned(
                        left: w * .12,
                        right: w * .12,
                        top: h * .30,
                        height: h * .58,
                        child: Transform.translate(
                          offset: Offset(
                            8 * math.sin(t * math.pi * 2),
                            -8 * math.sin(t * math.pi * 3),
                          ),
                          child: Transform.rotate(
                            angle: !_reduced
                                ? 0.025 * math.sin(t * math.pi * 4)
                                : 0,
                            child: _target('demo-ship', s.introTapShip, () {
                              setState(() {
                                _invalid = false;
                                _notice = s.introSail;
                              });
                              _play(720);
                            }, _image('gameplay_final/ship-v2.webp')),
                          ),
                        ),
                      ),
                    ],
                    if (widget.page == 1) ..._loadingScene(w, h, t),
                    if (widget.page == 2) ..._layersScene(w, h, t),
                    if (widget.page == 3) ..._portsScene(w, h, t),
                    if (widget.page == 4) ..._modesScene(w, h, t),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 8,
                      child: Semantics(
                        liveRegion: true,
                        child: _caption(
                          widget.page < 3
                              ? (_notice ??
                                    [
                                      s.introTapShip,
                                      s.introPickCargo,
                                      s.introTopFirst,
                                    ][widget.page])
                              : widget.page == 3
                              ? s.introSelectPort
                              : _mode == null
                              ? s.introSelectMode
                              : _mode == 0
                              ? s.introJourneyDemo
                              : s.introEndlessDemo,
                          key: ValueKey(
                            widget.page == 4
                                ? 'demo-mode-description'
                                : 'demo-notice',
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _loadingScene(double w, double h, double t) {
    final s = context.l10n;
    return [
      Positioned(top: 10, left: 10, right: 10, child: _caption(s.introDemo)),
      for (var i = 0; i < 2; i++) ...[
        Positioned(
          left: w * (i == 0 ? 0.07 : .55),
          top: h * .45,
          width: w * .38,
          height: h * .36,
          child: _target(
            'demo-dock-$i',
            s.introPickCargo,
            () {
              setState(() {
                _invalid = true;
                _notice = s.introWrongCargo;
              });
              _play(220);
            },
            Column(
              children: [
                Expanded(child: _image('gameplay_final/ship-v2.webp')),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: i == 0
                        ? const Color(0xFF287CC1)
                        : const Color(0xFF9C721F),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: _caption(
                    '${(_loaded & (1 << i)) != 0 ? 1 : 0}/1',
                    key: ValueKey('demo-counter-$i'),
                  ),
                ),
              ],
            ),
          ),
        ),
        if ((_loaded & (1 << i)) == 0 || _movingCargo == i)
          Positioned(
            left:
                w * (i == 0 ? 0.12 : .60) +
                (_movingCargo == i ? 5 * t : 0) +
                (_invalid ? 4 * math.sin(t * math.pi * 4) : 0),
            top: h * .20 + (_movingCargo == i ? h * .30 * t : 0),
            width: w * .27,
            height: math.max(44, h * .23),
            child: Opacity(
              opacity: _movingCargo == i ? 1 - t * .7 : 1,
              child: _target(
                'demo-cargo-$i',
                s.introPickCargo,
                () => _cargo(i),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: (_loaded == 0 ? i == 0 : i == 1)
                          ? const Color(0xFFFFD479)
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: _image(
                    i == 0
                        ? 'game_cargo_blue_long.webp'
                        : 'game_cargo_gold_small.webp',
                  ),
                ),
              ),
            ),
          ),
      ],
      if (_loaded > 0)
        Positioned(
          top: h * .34,
          left: w * .42,
          child: const Icon(
            Icons.check_circle_rounded,
            color: Color(0xFF85E1B5),
            size: 32,
          ),
        ),
    ];
  }

  List<Widget> _layersScene(double w, double h, double t) {
    final s = context.l10n;
    return [
      Positioned(top: 9, left: 12, right: 12, child: _caption(s.introDemo)),
      Positioned(
        left: w * .08,
        top: h * .35,
        width: w * .48,
        height: h * .34,
        child: _target('demo-lower', s.introTopFirst, () {
          setState(() {
            _invalid = !_upperMoved;
            _notice = _upperMoved ? s.introPathClear : s.introBlockedCargo;
          });
          _play(220);
        }, _image('game_cargo_teal_long.webp')),
      ),
      if (!_upperMoved)
        Positioned(
          left: w * .20 + (_movingCargo == 0 ? w * .42 * t : 0),
          top: h * .17 + (_movingCargo == 0 ? h * .26 * t : 0),
          width: w * .30,
          height: h * .27,
          child: _target('demo-upper', s.introTopFirst, () {
            if (_movingCargo >= 0) return;
            setState(() {
              _invalid = false;
              _movingCargo = 0;
              _notice = s.introTopFirst;
            });
            _play(560);
          }, _image('game_cargo_gold_small.webp')),
        ),
      Positioned(
        right: 14,
        top: h * .30,
        width: w * .25,
        height: h * .29,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE4BC6F)),
            borderRadius: BorderRadius.circular(12),
            color: const Color(0xFF12354D),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _upperMoved
                    ? Icons.check_circle_rounded
                    : Icons.inventory_2_rounded,
                color: const Color(0xFFFFD479),
                size: 28,
              ),
              Flexible(child: _caption(s.introDepot)),
            ],
          ),
        ),
      ),
      Positioned(
        left: 12,
        right: 12,
        top: h * .75,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _caption('A'),
                const Icon(
                  Icons.swap_horiz_rounded,
                  color: Color(0xFFFFD479),
                  size: 24,
                ),
                _caption('B'),
              ],
            ),
            const Icon(
              Icons.balance_rounded,
              color: Color(0xFFFFD479),
              size: 30,
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _portsScene(double w, double h, double t) {
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    final selected = introductionPorts[_port];
    return [
      Positioned(
        left: 10,
        right: 10,
        top: 8,
        child: _caption(
          selected.location.name.resolve(tr),
          key: const ValueKey('demo-port-name'),
        ),
      ),
      Positioned(
        left: 10,
        right: 10,
        top: 44,
        height: math.max(44, h - 114),
        child: FutureBuilder<JourneyMapGeometry>(
          future: _map,
          builder: (context, snapshot) => CustomPaint(
            painter: _DemoMap(
              snapshot.data,
              introductionPorts.map((p) {
                final xy = p.region.bounds.project(
                  p.location.latitude,
                  p.location.longitude,
                );
                return Offset(xy.$1, xy.$2);
              }).toList(),
              _previousPort,
              _port,
              t,
            ),
          ),
        ),
      ),
      if (selected.location.sceneAsset case final String asset)
        Positioned(
          right: 12,
          top: 50,
          width: w * .36,
          height: h * .29,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Opacity(opacity: .65 + .35 * t, child: _image(asset)),
          ),
        ),
      Positioned(
        left: 10,
        right: 10,
        top: h - 60,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            for (var i = 0; i < introductionPorts.length; i++)
              Tooltip(
                message: introductionPorts[i].location.name.resolve(tr),
                child: _target(
                  'demo-port-$i',
                  introductionPorts[i].location.name.resolve(tr),
                  () {
                    setState(() {
                      _previousPort = _port;
                      _port = i;
                    });
                    _play(400);
                  },
                  Container(
                    width: 64,
                    height: 48,
                    decoration: BoxDecoration(
                      color: i == _port
                          ? const Color(0xFFE8BB63)
                          : const Color(0xFF17445D),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.location_on_rounded,
                          size: 24,
                          color: i == _port
                              ? const Color(0xFF0B3046)
                              : Colors.white,
                        ),
                        Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontFamily: 'Roboto',
                            color: i == _port
                                ? const Color(0xFF0B3046)
                                : Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _modesScene(double w, double h, double t) {
    return [
      Positioned(
        left: 10,
        right: 10,
        top: 12,
        height: h - 20,
        child: Row(
          children: [
            for (var i = 0; i < 2; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Transform.scale(
                    scale: _mode == i ? 1 + .025 * math.sin(t * math.pi) : 1,
                    child: _target(
                      'demo-mode-$i',
                      i == 0 ? 'Journey' : 'Endless',
                      () {
                        setState(() {
                          _mode = i;
                        });
                        _play(220);
                      },
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF143C54),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: _mode == i
                                ? const Color(0xFFFFD479)
                                : const Color(0xFF4D8499),
                            width: _mode == i ? 2 : 1,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x44071B2B),
                              blurRadius: 8,
                              offset: Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(5),
                                child: _image(
                                  i == 0
                                      ? 'menu_journey_coast.webp'
                                      : 'endless_ship.webp',
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (_mode == i)
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      size: 18,
                                      color: Color(0xFF85E1B5),
                                    ),
                                  Flexible(
                                    child: _caption(
                                      i == 0 ? 'Journey' : 'Endless',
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
                ),
              ),
          ],
        ),
      ),
    ];
  }
}

class _OceanDepth extends CustomPainter {
  const _OceanDepth(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (var i = 0; i < 5; i++) {
      final y = size.height * (.35 + i * .13);
      canvas.drawPath(
        Path()
          ..moveTo(-10, y)
          ..cubicTo(
            size.width * .3,
            y - 18 + 8 * math.sin(t * math.pi * 2),
            size.width * .7,
            y + 18,
            size.width + 10,
            y,
          ),
        paint..color = Color.fromRGBO(76, 192, 199, .11 + i * .025),
      );
    }
    if (t > 0 && t < 1)
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.width * .5, size.height * .70),
          width: size.width * (.25 + t * .35),
          height: 8 + 10 * t,
        ),
        paint..color = Color.fromRGBO(217, 246, 240, .25 * (1 - t)),
      );
  }

  @override
  bool shouldRepaint(_OceanDepth old) => old.t != t;
}

class _DemoMap extends CustomPainter {
  const _DemoMap(this.geometry, this.ports, this.from, this.to, this.t);
  final JourneyMapGeometry? geometry;
  final List<Offset> ports;
  final int from, to;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final aspect = introductionPorts.first.region.mapAspectRatio;
    final height = math.min(size.height, size.width / aspect);
    final fitted = Size(height * aspect, height);
    final origin = Offset(
      (size.width - fitted.width) / 2,
      (size.height - fitted.height) / 2,
    );
    final path = geometry?.path;
    if (path != null) {
      canvas.save();
      canvas.translate(origin.dx, origin.dy);
      canvas.scale(fitted.width, fitted.height);
      canvas.drawPath(path, Paint()..color = const Color(0xFF4F9A8D));
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .002
          ..color = const Color(0xFF97CDAE),
      );
      canvas.restore();
    }
    Offset point(int i) =>
        origin +
        Offset(ports[i].dx * fitted.width, ports[i].dy * fitted.height);
    final route = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < ports.length; i++)
      route.lineTo(point(i).dx, point(i).dy);
    canvas.drawPath(
      route,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFFFFD479),
    );
    for (var i = 0; i < ports.length; i++)
      canvas.drawCircle(
        point(i),
        i == to ? 6 : 4,
        Paint()..color = i == to ? const Color(0xFFFFD479) : Colors.white,
      );
    final stops = [
      for (
        var i = from;
        from <= to ? i <= to : i >= to;
        i += from <= to ? 1 : -1
      )
        point(i),
    ];
    final lengths = [
      for (var i = 1; i < stops.length; i++) (stops[i] - stops[i - 1]).distance,
    ];
    var remaining = lengths.fold<double>(0, (a, b) => a + b) * t;
    var cursor = point(to);
    for (var i = 0; i < lengths.length; i++) {
      if (remaining <= lengths[i]) {
        cursor = Offset.lerp(
          stops[i],
          stops[i + 1],
          lengths[i] == 0 ? 1 : remaining / lengths[i],
        )!;
        break;
      }
      remaining -= lengths[i];
    }
    canvas.drawCircle(cursor, 4, Paint()..color = const Color(0xFF8EF4D4));
  }

  @override
  bool shouldRepaint(_DemoMap old) =>
      old.geometry != geometry || old.to != to || old.t != t;
}
