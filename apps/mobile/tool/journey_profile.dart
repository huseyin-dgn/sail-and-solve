// Manual profile harness. In-memory guest only; never touches device saves.
// flutter run --profile -t tool/journey_profile.dart -d <device>
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/local_app_store.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/journey/journey_geography.dart';
import 'package:mobile/presentation/journey/journey_map.dart';
import 'package:mobile/presentation/journey/journey_region_screens.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/journey_screens.dart';
import 'package:mobile/presentation/widgets/premium_ui.dart';

class _MemoryStore implements LocalAppStore {
  String? data;
  @override
  Future<String?> read() async => data;
  @override
  Future<void> write(String value) async {
    data = value;
  }

  @override
  Future<void> remove() async {
    data = null;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final app = AppSession(store: _MemoryStore());
  await app.load();
  await app.startGuest();
  runApp(_ProfileApp(app));
}

class _ProfileApp extends StatefulWidget {
  const _ProfileApp(this.app);
  final AppSession app;
  @override
  State<_ProfileApp> createState() => _ProfileAppState();
}

class _ProfileAppState extends State<_ProfileApp> {
  final _navigator = GlobalKey<NavigatorState>();
  final _frames = <ui.FrameTiming>[];
  final _measurements = <Map<String, Object?>>[];
  void _timings(List<ui.FrameTiming> frames) => _frames.addAll(frames);
  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_timings);
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_timings);
    super.dispose();
  }

  Future<void> _settle() async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    await SchedulerBinding.instance.endOfFrame;
  }

  Future<void> _screen(String name, Widget screen) async {
    final watch = Stopwatch()..start();
    // Do not await the route result; measure the first built frame separately
    // from its normal 300 ms transition, then sample settled memory.
    _navigator.currentState!.push<void>(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    await SchedulerBinding.instance.endOfFrame;
    final first = watch.elapsedMicroseconds;
    await _settle();
    _measurements.add({
      'screen': name,
      'firstBuildMicroseconds': first,
      'rssBytes': ProcessInfo.currentRss,
      'imageCacheBytes': PaintingBinding.instance.imageCache.currentSizeBytes,
      'mapCacheEntries': JourneyMapGeometry.cachedAssets,
    });
  }

  Future<void> _back(String name) async {
    final watch = Stopwatch()..start();
    _navigator.currentState!.pop();
    await SchedulerBinding.instance.endOfFrame;
    final first = watch.elapsedMicroseconds;
    await _settle();
    _measurements.add({
      'screen': name,
      'firstBuildMicroseconds': first,
      'rssBytes': ProcessInfo.currentRss,
      'imageCacheBytes': PaintingBinding.instance.imageCache.currentSizeBytes,
    });
  }

  Future<void> _run() async {
    await _settle();
    final campaign = PhysicalContentRouting.campaign();
    for (var cycle = 0; cycle < 5; cycle++) {
      await _screen('collection-$cycle', const JourneyMapScreen());
      await _screen(
        'exploration-$cycle',
        JourneyRegionExplorationScreen(region: journeyRegions.first),
      );
      await JourneyMapGeometry.load('assets/maps/world.jgm');
      final geometry = await JourneyMapGeometry.load(
        'assets/maps/turkey_overview.jgm',
      );
      _measurements.add({
        'geometryPrepareMicroseconds': geometry.prepareMicroseconds,
      });
      await _screen(
        'selection-$cycle',
        JourneyRegionLevelsScreen(region: journeyRegions.first),
      );
      await _screen(
        'gameplay-$cycle',
        JourneyPlayScreen(
          app: widget.app,
          levelId: campaign.startLevelId,
          autoTick: false,
        ),
      );
      await _back('gameplay-to-selection-$cycle');
      await _back('selection-to-exploration-$cycle');
      await _back('exploration-to-collection-$cycle');
      await _back('collection-to-menu-$cycle');
    }
    await _settle();
    final result = {
      'environment': Platform.operatingSystem,
      'profile': const bool.fromEnvironment('dart.vm.profile'),
      'campaignLevels': campaign.levels.length,
      'samples': _measurements,
      'frames': [
        for (final f in _frames)
          {
            'buildUs': f.buildDuration.inMicroseconds,
            'rasterUs': f.rasterDuration.inMicroseconds,
            'totalUs': f.totalSpan.inMicroseconds,
          },
      ],
      'notes': 'Automated route pushes, 5 cycles, no scrolling; firstBuild is not input-to-present latency; emulator is not physical hardware.',
    };
    final file = File('${Directory.systemTemp.path}/journey_profile.json');
    await file.writeAsString(jsonEncode(result));
    // ignore: avoid_print
    print('JOURNEY_PROFILE_RESULT ${file.path} ${jsonEncode(result)}');
  }

  @override
  Widget build(BuildContext context) => AppScope(
    session: widget.app,
    child: MaterialApp(
      navigatorKey: _navigator,
      theme: PremiumTheme.data,
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(
        body: Center(child: Text('Journey profile harness')),
      ),
    ),
  );
}
