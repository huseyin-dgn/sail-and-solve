import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../localization.dart';
import '../widgets/introduction_demo.dart';

/// One route component for first launch and the read-only Help replay.
class IntroductionScreen extends StatefulWidget {
  const IntroductionScreen({this.replay = false, this.onFinished, super.key});
  final bool replay;
  final VoidCallback? onFinished;
  @override
  State<IntroductionScreen> createState() => _IntroductionScreenState();
}

class _IntroductionScreenState extends State<IntroductionScreen> {
  int _page = 0;
  bool _started = false, _busy = false, _moving = false, _error = false;
  Timer? _guard;
  final _scroll = ScrollController();
  double _swipe = 0;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && !widget.replay) {
      _started = true;
      final session = AppScope.of(context);
      unawaited(
        session.beginIntroduction().catchError((Object _) {
          if (mounted) setState(() => _error = true);
        }),
      );
    }
  }

  @override
  void dispose() {
    _guard?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _go(int delta) {
    if (_busy || _moving) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _page = (_page + delta).clamp(0, 4);
      _moving = true;
    });
    _guard = Timer(const Duration(milliseconds: 220), () {
      if (mounted) setState(() => _moving = false);
    });
  }

  Future<void> _finish() async {
    if (_busy || _moving) return;
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      if (!widget.replay) await AppScope.of(context).completeOnboarding();
      if (!mounted) return;
      if (widget.onFinished != null) {
        widget.onFinished!();
      } else {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted)
        setState(() {
          _busy = false;
          _error = true;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final titles = [
      s.introWelcomeTitle,
      s.introLoadTitle,
      s.introPlanTitle,
      s.introWorldTitle,
      s.introModesTitle,
    ];
    final descriptions = [
      s.introWelcomeBody,
      s.introLoadBody,
      s.introPlanBody,
      s.introWorldBody,
      s.introModesBody,
    ];
    return PopScope(
      canPop: _page == 0 && !_busy,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_busy && _page > 0) _go(-1);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF082B45),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/art/pro04d_sea.webp'),
              fit: BoxFit.cover,
              opacity: .20,
            ),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF123D60), Color(0xFF075766), Color(0xFF07233D)],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: LayoutBuilder(
                  builder: (context, bounds) {
                    final scale =
                        MediaQuery.textScalerOf(context).scale(16) / 16;
                    final compact = bounds.maxHeight < 700 || scale > 1.4;
                    final artHeight = math.max(
                      scale > 1.4
                          ? 380.0
                          : compact
                          ? 264.0
                          : 292.0,
                      math.min(
                        compact ? (scale > 1.4 ? 380.0 : 264.0) : 400.0,
                        bounds.maxHeight * 0.52,
                      ),
                    );
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.anchor_rounded,
                                color: Color(0xFFFFD479),
                                size: 24,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '${s.gameIntroduction}  ·  ${_page + 1}/5',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontFamily: 'Roboto',
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              TextButton(
                                key: const ValueKey('intro-skip'),
                                onPressed: _busy || _moving ? null : _finish,
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(44, 44),
                                ),
                                child: Text(
                                  s.skip,
                                  style: const TextStyle(
                                    inherit: false,
                                    fontFamily: 'Roboto',
                                    fontSize: 14,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, contentBounds) =>
                                SingleChildScrollView(
                                  key: const ValueKey('intro-scroll'),
                                  controller: _scroll,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: compact ? 14 : 20,
                                  ),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: contentBounds.maxHeight,
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        SizedBox(
                                          height: artHeight,
                                          child: GestureDetector(
                                            key: const ValueKey('intro-swipe'),
                                            behavior:
                                                HitTestBehavior.translucent,
                                            onHorizontalDragStart: (_) =>
                                                _swipe = 0,
                                            onHorizontalDragUpdate: (event) =>
                                                _swipe += event.delta.dx,
                                            onHorizontalDragEnd: (event) {
                                              if (_swipe.abs() >= 48)
                                                _go(_swipe < 0 ? 1 : -1);
                                            },
                                            child: AnimatedSwitcher(
                                              duration:
                                                  MediaQuery.disableAnimationsOf(
                                                    context,
                                                  )
                                                  ? Duration.zero
                                                  : const Duration(
                                                      milliseconds: 240,
                                                    ),
                                              layoutBuilder:
                                                  (current, previous) =>
                                                      current ??
                                                      const SizedBox.shrink(),
                                              child: IntroductionDemo(
                                                key: ValueKey(_page),
                                                page: _page,
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(height: compact ? 8 : 24),
                                        Semantics(
                                          header: true,
                                          liveRegion: true,
                                          child: Text(
                                            titles[_page],
                                            key: ValueKey('ONB0${_page + 1}'),
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: compact ? 25 : 32,
                                              fontWeight: FontWeight.w800,
                                              height: 1.12,
                                              color: const Color(0xFFFFD479),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          descriptions[_page],
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            height: 1.4,
                                            color: Color(0xFFE2F5F4),
                                          ),
                                        ),
                                        if (_error)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 12,
                                            ),
                                            child: Text(
                                              s.saveFailedMessage,
                                              key: const ValueKey(
                                                'intro-save-error',
                                              ),
                                              style: const TextStyle(
                                                color: Color(0xFFFFD479),
                                              ),
                                              textAlign: TextAlign.center,
                                            ),
                                          ),
                                        const SizedBox(height: 16),
                                      ],
                                    ),
                                  ),
                                ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Semantics(
                                label: s.onboardingStep(_page + 1, 5),
                                child: Row(
                                  key: const ValueKey('intro-progress'),
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    for (var i = 0; i < 5; i++)
                                      Container(
                                        width: i == _page ? 28 : 8,
                                        height: 8,
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: i <= _page
                                              ? const Color(0xFFFFD479)
                                              : const Color(0xFF44768B),
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  if (_page > 0)
                                    TextButton(
                                      key: const ValueKey('intro-back'),
                                      onPressed: _busy || _moving
                                          ? null
                                          : () => _go(-1),
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        minimumSize: const Size(44, 48),
                                      ),
                                      child: Text(
                                        s.back,
                                        style: const TextStyle(
                                          inherit: false,
                                          fontFamily: 'Roboto',
                                          fontSize: 14,
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  if (_page > 0) const SizedBox(width: 8),
                                  Expanded(
                                    child: FilledButton(
                                      key: const ValueKey('intro-next'),
                                      onPressed: _busy || _moving
                                          ? null
                                          : () =>
                                                _page == 4 ? _finish() : _go(1),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: const Color(
                                          0xFFFFD479,
                                        ),
                                        foregroundColor: const Color(
                                          0xFF082B45,
                                        ),
                                        minimumSize: const Size(44, 48),
                                        textStyle: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      child: Text(
                                        _page == 4
                                            ? s.introAdventure
                                            : _page == 0
                                            ? s.introSail
                                            : s.introNext,
                                        style: const TextStyle(
                                          inherit: false,
                                          fontFamily: 'Roboto',
                                          fontSize: 16,
                                          color: Color(0xFF082B45),
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
