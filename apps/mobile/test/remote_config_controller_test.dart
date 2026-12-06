import 'dart:async';

import 'package:backend_contracts/remote_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/remote_config_controller.dart';

import 'daily_missions_integration_test.dart' as daily;
import 'daily_missions_integration_test.dart' show DailyTestClock;
import 'test_store.dart';

Map<String, Object?> snapshot(int revision, {int count = 3}) => {
  'revision': revision,
  'config': {...RemoteConfig.defaultValues, 'dailyCount': count},
};
void main() {
  test(
    'single bounded refresh, monotonic revision and malformed fallback',
    () async {
      var now = DateTime.utc(2026, 12, 5), calls = 0;
      Object? reply = snapshot(2, count: 5);
      final c = RemoteConfigController(
        load: () async {
          calls++;
          return reply;
        },
        clock: () => now,
      );
      addTearDown(c.dispose);
      await c.refresh();
      expect(c.current.dailyCount, 5);
      await c.refresh();
      expect(calls, 1);
      now = now.add(const Duration(seconds: 16));
      reply = snapshot(1);
      await c.refresh(force: true);
      expect(c.current, RemoteConfig.bundled);
      expect(c.unavailable, isTrue);
      now = now.add(const Duration(seconds: 16));
      reply = snapshot(2, count: 6);
      await c.refresh(force: true);
      expect(c.current, RemoteConfig.bundled);
      now = now.add(const Duration(minutes: 5));
      reply = snapshot(3, count: 4);
      await c.refresh();
      expect(c.current.dailyCount, 4);
    },
  );
  test('late completion after disposal is not published', () async {
    final gate = Completer<Object?>(),
        c = RemoteConfigController(load: () => gate.future);
    var notifications = 0;
    c.addListener(() => notifications++);
    final loading = c.refresh();
    c.dispose();
    gate.complete(snapshot(1));
    await loading;
    expect(notifications, 1);
    expect(c.current, RemoteConfig.bundled);
  });
  test('daily policy count applies on next UTC period without replacing current missions', () async {
    final clock = DailyTestClock(),
        app = AppSession(store: TestStore(), dailyClock: clock);
    addTearDown(app.dispose);
    await app.load();
    await app.startGuest();
    await app.refreshDaily();
    final before = app.dailyProgress.toJson();
    app.setRemoteConfig(RemoteConfig.fromJson(snapshot(1, count: 1)));
    await app.refreshDaily();
    expect(app.dailyProgress.toJson(), before);
    clock.value = clock.value.add(const Duration(days: 1));
    await app.refreshDaily();
    expect(app.dailyProgress.missions.length, 1);
    expect(app.dailyProgress.policyVersion, 1);
    app.setRemoteConfig(RemoteConfig.bundled);
    final after = app.dailyProgress.toJson();
    await app.refreshDaily();
    expect(app.dailyProgress.toJson(), after);
  });
  test('in-flight refresh coalesces, timeout falls back, fixed test policy remains fixed', () async {
    final gate = Completer<Object?>();
    var calls = 0;
    final c = RemoteConfigController(
      load: () {
        calls++;
        return gate.future;
      },
    );
    addTearDown(c.dispose);
    final pending = c.refresh();
    await c.refresh(force: true);
    expect(calls, 1);
    gate.completeError(TimeoutException('mock network'));
    await pending;
    expect(c.current, RemoteConfig.bundled);
    expect(c.unavailable, true);
    final clock = DailyTestClock(),
        app = AppSession(
          store: TestStore(),
          dailyClock: clock,
          dailyPolicy: DailyPolicy(count: 4),
        );
    addTearDown(app.dispose);
    await app.load();
    await app.startGuest();
    app.setRemoteConfig(RemoteConfig.fromJson(snapshot(1, count: 1)));
    clock.value = clock.value.add(const Duration(days: 1));
    await app.refreshDaily();
    expect(app.dailyProgress.missions.length, 4);
  });
  test('current missions and earned reward survive next-period remote count changes', () async {
    final clock = DailyTestClock(),
        app = AppSession(store: TestStore(), dailyClock: clock);
    addTearDown(app.dispose);
    await app.load();
    await app.startGuest();
    app.setRemoteConfig(RemoteConfig.fromJson(snapshot(1, count: 12)));
    clock.value = clock.value.add(const Duration(days: 1));
    await app.refreshDaily();
    await daily.win(app);
    final period = app.dailyProgress.period,
        mission = app.dailyProgress.missions.firstWhere(
          (m) => m.template.id == 'journey',
        ),
        claim = app.dailyProgress.missions
            .firstWhere((m) => m.template.id == 'journey')
            .claimId(app.journeyOwnerKey!, app.dailyProgress.period);
    expect(mission.complete, true);
    final before = app.dailyProgress.toJson();
    app.setRemoteConfig(RemoteConfig.fromJson(snapshot(2, count: 1)));
    await app.refreshDaily();
    expect(app.dailyProgress.toJson(), before);
    clock.value = clock.value.add(const Duration(days: 1));
    await app.refreshDaily();
    expect(app.dailyProgress.period, period + 1);
    expect(app.dailyProgress.missions.length, 1);
    expect(app.playerProgression.rewards[claim]!.claimed, false);
    await app.claimPlayerReward(claim);
    final balance = app.playerProgression.wallet.balance;
    await app.claimPlayerReward(claim);
    expect(app.playerProgression.wallet.balance, balance);
  });
}
