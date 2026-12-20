// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/info_screens.dart';
import 'package:mobile/presentation/screens/introduction_screen.dart';

import 'introduction_05a_test.dart' as base;
import 'introduction_interactive_test.dart' as demo;

void main() {
  test(
    'Every Journey load preserves its supports, area, layer and bearings',
    () {
      final levels = PhysicalContentRouting.campaign(candidateEnabled: true)
          .levels;
      var moved = 0;
      for (final level in levels) {
        final model = PhysicalContentRouting.journeyLevel(
          level.id,
          candidateEnabled: true,
        );
        final profile = model.configuration.arenaProfile!;
        final original = model.layout;
        final layout = original.forQuay(profile);
        expect(layout.byId.keys, unorderedEquals(original.byId.keys));
        for (final p in original.placements) {
          final q = layout.byId[p.cargoId]!;
          if (q.x != p.x || q.y != p.y) moved++;
          expect(q.layer, p.layer);
          final region = profile.usableRegions.singleWhere(
            (r) => r.contains(p.x, p.y, p.width, p.height),
          );
          expect(region.contains(q.x, q.y, q.width, q.height), isTrue);
          final a = p.physicalFootprint!, b = q.physicalFootprint!;
          expect(b.longAxis, same(a.longAxis));
          expect(b.sideAxis, same(a.sideAxis));
          for (final other in original.placements) {
            final before = a.overlapsInterior(other.physicalFootprint!);
            final after = layout.byId[other.cargoId]!;
            expect(b.overlapsInterior(after.physicalFootprint!), before);
            if (before) {
              expect(after.x - q.x, other.x - p.x);
              expect(after.y - q.y, other.y - p.y);
            }
          }
        }
      }
      expect(moved, greaterThan(0));
    },
  );

  testWidgets('Counter advances only on arrival, retry resets the drill', (
    t,
  ) async {
    final h = await demo.setup(t);
    final before = h.store.value;
    await demo.page(t, 1);
    String? counter(int i) =>
        t.widget<Text>(find.byKey(ValueKey('demo-counter-$i'))).data;
    await demo.tap(t, 'demo-cargo-0', milliseconds: 120);
    expect(counter(0), '0/1');
    await demo.frames(t, 500);
    expect(counter(0), '1/1');
    await demo.tap(t, 'demo-cargo-1');
    expect(counter(1), '1/1');
    await demo.tap(t, 'demo-again');
    expect(counter(0), '0/1');
    expect(counter(1), '0/1');
    expect(h.store.value, before);
  });

  testWidgets(
    'Every workshop teaches a complete action without writing progress',
    (t) async {
      final h = await demo.setup(t);
      final before = h.store.value;
      await demo.page(t, 2);
      final s = t.element(find.byType(IntroductionScreen)).l10n;
      Future<void> tap(String id) => demo.tap(t, 'demo-$id');
      Future<void> check(String id, String expected) async {
        await tap(id);
        expect(find.text(expected), findsOneWidget);
        expect(h.store.value, before);
        expect(t.takeException(), isNull);
      }

      await check('upper', s.introPathClear);
      await check('lower', s.introStored);
      await check('lesson-1', s.introPracticeA);
      await check('area-A', s.introPracticeB);
      await check('send', s.introPracticeC);
      await demo.shot(t, h.root, 'transfer');
      await check('area-B', s.introPracticeD);
      await check('lesson-2', s.introEven);
      await check('zone-1', s.introBowHeavy);
      await check('zone-2', s.introLeftHeavy);
      await demo.shot(t, h.root, 'stability');
      await check('zone-3', s.introBalanced);
      await check('lesson-3', s.introPair);
      await check('raw-1', s.introPair);
      await check('merge', s.introPair);
      await check('raw-0', s.introPairReady);
      await demo.shot(t, h.root, 'merge');
      await check('merge', s.introConverted);
      await check('lesson-4', s.introReserve);
      await check('reserve', s.introWaitOne);
      await demo.shot(t, h.root, 'wait');
      await check('wait', s.introDelivered);
      await check('retry', s.introReserve);
      await check('lesson-5', s.introLinkedPick);
      await check('linked-0', s.introLinkedShip);
      await demo.shot(t, h.root, 'linked');
      await check('linked-ship', s.introLinkedDone);
      await check('lesson-0', s.introTopFirst);
    },
  );

  for (final lang in ['tr', 'en']) {
    testWidgets('Help practice on a small phone with large $lang text', (
      t,
    ) async {
      final h = await demo.setup(t);
      final before = h.store.value;
      await base.mount(
        t,
        h.app,
        const HelpCenterScreen(),
        h.root,
        size: const Size(320, 568),
        scale: 2,
        language: lang,
      );
      final entry = find.byKey(const ValueKey('help-quay-practice'));
      await t.ensureVisible(entry);
      await t.pumpAndSettle();
      await t.tap(entry);
      await t.pumpAndSettle();
      for (int i = 0; i < 6; i++) {
        final key = 'demo-lesson-$i';
        await demo.tap(t, key);
        expect(
          t.getSize(find.byKey(ValueKey(key))).shortestSide,
          greaterThanOrEqualTo(44),
        );
        expect(t.takeException(), isNull);
      }
      await demo.tap(t, 'demo-linked-1');
      await demo.tap(t, 'demo-linked-ship');
      expect(find.text('2/2'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(HelpCenterScreen), findsOneWidget);
      expect(h.store.value, before);
    });
  }
}
