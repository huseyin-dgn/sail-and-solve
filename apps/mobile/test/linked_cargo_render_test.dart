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
import 'package:mobile/development/linked_cargo_level.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'future_move_mobile_test.dart' show finish;

void main() {
  for (final (name, size) in [
    ('phone', const Size(393, 852)),
    ('tablet', const Size(768, 1024)),
  ]) {
    testWidgets(
      'Render linked $name with common pending clock and connections',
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
        final level = LinkedCargoDevelopmentLevel.build();
        final session = HarborSession(configuration: level.configuration);
        addTearDown(session.dispose);
        for (final i in [0, 3]) {
          final id = DenseArenaExamples.cargoId(ArenaExample.medium, 1, i);
          finish(
            session,
            session.move(
              session.select(id)!,
              CargoDestination.ship(EntityId('red-a')),
            ),
          );
        }
        final group = level.configuration.linkedCargo!.group(
          EntityId('linked-blue'),
        )!;
        final selection = session.select(group.memberIds.first)!;
        finish(
          session,
          session.moveGroup(
            selection,
            selection.linkedGroup!.distributions.single,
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
              key: const ValueKey('gc12-render'),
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
          find.byKey(const ValueKey('gc12-render')),
        );
        await t.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('${Directory.systemTemp.path}/sail-gc12-$name.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
        expect(session.state, same(before));
        expect(session.state.futureMoves.pending.single.members, hasLength(2));
        expect(t.takeException(), isNull);
      },
    );
  }
}
