import 'dart:io';
import 'dart:ui' as ui;

// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

void main() {
  for (final (name, size, example, overview) in [
    ('phone', const Size(393, 852), ArenaExample.medium, false),
    ('loaded', const Size(393, 852), ArenaExample.simple, false),
    ('overview', const Size(393, 852), ArenaExample.hard, true),
    ('tablet', const Size(768, 1024), ArenaExample.hard, true),
    ('desktop', const Size(1160, 900), ArenaExample.hard, true),
  ]) {
    testWidgets('Render dense $name arena for visual review', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final fonts = Platform.environment['PROTOTYPE_FONT_DIR'];
      if (fonts != null)
        await t.runAsync(() async {
          final font = FontLoader('Roboto');
          for (final name in [
            'roboto-regular.ttf',
            'roboto-bold.ttf',
            'roboto-black.ttf',
          ])
            font.addFont(
              File('$fonts/$name')
                  .readAsBytes()
                  .then((b) => ByteData.sublistView(b)),
            );
          await font.load();
          final icons = FontLoader('MaterialIcons')
            ..addFont(
              File('$fonts/materialicons-regular.otf')
                  .readAsBytes()
                  .then((b) => ByteData.sublistView(b)),
            );
          await icons.load();
        });
      final level = DenseArenaExamples.build(example),
          s = HarborSession(
            configuration: DenseArenaExamples.build(example).configuration,
          );
      addTearDown(s.dispose);
      if (name == 'loaded') {
        for (final (cargo, ship) in level.walkthrough.take(3)) {
          final result = s.move(s.select(cargo)!, CargoDestination.ship(ship))!;
          expect(result.isApplied, isTrue);
          s.finishAnimation(s.transition!.serial);
        }
      }
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light.copyWith(
            textTheme: AppTheme.light.textTheme.apply(fontFamily: 'Roboto'),
          ),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RepaintBoundary(
            key: const ValueKey('dense-render'),
            child: DenseHarborScreen(
              level: level,
              session: s,
              developmentTools: true,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      // Image decoding runs outside the fake widget clock. Wait for it before
      // capturing so an empty first frame cannot pass as visual validation.
      final context = t.element(find.byType(DenseHarborScreen));
      await t.runAsync(() async {
        final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
        for (final asset in manifest.listAssets().where(
          (asset) => asset.startsWith('assets/art/game_') ||
              asset.startsWith('assets/art/pro04_ref_') ||
              asset.startsWith('assets/art/pro04d_'),
        )) {
          await precacheImage(AssetImage(asset), context);
        }
      });
      await t.pumpAndSettle();
      final before = s.state;
      if (overview) {
        await t.tap(find.byKey(const ValueKey('zoom-fit')));
        await t.pumpAndSettle();
      }
      expect(s.state, same(before));
      final boundary = t.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('dense-render')),
      );
      await t.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('${Directory.systemTemp.path}/sail-pro02-$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      expect(t.takeException(), isNull);
    });
  }
}
