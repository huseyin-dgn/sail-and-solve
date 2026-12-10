// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'foundation_test.dart' show start, tapText;

void main() {
  testWidgets('Active full scene art is bundled; retired guide art is absent', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final name in [
        'auth_full_scene',
        'register_full_scene',
        'voyage_full_scene',
        'journey_full_scene',
      ]) {
        final data = await rootBundle.load('assets/art/$name.webp');
        expect(data.lengthInBytes, greaterThan(0));
      }
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      for (final name in [
        'guide_train_scene',
        'guide_storage_scene',
        'guide_ship_scene',
        'guide_route_scene',
      ]) {
        expect(manifest.listAssets(), isNot(contains('assets/art/$name.webp')));
      }
    });
  });

  testWidgets('Account pages stay minimal without enabling auth', (
    tester,
  ) async {
    await start(tester);
    await tapText(tester, 'Giriş yap');
    expect(find.byKey(const ValueKey('minimal-auth-page')), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tapText(tester, 'Hesap oluştur');
    expect(find.byKey(const ValueKey('minimal-auth-page')), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });
}
