import 'dart:async';
import 'dart:convert';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/cloud_sync.dart';

import 'daily_missions_integration_test.dart' as daily;
import 'test_store.dart';

const uid = 'aaaaaaaa-aaaa-4aaa-aaaa-aaaaaaaaaaaa';

class MemoryCloud implements CloudProvider {
  Completer<CloudEnvelope?>? fetchGate;
  CloudEnvelope? value;
  final Map<String, Map<String, Object?>> operations = {};
  final List<String> sent = [];
  bool timeoutAfterCommit = false;
  @override
  Future<CloudEnvelope?> fetch() => fetchGate?.future ?? Future.value(value);
  @override
  Future<Map<String, Object?>> upload({
    required int parent,
    required String operation,
    required String payload,
    required String checksum,
  }) async {
    sent.add(operation);
    if (operations.containsKey(operation)) return operations[operation]!;
    if ((value?.revision ?? 0) != parent)
      throw const SyncFailure(SyncPhase.conflict);
    value = CloudEnvelope(
      owner: uid,
      payload: payload,
      revision: parent + 1,
      checksum: checksum,
      serverTime: DateTime.utc(2026, 12, 4),
    );
    final result = {...value!.toJson()}..remove('payload');
    operations[operation] = result;
    if (timeoutAfterCommit) {
      timeoutAfterCommit = false;
      throw const SyncFailure(SyncPhase.offline);
    }
    return result;
  }
}

