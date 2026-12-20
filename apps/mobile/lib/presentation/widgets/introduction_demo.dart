import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/quay_practice_game.dart';
import '../../development/physical_content_routing.dart';
import '../journey/journey_geography.dart';
import '../journey/journey_map.dart' show JourneyMapGeometry;
import '../localization.dart';
import '../prototype/gameplay_final_art.dart' show GameplayStoneGrid;
import '../prototype/quayside_cargo_art.dart';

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
  QuayPracticeGame? _practice;
  QuayPracticeGame? _loading;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.page == 1) _loading = QuayPracticeGame(QuayLesson.loading);
    if (widget.page == 2) _practice = QuayPracticeGame(QuayLesson.layers);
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
      if (widget.page == 1 && _movingCargo >= 0) {
        _loaded = _loading!.state.transfer.fleet.departedShips.length;
      }
      if (widget.page == 2 && _lesson == 0) {
        _upperMoved =
            _practice!.state.transfer
                .locate(QuayPracticeGame.id('upper'))!
                .kind !=
            CargoLocationKind.activeWagon;
        _lowerSent = _practice!.state.transfer
            .locate(QuayPracticeGame.id('lower'))!
            .isShipped;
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
    if (index < _loaded) return;
    setState(() {
      _invalid = !_loading!.load('load-$index');
      _notice = _invalid ? context.l10n.introWrongCargo : null;
      if (!_invalid) _movingCargo = index;
    });
    _play(_invalid ? 220 : 560);
  }

  Widget _image(String asset) => Image.asset(
    asset.startsWith('assets/') ? asset : 'assets/art/$asset',
    fit: BoxFit.contain,
    cacheWidth: 640,
    excludeFromSemantics: true,
  );
  Widget _target(String key, String label, VoidCallback? onTap, Widget child) =>
      Semantics(
        button: true,
        enabled: onTap != null,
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
          border: Border.all(color: const Color(0xFFFFD479), width: 2),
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
                      child: Image.asset(
                        widget.page == 0
                            ? 'assets/art/gameplay_final/harbor.webp'
                            : 'assets/art/pro04d_sea.webp',
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        cacheWidth: 640,
                        excludeFromSemantics: true,
                      ),
                    ),
                    Positioned.fill(
                      child: ColoredBox(
                        color: Color(
                          widget.page == 0 ? 0x16163353 : 0x45032b47,
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: CustomPaint(painter: _OceanDepth(t)),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: h,
                      bottom: 0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: const Border(
                            top: BorderSide(
                              color: Color(0xffedcf85),
                              width: 1.4,
                            ),
                          ),
                          color: _invalid
                              ? const Color(0xff843c34)
                              : const Color(0xff082f50),
                        ),
                      ),
                    ),

                    if (widget.page == 0) ...[
                      Positioned(
                        top: 12,
                        left: 24,
                        right: 24,
                        height: h * .32,
                        child: Opacity(
                          opacity: _reduced ? 1 : .65 + .35 * t,
                          child: _image('brand.png'),
                        ),
                      ),
                      Positioned(
                        left: w * .12,
                        right: w * .12,
                        top: h * .37,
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
                      top: h + 3,
                      bottom: 3,
                      child: Center(
                        child: Semantics(
                          liveRegion: true,
                          child: _caption(
                            widget.page < 3
                                ? _instruction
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

  static const _blue = Color(0xff118bee), _gold = Color(0xffffd51e);
  static const _ink = Color(0xff093251);
  int _lesson = 0, _step = 0;
  bool _lowerSent = false;

  void _reset(int lesson) {
    _motion.stop();
    _resume = false;
    setState(() {
      _lesson = lesson;
      _practice = QuayPracticeGame(
        const [
          QuayLesson.layers,
          QuayLesson.transfer,
          QuayLesson.balance,
          QuayLesson.transformation,
          QuayLesson.future,
          QuayLesson.linked,
        ][lesson],
      );
      if (widget.page == 1) _loading = QuayPracticeGame(QuayLesson.loading);
      _step = 0;
      _loaded = 0;
      _upperMoved = _lowerSent = _invalid = false;
      _movingCargo = -1;
      _notice = null;
    });
  }

  String get _instruction {
    final s = context.l10n;
    if (_notice != null) return _notice!;
    if (widget.page == 0) return s.introTapShip;
    if (widget.page == 1) {
      if (_movingCargo >= 0) return s.introLift;
      return [s.introPickCargo, s.introGold, s.introCargoLoaded][_loaded];
    }
    return switch (_lesson) {
      1 => [
        s.introPracticeA,
        s.introPracticeB,
        s.introPracticeC,
        s.introPracticeD,
      ][_step.clamp(0, 3)],
      2 => [
        s.introEven,
        s.introLeftHeavy,
        s.introBowHeavy,
        s.introBalanced,
      ][_step],
      3 =>
        _step == 4
            ? s.introConverted
            : _step == 3
            ? s.introPairReady
            : s.introPair,
      4 => [s.introReserve, s.introWaitOne, s.introDelivered][_step],
      5 => [s.introLinkedPick, s.introLinkedShip, s.introLinkedDone][_step],
      _ =>
        _lowerSent
            ? s.introStored
            : _upperMoved
            ? s.introPathClear
            : s.introTopFirst,
    };
  }

  Widget _panel(Widget child, {bool active = false, Color? color}) =>
      DecoratedBox(
        decoration: BoxDecoration(
          color: color ?? (active ? const Color(0xff087669) : _ink),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            width: active ? 2 : 1,
            color: active ? const Color(0xffffdc79) : const Color(0xff509cb9),
          ),
          boxShadow: const [
            BoxShadow(color: Color(0x59021c33), offset: Offset(0, 3)),
          ],
        ),
        child: child,
      );

  Widget _ship(Color color, {bool loaded = false}) => Stack(
    fit: StackFit.expand,
    children: [
      _image('gameplay_final/ship-v2.webp'),
      Align(
        alignment: const Alignment(.8, -.9),
        child: FractionallySizedBox(
          widthFactor: .25,
          heightFactor: .34,
          child: FittedBox(
            child: SizedBox(
              width: 48,
              height: 44,
              child: FreightPennant(color),
            ),
          ),
        ),
      ),
      if (loaded)
        Align(
          alignment: const Alignment(.14, -.36),
          child: FractionallySizedBox(
            widthFactor: .21,
            heightFactor: .2,
            child: ToyCargoSprite(color: color),
          ),
        ),
    ],
  );

  Widget _load(Color color, {bool focus = false, bool long = false}) =>
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          color: focus ? const Color(0xffffec96) : Colors.transparent,
          boxShadow: [
            BoxShadow(
              color: focus ? const Color(0xffffbc39) : const Color(0x6621170c),
              offset: const Offset(0, 3),
              blurRadius: focus ? 8 : 2,
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(focus ? 3 : 0),
          child: ToyCargoSprite(color: color, elongated: long),
        ),
      );

  Widget _header(String title) => Positioned(
    top: 2,
    left: 12,
    right: 4,
    height: 44,
    child: Row(
      children: [
        const Icon(Icons.anchor_rounded, color: Color(0xffffdc78), size: 19),
        const SizedBox(width: 6),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(fit: BoxFit.scaleDown, child: _caption(title)),
          ),
        ),
        _target(
          'demo-retry',
          context.l10n.introAgain,
          () => _reset(_lesson),
          const Icon(Icons.replay_rounded, color: Colors.white, size: 25),
        ),
      ],
    ),
  );

  Widget _quay(double top, double height) => Positioned(
    left: 0,
    right: 0,
    top: top,
    height: height,
    child: const DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xffffd073), width: 4)),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: 4),
        child: CustomPaint(painter: GameplayStoneGrid(cellSize: 46)),
      ),
    ),
  );

  List<Widget> _loadingScene(double w, double h, double t) {
    final s = context.l10n;
    final dock = h * .62;
    final side = math.min(84.0, math.min(w * .24, h * .30));
    final flight = const Interval(0, .64).transform(t);
    final away = const Interval(.66, 1, curve: Curves.easeIn).transform(t);
    return [
      _quay(dock, h - dock),
      _header(s.introLab),
      for (var i = 0; i < 2; i++) ...[
        if (i == _loaded || _movingCargo == i)
          Positioned(
            left: w * .18,
            width: w * .64,
            top: 40,
            height: dock - 43,
            child: i < _loaded
                ? const Center(
                    child: Icon(
                      Icons.check_circle_rounded,
                      size: 40,
                      color: Color(0xff84f5cf),
                    ),
                  )
                : Transform.translate(
                    offset: Offset(
                      _movingCargo == i
                          ? (i == 0 ? -1 : 1) * away * w * .50
                          : 0,
                      0,
                    ),
                    child: _ship(
                      i == 0 ? _blue : _gold,
                      loaded: _movingCargo == i && flight == 1,
                    ),
                  ),
          ),
        Positioned(
          top: dock - 18,
          left: w * (.25 + .50 * i) - 28,
          width: 56,
          height: 26,
          child: _panel(
            Center(
              child: FittedBox(
                child: _caption(
                  i < _loaded || (_movingCargo == i && flight == 1)
                      ? '1/1'
                      : '0/1',
                  key: ValueKey('demo-counter-$i'),
                ),
              ),
            ),
            active: i < _loaded,
          ),
        ),
      ],
      for (var i = 0; i < 2; i++)
        if (i >= _loaded)
          Positioned(
            left:
                w * (.25 + .50 * i) -
                side / 2 +
                (_invalid && i == 1 ? 6 * math.sin(t * math.pi * 4) : 0),
            top: dock + (h - dock - side) / 2 + 3,
            width: side,
            height: side,
            child: Transform.translate(
              offset: Offset(
                _movingCargo == i ? (.5 - (.25 + .50 * i)) * w * flight : 0,
                _movingCargo == i ? -flight * (h * .46 - 14) : 0,
              ),
              child: Transform.scale(
                scale: _movingCargo == i ? 1 - .78 * flight : 1,
                child: Opacity(
                  opacity: _movingCargo == i && flight == 1 ? 0 : 1,
                  child: _target(
                    'demo-cargo-$i',
                    i == 0 ? s.introPickCargo : s.introGold,
                    () => _cargo(i),
                    _load(
                      i == 0 ? _blue : _gold,
                      focus: i == _loaded && _movingCargo < 0,
                    ),
                  ),
                ),
              ),
            ),
          ),
      if (_loaded == 2)
        Positioned(
          left: w * .27,
          right: w * .27,
          top: dock + 11,
          height: math.max(44, h - dock - 19),
          child: _target(
            'demo-again',
            s.introAgain,
            () => _reset(0),
            _panel(
              Center(child: FittedBox(child: _caption(s.introAgain))),
              active: true,
            ),
          ),
        ),
    ];
  }

  List<Widget> _layersScene(double w, double h, double t) {
    final s = context.l10n;
    final names = [
      s.introStack,
      s.introTransfer,
      s.introBalance,
      s.introConvert,
      s.introDelay,
      s.introLinked,
    ];
    final deck = h - 51;
    final side = math.min(w * .205, math.min(78.0, deck * .32));
    final travel = _movingCargo == 0 ? t : 0.0,
        send = _movingCargo == 1 ? t : 0.0;
    return [
      _header(names[_lesson]),
      if (_lesson == 0) ...[
        _quay(deck * .51, deck * .49),
        Positioned(
          top: 39,
          left: w * .08,
          height: deck * .40,
          width: w * .36,
          child: _ship(
            _lowerSent ? _gold : _blue,
            loaded: _practice!.state.isTerminal,
          ),
        ),
        Positioned(
          left: w * .66,
          top: deck * .46,
          width: w * .26,
          height: deck * .34,
          child: _target(
            'demo-stored',
            s.introDepot,
            _upperMoved &&
                    _lowerSent &&
                    _movingCargo < 0 &&
                    !_practice!.state.isTerminal
                ? () {
                    if (_practice!.load('upper')) {
                      setState(() {
                        _notice = s.introCargoLoaded;
                        _movingCargo = 2;
                      });
                      _play(560);
                    }
                  }
                : null,
            _image('gameplay_final/depot-v2.webp'),
          ),
        ),
        Positioned(
          left: w * .59,
          top: deck * .81,
          width: w * .4,
          height: deck * .17,
          child: _panel(
            Center(child: FittedBox(child: _caption(s.introDepot))),
          ),
        ),
        if (!_lowerSent)
          Positioned(
            left: w * .07,
            top: deck * .94 - side,
            width: side * 1.76,
            height: side,
            child: Transform.translate(
              offset: Offset(0, -send * deck * .34),
              child: Transform.scale(
                scale: 1 - send * .72,
                child: _target(
                  'demo-lower',
                  s.introPathClear,
                  () {
                    if (_movingCargo >= 0) return;
                    setState(() {
                      _invalid = !_practice!.load('lower');
                      _notice = _invalid ? s.introBlockedCargo : null;
                      if (!_invalid) _movingCargo = 1;
                    });
                    _play(_invalid ? 220 : 560);
                  },
                  _load(
                    _blue,
                    long: true,
                    focus: _upperMoved && _movingCargo < 0,
                  ),
                ),
              ),
            ),
          ),
        if (!_upperMoved)
          Positioned(
            left: w * .07 + side * 1.02,
            top: deck * .94 - side * 1.45,
            width: side,
            height: side,
            child: Transform.translate(
              offset: Offset(
                travel * (w * .72 - side * 1.52),
                -math.sin(math.pi * travel) * deck * .21 +
                    travel * (side * .95 - deck * .29),
              ),
              child: Transform.scale(
                scale: 1 - .55 * travel,
                child: _target('demo-upper', s.introTopFirst, () {
                  if (_movingCargo >= 0) return;
                  setState(() {
                    _invalid = !_practice!.move(
                      'upper',
                      CargoDestination.storage(QuayPracticeGame.id('storage')),
                    );
                    _notice = _invalid ? s.introBlockedCargo : null;
                    if (!_invalid) _movingCargo = 0;
                  });
                  _play(560);
                }, _load(_gold, focus: _movingCargo < 0)),
              ),
            ),
          ),
        if (_practice!.state.transfer
                .locate(QuayPracticeGame.id('upper'))!
                .kind ==
            CargoLocationKind.storage)
          Positioned(
            left: w * .79 - side * .23,
            top: deck * .65 - side * .23,
            width: side * .46,
            height: side * .46,
            child: IgnorePointer(child: _load(_gold)),
          ),
      ] else
        Positioned(
          left: 10,
          right: 10,
          top: 47,
          height: deck - 52,
          child: Transform.scale(
            scale: _step == 0 ? 1 : 1 - .04 * math.sin(t * math.pi),
            child: _workshop(),
          ),
        ),
      Positioned(
        left: 6,
        right: 6,
        top: h - 47,
        height: 44,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < names.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Semantics(
                    selected: _lesson == i,
                    child: _target(
                      'demo-lesson-$i',
                      names[i],
                      () => _reset(i),
                      _panel(
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                const [
                                  Icons.layers_rounded,
                                  Icons.swap_horiz_rounded,
                                  Icons.balance_rounded,
                                  Icons.auto_fix_high_rounded,
                                  Icons.hourglass_top_rounded,
                                  Icons.link_rounded,
                                ][i],
                                size: 18,
                                color: _lesson == i
                                    ? const Color(0xffffda73)
                                    : Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                names[i],
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        active: _lesson == i,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ];
  }

  Widget _workshop() {
    final s = context.l10n;
    void choose(int step) {
      if (_motion.isAnimating || _resume || !_foreground) return;
      final game = _practice!;
      bool applied = true;
      String? notice;
      if (_lesson == 1 && step == 2) {
        applied = game.move(
          'transfer',
          CargoDestination.areaTransfer(
            pointId: QuayPracticeGame.id('bridge'),
            targetAreaId: QuayPracticeGame.id('B'),
          ),
          area: QuayPracticeGame.id('A'),
        );
      } else if (_lesson == 2) {
        final region = CargoRegion.values[[0, 2, 1, 3].indexOf(step)];
        applied = game.load('balance-${game.state.movesUsed}', region: region);
        if (applied) {
          final b = game.balance!;
          notice = b.isBalanced
              ? s.introBalanced
              : b.left > b.right
              ? s.introLeftHeavy
              : s.introBowHeavy;
        }
      } else if (_lesson == 3 && step == 4) {
        applied = game.merge();
      } else if (_lesson == 3) {
        game.selected
          ..clear()
          ..addAll([
            for (var i = 0; i < 2; i++)
              if ((step & (1 << i)) != 0) QuayPracticeGame.id('raw-$i'),
          ]);
      } else if (_lesson == 4) {
        applied = step == 1 ? game.load('delayed') : game.wait();
      } else if (_lesson == 5 && step == 2) {
        applied = game.loadLinked();
      }
      setState(() {
        _invalid = !applied;
        if (applied) _step = _lesson == 2 ? game.state.movesUsed - 1 : step;
        _notice = applied ? notice : s.introWrongCargo;
      });
      _play(230);
    }

    Widget action(
      String id,
      String label,
      bool enabled,
      VoidCallback onTap,
      Widget child,
    ) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: _target(
          'demo-$id',
          label,
          enabled ? onTap : null,
          _panel(
            Center(child: child),
            active: enabled,
            color: _lesson == 2
                ? (_practice!.balance!.regionWeights[CargoRegion
                              .values[int.parse(id.substring(5))]]! >
                          0
                      ? const Color(0xff087669)
                      : const Color(0xb8134465))
                : null,
          ),
        ),
      ),
    );
    Widget piece(Color color, {bool focus = false}) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 72, maxHeight: 72),
      child: AspectRatio(aspectRatio: 1, child: _load(color, focus: focus)),
    );
    if (_lesson == 5) {
      final selected = _step == 1;
      final done = _step == 2;
      return Row(
        children: [
          if (!done)
            Expanded(
              flex: 3,
              child: Row(
                children: [
                  for (int i = 0; i < 2; i++) ...[
                    if (i == 1)
                      const Icon(
                        Icons.link_rounded,
                        color: Color(0xffffd475),
                        size: 19,
                      ),
                    Expanded(
                      child: _target(
                        'demo-linked-$i',
                        '${s.introLinked} ${i + 1}',
                        () => choose(1),
                        Center(child: piece(_blue, focus: selected)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          if (done)
            const Expanded(
              child: Icon(
                Icons.check_circle_rounded,
                color: Color(0xff78ffbc),
                size: 42,
              ),
            ),
          Expanded(
            flex: 2,
            child: _target(
              'demo-linked-ship',
              s.introLinkedShip,
              selected ? () => choose(2) : null,
              _panel(
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: AspectRatio(
                        aspectRatio: 1.35,
                        child: _ship(_blue, loaded: done),
                      ),
                    ),
                    FittedBox(child: _caption(done ? '2/2' : '0/2')),
                  ],
                ),
                active: selected,
              ),
            ),
          ),
        ],
      );
    }
    if (_lesson == 2) {
      final labels = [
        s.introSlotFL,
        s.introSlotFR,
        s.introSlotRL,
        s.introSlotRR,
      ];
      return ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/art/premium_results/ship_deck.webp',
              fit: BoxFit.cover,
              cacheWidth: 640,
              excludeFromSemantics: true,
            ),
            Column(
              children: [
                for (var row = 0; row < 2; row++)
                  Expanded(
                    child: Row(
                      children: [
                        for (int i = row * 2; i < row * 2 + 2; i++)
                          action(
                            'zone-$i',
                            labels[i],
                            i > 0 &&
                                !_practice!.state.isTerminal &&
                                _practice!.balance!.regionWeights[CargoRegion
                                        .values[i]] ==
                                    0,
                            () => choose([0, 2, 1, 3][i]),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (_practice!
                                        .balance!
                                        .regionWeights[CargoRegion.values[i]]! >
                                    0) ...[
                                  SizedBox.square(
                                    dimension: 28,
                                    child: piece(_blue),
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Flexible(
                                  child: FittedBox(child: _caption(labels[i])),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    }
    if (_lesson == 1) {
      if (_step == 4) {
        return Row(
          children: [
            const Expanded(
              child: Icon(
                Icons.check_circle_rounded,
                color: Color(0xff78ffbc),
                size: 44,
              ),
            ),
            Expanded(child: _ship(_blue, loaded: true)),
          ],
        );
      }
      Widget area(String label, bool contains, bool active, int next) => action(
        'area-$label',
        label,
        active,
        () => choose(next),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _caption(label),
            if (contains)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: piece(_blue),
                ),
              ),
          ],
        ),
      );
      return Row(
        children: [
          area('A', _step < 2, _step == 0, 1),
          action(
            'send',
            s.introTransfer,
            _step == 1,
            () => choose(2),
            _step == 2
                ? piece(_blue)
                : const Icon(
                    Icons.arrow_forward_rounded,
                    size: 34,
                    color: Colors.white,
                  ),
          ),
          area('B', _step >= 3, _step == 2, 3),
          if (_step == 3)
            action('transfer-ship', s.introLift, true, () {
              if (_practice!.load('transfer', area: QuayPracticeGame.id('B'))) {
                setState(() {
                  _step = 4;
                  _notice = s.introPracticeDelivered;
                });
                _play(560);
              }
            }, _ship(_blue)),
        ],
      );
    }
    if (_lesson == 3) {
      if (_step == 4) {
        final done = _practice!.state.status == GameSessionStatus.won;
        return _target(
          'demo-output',
          s.introLift,
          done
              ? null
              : () {
                  if (_practice!.loadOutput()) {
                    setState(() => _notice = s.introPracticeDelivered);
                    _play(560);
                  }
                },
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: done
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: Color(0xff78ffbc),
                          size: 44,
                        )
                      : AspectRatio(
                          aspectRatio: 2,
                          child: _load(const Color(0xfff04440), long: true),
                        ),
                ),
              ),
              Expanded(child: _ship(const Color(0xfff04440), loaded: done)),
            ],
          ),
        );
      }
      return Row(
        children: [
          for (int i = 0; i < 2; i++)
            action(
              'raw-$i',
              '${s.introPair} ${i + 1}',
              true,
              () => choose(_step ^ (1 << i)),
              Padding(
                padding: const EdgeInsets.all(6),
                child: piece(
                  const Color(0xffba62ce),
                  focus: (_step & (1 << i)) != 0,
                ),
              ),
            ),
          action(
            'merge',
            s.introConvert,
            _step == 3,
            () => choose(4),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.auto_fix_high_rounded, color: Colors.white),
                FittedBox(child: _caption(s.introConvert)),
              ],
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        action(
          'reserve',
          s.introReserve,
          _step == 0,
          () => choose(1),
          _step == 2
              ? const Icon(Icons.done_rounded, color: Colors.white)
              : Stack(
                  alignment: Alignment.center,
                  children: [
                    piece(_blue),
                    const Icon(
                      Icons.hourglass_top_rounded,
                      color: Colors.white,
                      size: 25,
                    ),
                  ],
                ),
        ),
        action(
          'wait',
          s.introDelay,
          _step == 1,
          () => choose(2),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.hourglass_top_rounded, color: Color(0xffffdc70)),
              FittedBox(
                child: _caption(_step == 2 ? '0' : '${s.introDelay} · 1'),
              ),
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1.35,
              child: _ship(_blue, loaded: _step == 2),
            ),
          ),
        ),
      ],
    );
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
        width: w * .45,
        top: 42,
        height: math.max(44, h - 112),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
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
      ),
      if (selected.location.sceneAsset case final String asset)
        Positioned(
          right: 10,
          top: 42,
          width: w * .45,
          height: math.max(44, h - 112),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Opacity(
              opacity: .65 + .35 * t,
              child: Image.asset(
                asset.startsWith('assets/') ? asset : 'assets/art/$asset',
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                cacheWidth: 640,
              ),
            ),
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
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: SizedBox.expand(
                                    child: Image.asset(
                                      i == 0
                                          ? 'assets/art/menu_journey_coast.webp'
                                          : 'assets/art/menu_endless_cargo.webp',
                                      fit: BoxFit.cover,
                                      cacheWidth: 480,
                                      excludeFromSemantics: true,
                                    ),
                                  ),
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
      for (final wave in [0.0, .12, .24])
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(size.width * .5, size.height * (.70 + wave * .28)),
            width: size.width * (.45 + t * .36 + wave),
            height: 11 + 14 * t + wave * 36,
          ),
          paint..color = Color.fromRGBO(217, 246, 240, .68 * (1 - t)),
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
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xff0b628b),
    );
    // Frame the Aegean and Marmara stops, preserving the map's aspect ratio.
    final routeBounds = Rect.fromLTRB(
      ports.map((p) => p.dx).reduce(math.min),
      ports.map((p) => p.dy).reduce(math.min),
      ports.map((p) => p.dx).reduce(math.max),
      ports.map((p) => p.dy).reduce(math.max),
    );
    final height =
        math.min(
          size.height / math.max(.1, routeBounds.height),
          size.width / (math.max(.1, routeBounds.width) * aspect),
        ) *
        .68;
    final fitted = Size(height * aspect, height);
    final origin =
        size.center(Offset.zero) -
        Offset(
          routeBounds.center.dx * fitted.width,
          routeBounds.center.dy * fitted.height,
        );
    final path = geometry?.path;
    if (path != null) {
      canvas.save();
      canvas.translate(origin.dx, origin.dy);
      canvas.scale(fitted.width, fitted.height);
      canvas.drawPath(
        path,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xff8bbe6d), Color(0xff308868)],
          ).createShader(routeBounds),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .002
          ..color = const Color(0xFFFFE9AC),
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
    for (var i = 0; i < ports.length; i++) {
      final pos = point(i);
      canvas.drawCircle(
        pos,
        i == to ? 10 : 8,
        Paint()..color = const Color(0xff093254),
      );
      canvas.drawCircle(
        pos,
        i == to ? 7 : 5,
        Paint()..color = i == to ? const Color(0xffffce61) : Colors.white,
      );
    }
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
    canvas.drawCircle(cursor, 4, Paint()..color = const Color(0xFF125575));
  }

  @override
  bool shouldRepaint(_DemoMap old) =>
      old.geometry != geometry || old.to != to || old.t != t;
}
