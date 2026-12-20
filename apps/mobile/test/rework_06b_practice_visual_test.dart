// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/info_screens.dart';
import 'package:mobile/presentation/screens/introduction_screen.dart';
import 'package:mobile/presentation/widgets/introduction_demo.dart';

import 'introduction_05a_test.dart' as base;
import 'introduction_interactive_test.dart' as demo;
import 'rework_06b_visual_test.dart' as visual;

void main() {
  for (final (size, language, scale) in [
    (const Size(320, 568), 'tr', 1.0),
    (const Size(393, 852), 'tr', 1.0),
    (const Size(320, 568), 'tr', 2.0),
    (const Size(320, 568), 'en', 2.0),
  ]) {
    testWidgets('Six real practice flows $size $language x$scale', (t) async {
      final h = await demo.setup(t);
      await base.mount(
        t,
        h.app,
        const IntroductionScreen(replay: true),
        h.root,
        size: size,
        language: language,
        scale: scale,
      );
      final saved = h.store.value;
      final suffix = '${size.width.toInt()}-$language-${scale.toInt()}x';
      Future<void> shot(String name) async {
        // ensureVisible also scrolls ancestors when revealing a horizontal
        // lesson tab. Capture the entire scene from its top, not that temporary
        // tab-alignment scroll position. This does not alter the widget tree.
        t
            .widget<SingleChildScrollView>(
              find.byKey(const ValueKey('intro-scroll')),
            )
            .controller!
            .jumpTo(0);
        await t.pump();
        await visual.png(t, h.root, name);
      }

      if (scale == 1) await shot('intro-01-$suffix');
      await demo.page(t, 1);
      await shot('intro-loading-$suffix');
      await demo.tap(t, 'demo-cargo-1'); // The gold ship has not arrived yet.
      expect(
        t.widget<Text>(find.byKey(const ValueKey('demo-counter-1'))).data,
        '0/1',
      );
      await demo.tap(t, 'demo-cargo-0');
      expect(
        t.widget<Text>(find.byKey(const ValueKey('demo-counter-0'))).data,
        '1/1',
      );
      await shot('intro-loading-next-ship-$suffix');
      await demo.tap(t, 'demo-cargo-1');
      await base.press(t, 'intro-next');
      const names = [
        'layers',
        'transfer',
        'balance',
        'transformation',
        'future',
        'linked',
      ];
      for (var lesson = 0; lesson < 6; lesson++) {
        await demo.tap(t, 'demo-lesson-$lesson');
        final label = t.element(find.byType(IntroductionScreen)).l10n;
        final namesLocalized = [
          label.introStack,
          label.introTransfer,
          label.introBalance,
          label.introConvert,
          label.introDelay,
          label.introLinked,
        ];
        expect(find.text(namesLocalized[lesson]), findsWidgets);
        expect(
          t.getSize(find.byKey(ValueKey('demo-lesson-$lesson'))).shortestSide,
          greaterThanOrEqualTo(44),
        );
        await shot('practice-${names[lesson]}-before-$suffix');
        final actions = switch (lesson) {
          0 => ['upper', 'lower', 'stored'],
          1 => ['area-A', 'send', 'area-B', 'transfer-ship'],
          2 => ['zone-1', 'zone-2', 'zone-3'],
          3 => ['raw-0', 'raw-1', 'merge', 'output'],
          4 => ['reserve', 'wait'],
          _ => ['linked-0', 'linked-ship'],
        };
        for (final action in actions) {
          final key = 'demo-$action';
          final target = find.byKey(ValueKey(key));
          if (target.hitTestable().evaluate().isEmpty)
            await t.ensureVisible(target);
          await t.pump();
          expect(
            target.hitTestable(),
            findsOneWidget,
            reason: '$key must be accessible',
          );
          await demo.tap(t, key);
        }
        if (lesson == 0 || lesson == 1 || lesson == 3) {
          expect(
            t.widget<Text>(find.byKey(const ValueKey('demo-notice'))).data,
            lesson == 0 ? label.introCargoLoaded : label.introPracticeDelivered,
          );
        }
        expect(t.takeException(), isNull);
        await shot('practice-${names[lesson]}-complete-$suffix');
        expect(h.store.value, saved);
      }
      if (scale == 1) {
        for (var index = 3; index < 5; index++) {
          await base.press(t, 'intro-next');
          await shot('intro-0${index + 1}-$suffix');
        }
        await base.mount(
          t,
          h.app,
          const HelpCenterScreen(),
          h.root,
          size: size,
        );
        final entry = find.byKey(const ValueKey('help-quay-practice'));
        await t.ensureVisible(entry);
        await t.pumpAndSettle();
        await visual.png(t, h.root, 'help-practice-entry-$suffix');
        await t.tap(entry);
        await t.pumpAndSettle();
        expect(find.byType(IntroductionDemo), findsOneWidget);
        await demo.tap(t, 'demo-lesson-5');
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(find.byType(HelpCenterScreen), findsOneWidget);
        expect(h.store.value, saved);
      }
      await t.pumpWidget(const SizedBox());
    });
  }
}
