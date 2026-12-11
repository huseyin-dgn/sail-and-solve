// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/presentation/journey/harbor_information.dart';
import 'package:mobile/presentation/journey/journey_geography.dart';
import 'package:mobile/presentation/screens/splash_screen.dart';

import 'journey_progress_test.dart' as proof;
import 'journey_ux_harbor_test.dart' as ux;
import 'journey_widget_test.dart' as journey;
import 'test_store.dart';

void main() {
  for (final region in journeyRegions) {
    for (final language in ['tr', 'en']) {
      testWidgets('reviewed story render ${region.id} $language', (t) async {
        ux.viewport(t, const Size(393, 852));
        await journey.fonts(t);
        final app = await proof.owner(TestStore());
        addTearDown(app.dispose);
        final location = region.id == 'east_asia'
            ? region.locations.firstWhere((p) => p.id == 'wpi-61560')
            : region.id == 'arctic'
            ? region.locations.firstWhere((p) => p.id == 'wpi-20486')
            : region.locations.first;
        await journey.mount(
          t,
          app,
          proof.FakeClock(),
          language: language,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showJourneyHarborInformation(
                  context,
                  region,
                  location,
                  language == 'tr',
                ),
                child: const Text('Open story'),
              ),
            ),
          ),
        );
        await t.tap(find.text('Open story'));
        await t.pumpAndSettle();
        await journey.mapsReady(t);
        final info = journeyHarborInformation[location.id]!;
        expect(
          find.text(info.didYouKnowTitle!.resolve(language == 'tr')),
          findsOneWidget,
        );
        expect(
          find.text(language == 'tr' ? 'Kaynaklar' : 'Sources'),
          findsNothing,
        );
        expect(t.takeException(), isNull);
        await ux.captureUx(t, 'reviewed-story-${region.id}-$language');
        await t.pumpWidget(const SizedBox());
      });
    }
  }
  testWidgets('real splash artwork render portrait and landscape', (t) async {
    ux.viewport(t, const Size(393, 852));
    await journey.fonts(t);
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    for (final size in [const Size(393, 852), const Size(800, 360)]) {
      t.view.physicalSize = size;
      await journey.mount(
        t,
        app,
        proof.FakeClock(),
        home: SplashScreen(
          localReady: false,
          failed: false,
          reduceAnimations: true,
          onRetry: () {},
          onArtworkPresented: (_) {},
        ),
      );
      await t.pumpAndSettle();
      await ux.captureUx(t, 'reviewed-splash-${size.width.toInt()}');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
  });
}
