// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/journey/journey_region_screens.dart';

import 'journey_progress_test.dart' as proof;
import 'journey_widget_test.dart' as journey;
import 'test_store.dart';

const _regions = [
  'turkey',
  'aegean',
  'mediterranean',
  'northern_europe',
  'africa',
  'middle_east',
  'indian',
  'southeast_asia',
  'east_asia',
  'oceania',
  'pacific',
  'atlantic',
  'baltic',
  'caribbean',
  'north_america',
  'south_atlantic',
  'andes',
  'arctic',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Every regional illustration is bundled within the artwork budget',
    () async {
      var bytes = 0;
      for (final id in _regions) {
        final image = await rootBundle.load(
          'assets/art/journey_region_$id.webp',
        );
        expect(image.lengthInBytes, greaterThan(0));
        bytes += image.lengthInBytes;
      }
      // Preserve the original twelve's 384 KiB budget; six new 400x200 covers
      // have a separate 224 KiB allowance.
      expect(bytes, lessThan(608 * 1024));
    },
  );

  for (final language in ['tr', 'en']) {
    testWidgets('Region collection uses real progress and locks in $language', (
      t,
    ) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      t.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final store = TestStore();
      final app = await proof.owner(store);
      addTearDown(app.dispose);
      final before = store.value;
      final campaign = PhysicalContentRouting.campaign();
      await journey.mount(t, app, proof.FakeClock(), language: language);
      final summary = find.byKey(const ValueKey('journey-region-summary'));
      expect(summary, findsOneWidget);
      expect(
        find.descendant(
          of: summary,
          matching: find.text('0 / ${campaign.levels.length}'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: summary,
          matching: find.text(
            '0 / ${campaign.levels.where((l) => l.stars != null).length * JourneyStarAward.maximum}',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          language == 'tr' ? 'Türkiye Kıyılarında' : 'Along the Turkish Coast',
        ),
        findsOneWidget,
      );
      for (final id in _regions) {
        final region = find.byKey(ValueKey('journey-region-$id'));
        expect(region, findsOneWidget);
        final button = t.widget<FilledButton>(
          find.descendant(of: region, matching: find.byType(FilledButton)),
        );
        expect(button.onPressed, isNotNull);
        expect(
          button.style!.backgroundColor!.resolve({}),
          id == 'turkey' ? const Color(0xFFE7BD70) : const Color(0xFF435866),
        );
        expect(
          find.descendant(
            of: region,
            matching: find.byIcon(
              id == 'turkey' ? Icons.play_arrow_rounded : Icons.lock_rounded,
            ),
          ),
          findsOneWidget,
        );
      }
      expect(
        find.textContaining(language == 'tr' ? 'Hazırlanıyor' : 'Coming soon'),
        findsWidgets,
      );
      expect(find.byKey(ValueKey(campaign.startLevelId.value)), findsNothing);
      await journey.card(t, 'journey-region-turkey');
      expect(find.byType(JourneyRegionExplorationScreen), findsOneWidget);
      expect(find.byKey(ValueKey(campaign.startLevelId.value)), findsNothing);
      await t.ensureVisible(find.byKey(const ValueKey('journey-open-route')));
      await t.tap(find.byKey(const ValueKey('journey-open-route')));
      await t.pumpAndSettle();
      expect(find.byType(JourneyRegionLevelsScreen), findsOneWidget);
      expect(store.value, before);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
