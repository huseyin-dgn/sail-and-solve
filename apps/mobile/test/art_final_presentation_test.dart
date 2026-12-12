// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/arena_camera_projection.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/theme/app_theme.dart';
import 'package:mobile/presentation/widgets/harbor_reward_art.dart';

void main() {
  test(
    'physical fit uses the available window without changing world geometry',
    () {
      const projection = ArenaCameraProjection(isometric: true);
      const world = Rect.fromLTWH(8, 8, 43, 18);
      const viewport = Size(375, 300);
      final legacy = projection.fit(world, viewport);
      final physical = projection.fit(
        world,
        viewport,
        inset: 20,
        maximumScale: 8,
      );
      final oldBounds = MatrixUtils.transformRect(legacy, world);
      final newBounds = MatrixUtils.transformRect(physical, world);
      expect(newBounds.width, greaterThan(oldBounds.width * 2));
      expect((Offset.zero & viewport).contains(newBounds.topLeft), isTrue);
      expect((Offset.zero & viewport).contains(newBounds.bottomRight), isTrue);
      expect(newBounds.center.dx, closeTo(viewport.width / 2, .001));
      expect(newBounds.center.dy, closeTo(viewport.height / 2, .001));
    },
  );

  testWidgets('compiled first Journey area has readable cargo at 375x667', (
    t,
  ) async {
    t.view.physicalSize = const Size(375, 667);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final campaign = PhysicalContentRouting.campaign(candidateEnabled: true);
    final level = PhysicalContentRouting.journeyLevel(
      campaign.startLevelId,
      candidateEnabled: true,
    );
    final session = HarborSession(configuration: level.configuration);
    addTearDown(session.dispose);
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DenseHarborScreen(level: level, session: session),
      ),
    );
    await t.pumpAndSettle();
    void verifyArea() {
      final arena = t.getRect(find.byKey(const ValueKey('dense-arena')));
      final cargo = [
        for (final train in session.view.activeTrains)
          for (final wagon in train.activeWagons)
            for (final c in wagon.cargo)
              if (session.state.transfer.locate(c.id)!.isAccessible) c,
      ];
      expect(cargo, isNotEmpty);
      for (final c in cargo) {
        final token = find.byKey(ValueKey('arena-${c.id.value}'));
        final box = t.renderObject<RenderBox>(token);
        final rect = MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        );
        expect(rect.width, greaterThanOrEqualTo(44), reason: c.id.value);
        expect(rect.height, greaterThanOrEqualTo(30), reason: c.id.value);
        expect(
          arena.contains(box.localToGlobal(box.size.center(Offset.zero))),
          isTrue,
        );
        expect(token.hitTestable(), findsOneWidget);
      }
    }

    verifyArea();
    final areaB = session.view.consequence.areas[1].id;
    await t.tap(find.byKey(ValueKey('consequence-area-${areaB.value}')));
    await t.pumpAndSettle();
    expect(session.interactionAreaId, areaB);
    verifyArea();
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('375x667 result actions stay visible while rewards scroll', (
    t,
  ) async {
    t.view.physicalSize = const Size(375, 667);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    var taps = 0;
    const scrollKey = ValueKey('result-scroll');
    const actionKey = ValueKey('next-action');
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HarborResultLayout(
            scrollKey: scrollKey,
            content: Column(
              children: [
                const HarborRewardTile(
                  icon: Icons.monetization_on_rounded,
                  value: '+60',
                  label: 'Liman parası',
                ),
                for (var i = 0; i < 20; i++)
                  SizedBox(height: 55, child: Text('Reward $i')),
              ],
            ),
            actions: FilledButton(
              key: actionKey,
              onPressed: () => taps++,
              child: const Text('Next'),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(HarborCoin), findsOneWidget);
    expect(find.text('+60'), findsOneWidget);
    expect(find.byKey(actionKey).hitTestable(), findsOneWidget);
    final before = t.getRect(find.byKey(actionKey));
    await t.drag(find.byKey(scrollKey), const Offset(0, -500));
    await t.pumpAndSettle();
    expect(t.getRect(find.byKey(actionKey)), before);
    await t.tap(find.byKey(actionKey));
    expect(taps, 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('short high-text-scale result remains scrollable', (t) async {
    t.view.physicalSize = const Size(320, 393);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    const actionKey = ValueKey('retry-action');
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HarborResultLayout(
            scrollKey: const ValueKey('result-scroll'),
            content: const SizedBox(height: 450, child: Text('Rewards')),
            actions: FilledButton(
              key: actionKey,
              onPressed: () {},
              child: const Text('Retry'),
            ),
          ),
        ),
      ),
    );
    await t.ensureVisible(find.byKey(actionKey));
    await t.pumpAndSettle();
    expect(find.byKey(actionKey).hitTestable(), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