void main() {
  Future<AppSession> app(TestStore store) async {
    final a = await daily.dailyApp(store, daily.DailyTestClock());
    await a.refreshDaily();
    return a;
  }

  test(
    'local-first upload, unchanged revision dedup and durable timeout retry',
    () async {
      final store = TestStore(), a = await app(TestStore());
      addTearDown(a.dispose);
      await a.bindAccount(uid);
      final remote = MemoryCloud()..timeoutAfterCommit = true;
      final sync = CloudSync(
        app: a,
        provider: remote,
        owner: uid,
        authorized: () => true,
      );
      addTearDown(sync.dispose);
      await sync.sync();
      expect(sync.phase, SyncPhase.offline);
      expect(remote.sent.length, 1);
      await sync.sync();
      expect(sync.phase, SyncPhase.synced);
      expect(remote.sent[0], remote.sent[1]);
      await sync.sync();
      expect(remote.sent.length, 2);
      expect(store.writes, 0);
    },
  );
  test(
    'failed local pending save performs no network upload and preserves player',
    () async {
      final store = TestStore(), a = await app(store);
      addTearDown(a.dispose);
      await a.bindAccount(uid);
      final remote = MemoryCloud(),
          sync = CloudSync(
            app: a,
            provider: remote,
            owner: uid,
            authorized: () => true,
          );
      addTearDown(sync.dispose);
      final before = store.value;
      store.failWrite = true;
      await sync.sync();
      expect(remote.sent, isEmpty);
      expect(store.value, before);
      expect(sync.phase, SyncPhase.failure);
      store.failWrite = false;
      await sync.sync();
      expect(sync.phase, SyncPhase.synced);
    },
  );
  test(
    'two genuine device snapshots conflict without currency or receipt merging',
    () async {
      final s1 = TestStore(), a = await app(s1);
      addTearDown(a.dispose);
      await a.bindAccount(uid);
      final s2 = TestStore()..value = s1.value, b = await app(s2);
      addTearDown(b.dispose);
      final remote = MemoryCloud(),
          one = CloudSync(
            app: a,
            provider: remote,
            owner: uid,
            authorized: () => true,
          ),
          two = CloudSync(
            app: b,
            provider: remote,
            owner: uid,
            authorized: () => true,
          );
      addTearDown(one.dispose);
      addTearDown(two.dispose);
      await one.sync();
      await daily.win(b);
      final local = b.personalSnapshot();
      await two.sync();
      expect(two.phase, SyncPhase.conflict);
      expect(b.personalSnapshot(), local);
      await two.sync(chooseLocal: true);
      expect(two.phase, SyncPhase.synced);
      expect(remote.value!.revision, 2);
      await one
          .sync(); // unchanged local revision is deliberately not uploaded.
      expect(remote.value!.revision, 2);
      await one.restore(confirmed: true);
      expect(a.playerProgression.xp, b.playerProgression.xp);
      expect(
        a.playerProgression.wallet.toJson(),
        b.playerProgression.wallet.toJson(),
      );
    },
  );
  test('explicit restore preserves device audio and revokes old active owner epochs', () async {
    final a = await app(TestStore());
    addTearDown(a.dispose);
    await a.bindAccount(uid);
    await a.updatePreferences(
      (p) => p.copyWith(music: false, masterMute: true),
    );
    final remote = MemoryCloud(),
        sync = CloudSync(
          app: a,
          provider: remote,
          owner: uid,
          authorized: () => true,
        );
    addTearDown(sync.dispose);
    await sync.sync();
    final epoch = a.ownerEpoch;
    await expectLater(sync.restore(confirmed: false), throwsStateError);
    await sync.restore(confirmed: true);
    expect(a.ownerEpoch, greaterThan(epoch));
    expect(a.preferences.music, isFalse);
    expect(a.preferences.masterMute, isTrue);
  });
  test(
    'corrupt, foreign and incompatible cloud payloads fail closed',
    () async {
      final a = await app(TestStore());
      addTearDown(a.dispose);
      final payload = CloudEnvelope.encodeSnapshot(uid, a.personalSnapshot());
      expect(
        () => CloudEnvelope(
          owner: uid,
          payload: payload,
          revision: 1,
          checksum: 'bad',
          serverTime: DateTime.utc(2026),
        ),
        throwsArgumentError,
      );
      final altered = jsonDecode(payload) as Map;
      altered['schema'] = 99;
      final wrong = jsonEncode(altered);
      expect(
        () => CloudEnvelope(
          owner: uid,
          payload: wrong,
          revision: 1,
          checksum: contentChecksum(wrong),
          serverTime: DateTime.utc(2026),
        ),
        throwsArgumentError,
      );
      final snapshot = a.personalSnapshot()..['endless'] = {'schema': 999};
      final bad = CloudEnvelope.encodeSnapshot(uid, snapshot),
          before = a.personalSnapshot();
      await expectLater(
        a.restorePrivateSnapshot(
          CloudEnvelope(
            owner: uid,
            payload: bad,
            revision: 1,
            checksum: contentChecksum(bad),
            serverTime: DateTime.utc(2026),
          ),
          confirmed: true,
          authOwner: uid,
          epoch: a.ownerEpoch,
        ),
        throwsA(anything),
      );
      expect(a.personalSnapshot(), before);
    },
  );
  test(
    'offline daily high-water survives selecting an older personal backup',
    () async {
      final store = TestStore(),
          clock = daily.DailyTestClock(),
          a = await daily.dailyApp(store, clock);
      addTearDown(a.dispose);
      await a.refreshDaily();
      final old = CloudEnvelope.encodeSnapshot(uid, a.personalSnapshot());
      clock.value = clock.value.add(const Duration(days: 3));
      await a.refreshDaily();
      final high = a.dailyProgress.period;
      await a.restorePrivateSnapshot(
        CloudEnvelope(
          owner: uid,
          payload: old,
          revision: 1,
          checksum: contentChecksum(old),
          serverTime: DateTime.utc(2026),
        ),
        confirmed: true,
        authOwner: uid,
        epoch: a.ownerEpoch,
      );
      expect(a.dailyProgress.period, high);
      expect(a.dailyProgress.missions, isEmpty);
    },
  );
  test(
    'late cloud restore is rejected after an authentication epoch change',
    () async {
      final a = await app(TestStore());
      addTearDown(a.dispose);
      await a.bindAccount(uid);
      final payload = CloudEnvelope.encodeSnapshot(uid, a.personalSnapshot());
      final gate = Completer<CloudEnvelope?>(),
          remote = MemoryCloud()..fetchGate = gate;
      var generation = 1;
      final sync = CloudSync(
        app: a,
        provider: remote,
        owner: uid,
        authorized: () => true,
        authEpoch: () => generation,
      );
      addTearDown(sync.dispose);
      final pending = sync.restore(confirmed: true),
          rejected = expectLater(pending, throwsStateError);
      generation++;
      await a.updateName('New local session');
      final before = a.personalSnapshot();
      gate.complete(
        CloudEnvelope(
          owner: uid,
          payload: payload,
          revision: 1,
          checksum: contentChecksum(payload),
          serverTime: DateTime.utc(2026),
        ),
      );
      await rejected;
      expect(a.personalSnapshot(), before);
    },
  );
}
