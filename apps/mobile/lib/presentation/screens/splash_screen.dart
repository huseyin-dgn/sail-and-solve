import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

// Keep the existing Material SDK compatibility until the app-wide migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../localization.dart';
import '../widgets/premium_ui.dart';

/// Artwork contains the approved harbor and crest, not a baked loading UI.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    required this.localReady,
    required this.failed,
    required this.reduceAnimations,
    required this.onRetry,
    required this.onArtworkPresented,
    this.introProgress,
    super.key,
  });

  static const artwork = 'assets/art/sail_solve_splash.webp';
  final bool localReady, failed, reduceAnimations;
  final Animation<double>? introProgress;
  final VoidCallback onRetry;
  final ValueChanged<bool> onArtworkPresented;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const _gold = Color(0xFFF8C76B);
  static const _goldLight = Color(0xFFFFE2A0);
  static const _navy = Color(0xFF0B1C2B);
  bool _reported = false;

  void _reportArtwork(bool success) {
    if (_reported) return;
    _reported = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onArtworkPresented(success);
    });
  }

  // Bucket decode sizes to avoid repeated allocations on small window changes.
  // A native high-DPI screen never decodes more than the source resolution.
  int _decodeWidth(double width, double height, double dpr) {
    final pixels = math.max(width, height * 941 / 1671) * dpr;
    if (pixels <= 512) return 512;
    if (pixels <= 768) return 768;
    return 941;
  }

  Widget _fallback() => const ColoredBox(
    color: _navy,
    child: Align(alignment: Alignment(0, -.45), child: PremiumBrand()),
  );

  Widget _loading(BuildContext context, bool reduce) {
    final animation = widget.introProgress;
    if (animation == null) {
      return _loadingBody(
        context,
        widget.localReady ? 1.0 : (reduce ? 0.0 : null),
      );
    }
    // The bar represents elapsed intro time, not estimated bytes or data.
    // Mask the inner legacy readiness announcement until presentation ends.
    return Semantics(
      container: true,
      liveRegion: true,
      label: context.l10n.loading,
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final elapsed = reduce
                ? (animation.value * 5).floor() / 5
                : animation.value;
            final progress = widget.localReady
                ? elapsed
                : math.min(elapsed, .95);
            return _loadingBody(context, progress);
          },
        ),
      ),
    );
  }

  Widget _loadingBody(BuildContext context, double? progress) {
    return Semantics(
      container: true,
      liveRegion: true,
      label: widget.localReady
          ? '${context.l10n.loading} 100%'
          : context.l10n.loading,
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 62,
              height: 62,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CircularProgressIndicator(
                      key: const ValueKey('splash-anchor-progress'),
                      value: progress,
                      strokeWidth: 3,
                      color: _gold,
                      backgroundColor: const Color(0x556F5837),
                    ),
                  ),
                  const Icon(Icons.anchor_rounded, size: 36, color: _goldLight),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '${context.l10n.loading}...',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _goldLight,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                shadows: [Shadow(color: Colors.black, blurRadius: 8)],
              ),
            ),
            const SizedBox(height: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _gold, width: 1.5),
                color: const Color(0xBB0B1C2B),
              ),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: LinearProgressIndicator(
                    key: const ValueKey('splash-loading-progress'),
                    value: progress,
                    minHeight: 9,
                    color: _goldLight,
                    backgroundColor: const Color(0x66263D4B),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _failure(BuildContext context) => PremiumPanel(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.l10n.loadFailure,
          textAlign: TextAlign.center,
          style: const TextStyle(color: PremiumPalette.text),
        ),
        const SizedBox(height: 12),
        FilledButton(
          key: const ValueKey('splash-retry'),
          onPressed: widget.onRetry,
          child: Text(context.l10n.retry),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _navy,
    body: LayoutBuilder(
      builder: (context, bounds) {
        final height = bounds.maxHeight;
        // Fill portrait phones; preserve the vertical composition on tablets
        // and landscape rather than stretching or cropping out the logo.
        final width = math.min(bounds.maxWidth, height * .66);
        final reduce =
            widget.reduceAnimations || MediaQuery.disableAnimationsOf(context);
        return Center(
          child: SizedBox(
            key: const ValueKey('splash-stage'),
            width: width,
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: Semantics(
                    label: 'Sail & Solve',
                    image: true,
                    child: Image.asset(
                      SplashScreen.artwork,
                      key: const ValueKey('splash-artwork'),
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      cacheWidth: _decodeWidth(
                        width,
                        height,
                        MediaQuery.devicePixelRatioOf(context),
                      ),
                      excludeFromSemantics: true,
                      filterQuality: FilterQuality.low,
                      frameBuilder: (context, child, frame, synchronous) {
                        if (frame != null || synchronous) {
                          _reportArtwork(true);
                          return child;
                        }
                        return _fallback();
                      },
                      errorBuilder: (context, error, stack) {
                        _reportArtwork(false);
                        return _fallback();
                      },
                    ),
                  ),
                ),
                const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xC20B1C2B)],
                        stops: [.65, 1],
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        8,
                        16,
                        math.max(12.0, height * .065),
                      ),
                      child: SizedBox(
                        width: math.min(420.0, width * .76),
                        child: SingleChildScrollView(
                          child: RepaintBoundary(
                            child: widget.failed
                                ? _failure(context)
                                : _loading(context, reduce),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Opt-in only: timestamps are relative to Dart app init, not OS launch.
/// Samples include up to 1.5 s after the first ready frame, to allow engine
/// timing batches to arrive. No telemetry is uploaded.
class SplashPerformanceProbe {
  static const enabled = bool.fromEnvironment('SPLASH_PROFILE');
  final _clock = Stopwatch();
  bool _listening = false;
  Timer? _stop;
  int _frames = 0, _overBudget = 0, _maxBuildUs = 0, _maxRasterUs = 0;

  void start() {
    if (!enabled) return;
    _clock.start();
    WidgetsBinding.instance.addTimingsCallback(_timings);
    _listening = true;
    mark('init');
  }

  void mark(String event) {
    if (!enabled) return;
    debugPrint(
      'SPLASH event=$event elapsed_ms=${_clock.elapsedMicroseconds / 1000}',
    );
  }

  void _timings(List<ui.FrameTiming> timings) {
    for (final frame in timings) {
      final build = frame.buildDuration.inMicroseconds;
      final raster = frame.rasterDuration.inMicroseconds;
      _frames++;
      if (build > _maxBuildUs) _maxBuildUs = build;
      if (raster > _maxRasterUs) _maxRasterUs = raster;
      if (build > 16667 || raster > 16667) _overBudget++;
    }
  }

  void readyFrame() {
    if (!enabled) return;
    mark('first_ready_frame');
    _stop = Timer(const Duration(milliseconds: 1500), () {
      if (!_listening) return;
      debugPrint(
        'SPLASH frames=$_frames over_60hz_budget=$_overBudget '
        'max_build_ms=${_maxBuildUs / 1000} '
        'max_raster_ms=${_maxRasterUs / 1000} '
        'window=init_to_ready_plus_1500ms',
      );
      dispose();
    });
  }

  void dispose() {
    _stop?.cancel();
    if (_listening) {
      WidgetsBinding.instance.removeTimingsCallback(_timings);
      _listening = false;
    }
    _clock.stop();
  }
}
