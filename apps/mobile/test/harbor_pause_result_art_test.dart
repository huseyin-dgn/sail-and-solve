// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/widgets/endless_result_art.dart';
import 'package:mobile/presentation/widgets/harbor_pause_art.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

void _viewport(WidgetTester t, Size size) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

Widget _app(Widget child, {required bool tr, required double scale}) =>
    MaterialApp(
      locale: Locale(tr ? 'tr' : 'en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, content) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: content!,
      ),
      home: child,
    );

Future<void> _tap(WidgetTester t, String id) async {
  final f = find.byKey(ValueKey(id));
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  for (final (size, scale, tr) in [
    (const Size(320, 568), 2.0, true),
    (const Size(393, 852), 1.0, true),
    (const Size(800, 360), 1.0, false),
  ]) {
    testWidgets('ART-13 pause scroll and callbacks $size/$scale', (t) async {
      _viewport(t, size);
      final calls = <String>[];
      await t.pumpWidget(
        _app(
          Scaffold(
            body: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: HarborPauseArt(
                  tr: tr,
                  exitLabel: tr ? 'BÖLÜMDEN ÇIK' : 'LEAVE LEVEL',
                  onResume: () => calls.add('resume'),
                  onRestart: () => calls.add('restart'),
                  onSettings: () => calls.add('settings'),
                  onHelp: () => calls.add('help'),
                  onExit: () => calls.add('exit'),
                ),
              ),
            ),
          ),
          tr: tr,
          scale: scale,
        ),
      );
      await t.pumpAndSettle();
      for (final key in [
        'dense-resume',
        'dense-restart',
        'art13-settings',
        'art13-help',
        'dense-menu',
      ]) {
        await _tap(t, key);
      }
      expect(calls, ['resume', 'restart', 'settings', 'help', 'exit']);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('ART-14 small large-text result never fabricates a settlement', (
    t,
  ) async {
    _viewport(t, const Size(320, 568));
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final c = EndlessController(
      app: app,
      configuration: EndlessDevelopment.configuration(
        assistance: EndlessDevelopment.assistance(),
      ),
      sessionId: EntityId('art14-render'),
      clock: proof.FakeClock(),
      autoTick: false,
    );
    addTearDown(c.dispose);
    var menu = 0, continued = 0;
    await t.pumpWidget(
      _app(
        EndlessResultArt(
          tr: true,
          state: c.harbor.state,
          settlement: null,
          onMenu: () => menu++,
          onContinue: () => continued++,
        ),
        tr: true,
        scale: 2,
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('art14-no-rewards')), findsOneWidget);
    expect(find.byKey(const ValueKey('art14-currency')), findsNothing);
    expect(find.byKey(const ValueKey('art14-xp')), findsNothing);
    expect(
      t.widget<Text>(find.byKey(const ValueKey('endless-player-score'))).data,
      '—',
    );
    expect(
      t.widget<Text>(find.byKey(const ValueKey('art14-record'))).data,
      '—',
    );
    await _tap(t, 'endless-result-close');
    await _tap(t, 'art14-main-menu');
    expect(continued, 1);
    expect(menu, 1);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
