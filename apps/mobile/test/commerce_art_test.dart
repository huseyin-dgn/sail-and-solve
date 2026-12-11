// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/store_screen.dart';
import 'package:mobile/presentation/widgets/harbor_commerce_art.dart';
import 'package:mobile/presentation/widgets/level_notice_art.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

Future<void> mount(
  WidgetTester t,
  AppSession app,
  Widget home,
  String language,
) async {
  await t.pumpWidget(
    AppScope(
      session: app,
      child: MaterialApp(
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    ),
  );
  await t.pumpAndSettle();
}

void viewport(WidgetTester t, Size size) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> tap(WidgetTester t, String key) async {
  final target = find.byKey(ValueKey(key));
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  for (final (size, language) in [
    (const Size(320, 568), 'tr'),
    (const Size(844, 390), 'en'),
  ]) {
    testWidgets('ART24 actual offline store fits $size $language', (t) async {
      viewport(t, size);
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      final before = app.playerProgression.toJson();
      await mount(t, app, const StoreScreen(), language);
      expect(find.byKey(const ValueKey('art24-title')), findsOneWidget);
      final scrollable = find.descendant(
        of: find.byKey(const ValueKey('art24-store-scroll')),
        matching: find.byType(Scrollable),
      );
      Future<void> reveal(Finder target) async {
        await t.scrollUntilVisible(target, 100, scrollable: scrollable);
        await t.pumpAndSettle();
        await Scrollable.ensureVisible(t.element(target), alignment: 0.5);
        await t.pumpAndSettle();
        expect(target, findsOneWidget);
        final visible = t.getRect(scrollable).overlaps(t.getRect(target));
        expect(visible, isTrue);
      }

      final balance = find.byKey(const ValueKey('store-personal-balance'));
      await reveal(balance);
      expect(
        t.widget<Text>(balance).data,
        '${t.element(balance).l10n.storePersonal}: ${app.playerProgression.wallet.balance}',
      );
      final verified = find.byKey(const ValueKey('store-server-purchase'));
      await reveal(verified);
      expect(t.widget<FilledButton>(verified).onPressed, isNull);
      final providers = find.byKey(const ValueKey('art24-providers'));
      // The full providers card can be taller than the viewport at 2x text.
      // Bring it into the tree and check existence, not a center hit test.
      await t.scrollUntilVisible(providers, 100, scrollable: scrollable);
      await t.pumpAndSettle();
      expect(providers, findsOneWidget);
      expect(app.playerProgression.toJson(), before);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'ART25 real receipt, later, failed save and durable acknowledgement',
    (t) async {
      viewport(t, const Size(320, 568));
      final store = TestStore();
      final app = await proof.owner(store);
      addTearDown(app.dispose);
      final controller = JourneyController(
        app: app,
        campaign: proof.campaign,
        levelId: proof.first,
        autoTick: false,
      );
      addTearDown(controller.dispose);
      await proof.winFirst(controller);
      final notice = app.pendingLevelNotice!;
      final before = app.playerProgression.toJson();
      await mount(
        t,
        app,
        const Scaffold(body: Center(child: HarborLevelNoticeAction())),
        'tr',
      );
      await tap(t, 'art25-open-notice');
      expect(
        t.widget<Text>(find.byKey(const ValueKey('art25-level'))).data,
        '${notice.afterLevel}',
      );
      expect(
        t.widget<Text>(find.byKey(const ValueKey('art25-xp'))).data,
        '+${notice.xpDelta} XP',
      );
      await tap(t, 'art25-later');
      expect(app.pendingLevelNotice!.id, notice.id);
      await tap(t, 'art25-open-notice');
      store.failWrite = true;
      await tap(t, 'art25-acknowledge');
      expect(app.pendingLevelNotice!.id, notice.id);
      expect(find.byKey(const ValueKey('art25-level-dialog')), findsOneWidget);
      store.failWrite = false;
      await tap(t, 'art25-acknowledge');
      expect(app.pendingLevelNotice, isNull);
      expect(find.byKey(const ValueKey('art25-open-notice')), findsNothing);
      expect(app.playerProgression.toJson(), before);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      final reloaded = await proof.owner(store);
      addTearDown(reloaded.dispose);
      expect(reloaded.pendingLevelNotice, isNull);
      expect(reloaded.playerProgression.toJson(), before);
    },
  );

  testWidgets('ART26 real counts and long labels fit narrow menu row', (
    t,
  ) async {
    viewport(t, const Size(320, 568));
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 180,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  HarborAssistanceRow(
                    kind: AssistanceKind.hint,
                    label: 'İpucu',
                    remaining: 3,
                    available: true,
                  ),
                  HarborAssistanceRow(
                    kind: AssistanceKind.checkpoint,
                    label: 'Kontrol noktasına dön',
                    remaining: 0,
                    available: false,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('İpucu (3)'), findsOneWidget);
    expect(find.text('Kontrol noktasına dön (0)'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
