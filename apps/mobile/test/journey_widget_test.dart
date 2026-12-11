import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/local_app_data.dart';
import 'package:mobile/development/journey_campaign.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/journey/journey_map.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/prototype/prototype_l10n.dart';
import 'package:mobile/presentation/screens/journey_screens.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'dense_harbor_widget_test.dart' show button, drag, reveal;
import 'foundation_test.dart' as foundation;
import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

Future<void> card(WidgetTester t, String key) async {
  final target = find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(FilledButton),
  );
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      220,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> openRegionRoute(WidgetTester t) async {
  final target = find.byKey(const ValueKey('journey-open-route'));
  await t.ensureVisible(target);
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> mapsReady(WidgetTester t) async {
  final maps = t
      .widgetList<JourneyGeographicMap>(find.byType(JourneyGeographicMap))
      .toList();
  await t.runAsync(() async {
    for (final map in maps) {
      await JourneyMapGeometry.load(
        map.world
            ? 'assets/maps/world.jgm'
            : map.region.geometryAsset('overview'),
      );
      if (!map.world)
        await JourneyMapGeometry.load('assets/maps/${map.region.id}.jrt');
    }
  });
  await t.pumpAndSettle();
  final images = t
      .widgetList<Image>(find.byType(Image))
      .map((w) => w.image)
      .toSet();
  final context = t.element(find.byType(MaterialApp));
  await t.runAsync(() async {
    for (final provider in images) await precacheImage(provider, context);
  });
  await t.pumpAndSettle();
}

Future<void> fonts(WidgetTester t) async {
  final dir = Platform.environment['PROTOTYPE_FONT_DIR'];
  if (dir == null) return;
  await t.runAsync(() async {
    final loader = FontLoader('Roboto')
      ..addFont(
        File('$dir/roboto-regular.ttf')
            .readAsBytes()
            .then(ByteData.sublistView),
      );
    await loader.load();
    // Button-local styles use the test binding's default family. Give that
    // family readable glyphs as well, without changing application typography.
    final fallback = FontLoader('Ahem')
      ..addFont(
        File('$dir/roboto-regular.ttf')
            .readAsBytes()
            .then(ByteData.sublistView),
      );
    await fallback.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        File('$dir/materialicons-regular.otf')
            .readAsBytes()
            .then(ByteData.sublistView),
      );
    await icons.load();
  });
}

