import 'dart:io';
import 'dart:ui' as ui;

// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/harbor_prototype_screen.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'foundation_test.dart' show start, tapText;

void main() {
  for (final size in [
    const Size(320, 568),
    const Size(360, 800),
    const Size(393, 852),
    const Size(430, 932),
    const Size(768, 1024),
    const Size(852, 393),
  ]) {
    testWidgets('Registration remains editable above the keyboard at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
      tester.platformDispatcher.textScaleFactorTestValue = size.width == 320
          ? 2
          : 1.5;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester);
      await tapText(tester, 'Hesap oluştur');
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pumpAndSettle();
      final field = find.byType(TextFormField).last;
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.showKeyboard(field);
      await tester.enterText(field, 'prototype-confirmation');
      await tester.pumpAndSettle();
      expect(tester.testTextInput.hasAnyClients, isTrue);
      final rect = tester.getRect(field);
      expect(
        rect.overlaps(Rect.fromLTWH(0, 24, size.width, size.height - 240 - 40)),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  }
  for (final (name, size) in [
    ('phone', const Size(393, 852)),
    ('desktop', const Size(1160, 1000)),
  ]) {
    testWidgets('Render playable $name preview for visual inspection', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      // Optional local SDK fonts make QA captures readable; no font asset or
      // dependency is added to the app, and normal tests remain portable.
      final fontDir = Platform.environment['PROTOTYPE_FONT_DIR'];
      if (fontDir != null) {
        await tester.runAsync(() async {
          final roboto = FontLoader('Roboto');
          for (final name in [
            'roboto-regular.ttf',
            'roboto-bold.ttf',
            'roboto-black.ttf',
          ]) {
            roboto.addFont(
              File('$fontDir/$name')
                  .readAsBytes()
                  .then((b) => ByteData.sublistView(b)),
            );
          }
          await roboto.load();
          // Some Material test defaults explicitly request Ahem. Use the same
          // real font for that test-only family in optional human QA captures.
          final testDefault = FontLoader('Ahem')
            ..addFont(
              File('$fontDir/roboto-regular.ttf')
                  .readAsBytes()
                  .then((b) => ByteData.sublistView(b)),
            );
          await testDefault.load();
          final icons = FontLoader('MaterialIcons')
            ..addFont(
              File('$fontDir/materialicons-regular.otf')
                  .readAsBytes()
                  .then((b) => ByteData.sublistView(b)),
            );
          await icons.load();
        });
      }
      final session = HarborSession();
      addTearDown(session.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light.copyWith(
            textTheme: AppTheme.light.textTheme.apply(fontFamily: 'Roboto'),
          ),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RepaintBoundary(
            key: const ValueKey('preview-render'),
            child: HarborPrototypeScreen(session: session, classic: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('preview-render')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('${Directory.systemTemp.path}/sail-pro01-$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      expect(tester.takeException(), isNull);
    });
  }
}
