// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/presentation/widgets/journey_route_art.dart';
import 'package:mobile/presentation/widgets/voyage_page.dart';

void main() {
  testWidgets('V6 decorative port and harbor assets are bundled', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final name in [
        'v6_port_1',
        'v6_port_2',
        'v6_port_3',
        'v6_port_4',
        'v6_chapter_harbor',
        'auth_full_scene',
        'register_full_scene',
      ]) {
        expect(
          (await rootBundle.load('assets/art/$name.webp')).lengthInBytes,
          greaterThan(0),
        );
      }
    });
  });

  for (final width in [280.0, 360.0, 520.0]) {
    testWidgets('Decorative voyage is bounded and non-interactive at $width', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(width: width, child: const JourneyRouteArt()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsNWidgets(4));
      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(Text), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Panel keeps real large-text content accessible', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: VoyagePanel(
              emblem: Icons.anchor,
              child: TextButton(
                onPressed: () {},
                child: const Text('Continue'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Continue'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
