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
import 'package:mobile/development/consequence_level.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'consequence_mobile_test.dart' show cargo, openBlue;
import 'future_move_mobile_test.dart' show finish;

void main() {
  for (final (name, size) in [
    ('phone', const Size(393, 852)),
    ('tablet', const Size(768, 1024)),
  ]) {
    testWidgets(
      'Render Consequence $name with real holding cargo and reservation',
      (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final fonts = Platform.environment['PROTOTYPE_FONT_DIR'];
        if (fonts != null)
          await t.runAsync(() async {
            final text = FontLoader('Roboto');
            for (final name in [
              'roboto-regular.ttf',
              'roboto-bold.ttf',
              'roboto-black.ttf',
            ]) {
              text.addFont(
                File('$fonts/$name').readAsBytes().then(ByteData.sublistView),
              );
            }
            await text.load();
            final icons = FontLoader('MaterialIcons')
              ..addFont(
                File('$fonts/materialicons-regular.otf')
                    .readAsBytes()
                    .then(ByteData.sublistView),
              );
            await icons.load();
          });
        final level = ConsequenceDevelopmentLevel.build();
        final session = HarborSession(configuration: level.configuration);
        addTearDown(session.dispose);
        openBlue(session);
        final blue = cargo(0, 1);
        finish(
          session,
          session.move(
            session.select(blue)!,
            CargoDestination.areaTransfer(
              pointId: EntityId('bridge'),
              targetAreaId: EntityId('area-b'),
            ),
          ),
        );
        session.setInteractionArea(EntityId('area-b'));
        finish(
          session,
          session.move(
            session.select(blue)!,
            CargoDestination.ship(EntityId('blue-a')),
          ),
        );
        await t.pumpWidget(
          MaterialApp(
            theme: AppTheme.light.copyWith(
              textTheme: AppTheme.light.textTheme.apply(fontFamily: 'Roboto'),
            ),
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RepaintBoundary(
              key: const ValueKey('gc11-render'),
              child: DenseHarborScreen(level: level, session: session),
            ),
          ),
        );
        await t.pumpAndSettle();
        final context = t.element(find.byType(DenseHarborScreen));
        await t.runAsync(() async {
          final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
          for (final asset in manifest.listAssets().where(
            (a) => a.startsWith('assets/art/game_'),
          )) {
            await precacheImage(AssetImage(asset), context);
          }
        });
        await t.pumpAndSettle();
        final before = session.state;
        final boundary = t.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('gc11-render')),
        );
        await t.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('${Directory.systemTemp.path}/sail-gc11-$name.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
        expect(session.state, same(before));
        expect(session.view.consequence.heldCargo.single.cargo.id, blue);
        expect(session.state.futureMoves.pending.single.cargoId, blue);
        expect(t.takeException(), isNull);
      },
    );
  }
}
