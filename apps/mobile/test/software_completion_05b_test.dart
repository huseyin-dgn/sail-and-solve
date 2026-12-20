import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/screens/endless_screens.dart';

import 'endless_widget_test.dart' as ui;
import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

class _GatedStore extends TestStore {
  Completer<void>? gate;
  @override
  Future<void> write(String data) async {
    await gate?.future;
    await super.write(data);
  }
}

void main() {
  test(
    'pause exit retries a failed snapshot without changing rewards',
    () async {
      final store = TestStore();
      final app = await proof.owner(store);
      addTearDown(app.dispose);
      final c = EndlessController(
        app: app,
        configuration: EndlessDevelopment.configuration(),
        sessionId: EntityId('exit-retry'),
        autoTick: false,
      );
      addTearDown(c.dispose);
      await c.save();
      final previous = store.value;
      final player = app.playerProgression.toJson();
      store.failWrite = true;
      await c.pauseAndSave();
      expect(c.saveStatus, EndlessSaveStatus.failed);
      expect(store.value, previous);
      store.failWrite = false;
      await c.pauseAndSave();
      expect(c.currentVersionSaved, isTrue);
      expect(c.harbor.state.runtime.ended, isFalse);
      expect(app.playerProgression.toJson(), player);
      final reopened = await proof.owner(store);
      addTearDown(reopened.dispose);
      final resumed = EndlessController(
        app: reopened,
        configuration: c.configuration,
        sessionId: EntityId('exit-retry-reload'),
        resume: true,
        autoTick: false,
      );
      addTearDown(resumed.dispose);
      expect(resumed.harbor.state.status, GameSessionStatus.paused);
      expect(resumed.harbor.state.runtime.ended, isFalse);
      expect(reopened.playerProgression.toJson(), player);
    },
  );

  test('two exit requests await the same pending pause write', () async {
    final store = _GatedStore();
    final app = await proof.owner(store);
    addTearDown(app.dispose);
    final c = EndlessController(
      app: app,
      configuration: EndlessDevelopment.configuration(),
      sessionId: EntityId('exit-double'),
      autoTick: false,
    );
    addTearDown(c.dispose);
    final writes = store.writes;
    store.gate = Completer<void>();
    final first = c.pauseAndSave();
    final second = c.pauseAndSave();
    await Future<void>.delayed(Duration.zero);
    expect(c.harbor.state.status, GameSessionStatus.paused);
    expect(c.saveStatus, EndlessSaveStatus.saving);
    expect(store.writes, writes);
    store.gate!.complete();
    await Future.wait([first, second]);
    expect(c.currentVersionSaved, isTrue);
    expect(store.writes, writes + 1);
    await c.pauseAndSave();
    expect(store.writes, writes + 1);
  });

  test(
    'disposing before the asynchronous exit resumes does not write',
    () async {
      final store = TestStore();
      final app = await proof.owner(store);
      addTearDown(app.dispose);
      final c = EndlessController(
        app: app,
        configuration: EndlessDevelopment.configuration(),
        sessionId: EntityId('exit-disposed'),
        autoTick: false,
      );
      final writes = store.writes;
      final leaving = c.pauseAndSave();
      c.dispose();
      await leaving;
      expect(store.writes, writes);
      expect(c.saveStatus, EndlessSaveStatus.idle);
    },
  );

  testWidgets('menu exit itself recovers after a failed pause save', (t) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final store = TestStore();
    final app = await proof.owner(store);
    addTearDown(app.dispose);
    await ui.mount(t, app);
    await ui.tap(t, 'endless-new');
    final c = t
        .widget<EndlessPlayScreen>(find.byType(EndlessPlayScreen))
        .controller;
    final player = app.playerProgression.toJson();
    store.failWrite = true;
    await ui.tap(t, 'dense-pause');
    await ui.tap(t, 'dense-menu');
    expect(c.saveStatus, EndlessSaveStatus.failed);
    expect(find.byType(DenseHarborScreen), findsOneWidget);
    store.failWrite = false;
    expect(
      find.byKey(const ValueKey('dense-menu')).hitTestable(),
      findsOneWidget,
    );
    await ui.tap(t, 'dense-menu');
    expect(find.byType(DenseHarborScreen), findsNothing);
    expect(find.byKey(const ValueKey('endless-continue')), findsOneWidget);
    expect(app.playerProgression.toJson(), player);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