Future<void> capture(WidgetTester t, String name) async {
  await t.runAsync(() async {
    final boundary = t.renderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary).first,
    );
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/gc15/$name.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> mount(
  WidgetTester t,
  AppSession app,
  proof.FakeClock clock, {
  String language = 'en',
  Widget? home,
}) async {
  // A disposed widget test has its own fake async zone. Do not carry an
  // unfinished asset future from that zone into the next test's cache.
  JourneyMapGeometry.clearTestCache();
  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('journey-test-app-capture'),
      child: AppScope(
        session: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light.copyWith(
            textTheme: AppTheme.light.textTheme.apply(fontFamily: 'Roboto'),
          ),
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home ?? const JourneyMapScreen(),
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => settings.name == '/journey-level'
                ? JourneyPlayScreen(
                    app: app,
                    levelId: EntityId(settings.arguments as String),
                    clock: clock,
                    autoTick: false,
                  )
                : const Scaffold(body: Text('SETTINGS')),
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  // The fixed dense-simple/dense-medium scenarios below deliberately exercise
  // the legacy campaign. Run them with PHYSICAL_PRODUCTION_CANDIDATE=false.
  // The current geographic route and pause are covered independently below.
  testWidgets(
    'Main menu Journey route reaches real level and two-level progression',
    (t) async {
      final store = TestStore()
        ..value = LocalAppData(
          isGuest: true,
          profile: PlayerProfile.create(),
          preferences: const AppPreferences(language: AppLanguage.english),
        ).encode();
      await foundation.start(t, store: store, locale: const Locale('en'));
      await foundation.tapText(t, 'Journey');
      await card(t, 'port-foundations');
      await openRegionRoute(t);
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('dense-medium')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      final locked = t.widget<FilledButton>(
        find.descendant(
          of: find.byKey(const ValueKey('dense-medium')),
          matching: find.byType(FilledButton),
        ),
      );
      expect(locked.onPressed, isNull);
      await card(t, 'dense-simple');
      var screen = t.widget<DenseHarborScreen>(find.byType(DenseHarborScreen));
      final level = JourneyDevelopmentCampaign.level(
        screen.session!.configuration.id,
      );
      await reveal(t, level, level.walkthrough.first.$1);
      await drag(
        t,
        level.walkthrough.first.$1,
        find.byKey(const ValueKey('dense-dock-dock-a')),
      );
      proof.solve(screen.session!, level);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('journey-next')), findsOneWidget);
      await button(t, 'journey-next');
      screen = t.widget<DenseHarborScreen>(find.byType(DenseHarborScreen));
      expect(screen.session!.configuration.id.value, 'dense-medium');
      proof.solve(
        screen.session!,
        JourneyDevelopmentCampaign.level(screen.session!.configuration.id),
      );
      await t.pumpAndSettle();
      final data = LocalAppData.decode(store.value);
      final owner = 'guest/${data.profile!.id}';
      final progress = JourneyProgress.fromJson(
        (data.journeyProfiles[owner]
            as Map)[JourneyDevelopmentCampaign.catalog.id.value],
      );
      expect(progress.records, hasLength(2));
      expect(find.byKey(const ValueKey('journey-next')), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
    skip: PhysicalContentRouting.candidateEnabledByBuild,
  );
  testWidgets('Direct locked route never creates a game session', (t) async {
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final campaign = PhysicalContentRouting.campaign();
    final locked = campaign.levels[1];
    expect(
      campaign.unlocked(app.journeyProgress(campaign), locked.id),
      isFalse,
    );
    await mount(
      t,
      app,
      proof.FakeClock(),
      home: JourneyPlayScreen(app: app, levelId: locked.id),
    );
    expect(find.byType(DenseHarborScreen), findsNothing);
    expect(find.text('Locked'), findsOneWidget);
  });
  testWidgets(
    'Save failure UI does not offer next level until retry succeeds',
    (t) async {
      final store = TestStore(), app = await proof.owner(store);
      addTearDown(app.dispose);
      await mount(t, app, proof.FakeClock());
      await card(t, 'port-foundations');
      await openRegionRoute(t);
      await card(t, 'dense-simple');
      final screen = t.widget<DenseHarborScreen>(
        find.byType(DenseHarborScreen),
      );
      store.failWrite = true;
      proof.solve(
        screen.session!,
        JourneyDevelopmentCampaign.level(screen.session!.configuration.id),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('journey-retry-save')), findsOneWidget);
      expect(find.byKey(const ValueKey('journey-next')), findsNothing);
      store.failWrite = false;
      await button(t, 'journey-retry-save');
      expect(find.byKey(const ValueKey('journey-next')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
    skip: PhysicalContentRouting.candidateEnabledByBuild,
  );
  testWidgets(
    'Exit confirmation abandons unfinished session without persistence',
    (t) async {
      final store = TestStore(), app = await proof.owner(store);
      addTearDown(app.dispose);
      await mount(t, app, proof.FakeClock());
      await card(t, 'port-foundations');
      await openRegionRoute(t);
      await card(t, 'dense-simple');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      final context = t.element(find.byType(AlertDialog));
      final text = PrototypeL10n(context).t('journeyLevels');
      final confirm = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(text),
      );
      await t.tap(confirm);
      await t.pumpAndSettle();
      expect(find.byType(DenseHarborScreen), findsNothing);
      expect(
        app.journeyProgress(JourneyDevelopmentCampaign.catalog).records,
        isEmpty,
      );
      await t.pumpWidget(const SizedBox());
    },
    skip: PhysicalContentRouting.candidateEnabledByBuild,
  );
  for (final size in [
    const Size(320, 568),
    const Size(393, 852),
    const Size(430, 932),
    const Size(768, 1024),
    const Size(1440, 900),
  ]) {
    for (final language in ['en', 'tr']) {
      testWidgets('Journey map cards HUD pause win loss at $size $language', (
        t,
      ) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        t.view.padding = const FakeViewPadding(top: 24, bottom: 16);
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.view.resetPadding);
        t.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        t.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
        await fonts(t);
        final app = await proof.owner(TestStore());
        addTearDown(app.dispose);
        final clock = proof.FakeClock();
        await mount(t, app, clock, language: language);
        if (language == 'en') await capture(t, 'map-${size.width.toInt()}');
        await card(t, 'port-foundations');
        await openRegionRoute(t);
        await card(t, 'dense-simple');
        final screen = t.widget<DenseHarborScreen>(
          find.byType(DenseHarborScreen),
        );
        expect(
          find.textContaining(language == 'tr' ? 'Süre' : 'Time'),
          findsWidgets,
        );
        await button(t, 'dense-pause');
        if (language == 'en') await capture(t, 'pause-${size.width.toInt()}');
        expect(find.byKey(const ValueKey('level-future')), findsNothing);
        await button(t, 'dense-resume');
        if (language == 'en') await capture(t, 'game-${size.width.toInt()}');
        proof.solve(
          screen.session!,
          JourneyDevelopmentCampaign.level(screen.session!.configuration.id),
        );
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('journey-next')), findsOneWidget);
        if (language == 'en') await capture(t, 'won-${size.width.toInt()}');
        final restart = find.widgetWithText(
          OutlinedButton,
          PrototypeL10n(t.element(find.byType(DenseHarborScreen))).t('restart'),
        );
        await t.ensureVisible(restart);
        await t.tap(restart);
        await t.pumpAndSettle();
        final fresh = t.widget<DenseHarborScreen>(
          find.byType(DenseHarborScreen),
        );
        expect(
          fresh.session!.state.sessionId,
          isNot(screen.session!.state.sessionId),
        );
        clock.now += 300001;
        fresh.session!.pulseTime();
        await t.pumpAndSettle();
        expect(fresh.session!.state.status, GameSessionStatus.lost);
        expect(find.byKey(const ValueKey('journey-next')), findsNothing);
        if (language == 'en') await capture(t, 'lost-${size.width.toInt()}');
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }, skip: PhysicalContentRouting.candidateEnabledByBuild);
    }
  }
  testWidgets(
    'Physical Journey geographic route pauses and resumes the actual level',
    (t) async {
      t.view.physicalSize = const Size(393, 852);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      final campaign = PhysicalContentRouting.campaign();
      final first = campaign.levels.first;
      expect(
        campaign.unlocked(app.journeyProgress(campaign), first.id),
        isTrue,
      );
      await mount(t, app, proof.FakeClock());
      await card(t, 'journey-region-turkey');
      await openRegionRoute(t);
      await button(t, 'journey-start-next');
      final play = t.widget<JourneyPlayScreen>(find.byType(JourneyPlayScreen));
      expect(play.levelId, first.id);
      final session = t
          .widget<DenseHarborScreen>(find.byType(DenseHarborScreen))
          .session!;
      final identity = session.state.sessionId;
      final moves = session.state.movesUsed;
      expect(session.canInteract, isTrue);
      await button(t, 'dense-pause');
      expect(session.state.status, GameSessionStatus.paused);
      await button(t, 'dense-resume');
      expect(session.state.status, GameSessionStatus.active);
      expect(session.state.sessionId, identity);
      expect(session.state.movesUsed, moves);
      expect(app.journeyProgress(campaign).records, isEmpty);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
    skip: !PhysicalContentRouting.candidateEnabledByBuild,
  );
}
