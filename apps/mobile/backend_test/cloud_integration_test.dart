import 'dart:convert';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/cloud_sync.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/infrastructure/supabase_cloud.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../game_server/test/local_fixture.dart';
import '../test/journey_progress_test.dart' as proof;
import '../test/test_store.dart';

void main() {
  test('real two-device Journey/daily/wallet/compacted Endless backup restore and conflict', () async {
    final fixture = LocalFixture();
    addTearDown(fixture.close);
    final user = await fixture.createUser('mobile-cloud');
    final client = SupabaseClient(fixture.url, fixture.key);
    addTearDown(client.dispose);
    await client.auth.signInWithPassword(
      email: user.email,
      password: user.password,
    );
    final storeA = TestStore(), a = await proof.owner(storeA);
    addTearDown(a.dispose);
    final first = JourneyController(
      app: a,
      campaign: proof.campaign,
      levelId: proof.first,
      autoTick: false,
    );
    await proof.winFirst(first);
    first.dispose();
    expect(a.playerProgression.xp, 95);
    expect(a.playerProgression.wallet.balance, 90);
    await client.rpc(
      'bind_local_profile',
      params: {'p_local_profile': a.profile!.id},
    );
    await a.bindAccount(user.id);
    final clock = proof.FakeClock(),
        configuration = EndlessDevelopment.configuration(
          assistance: EndlessDevelopment.assistance(paidHintLimit: 3),
        );
    final endless = EndlessController(
      app: a,
      configuration: configuration,
      sessionId: EntityId('cloud-run'),
      clock: clock,
      autoTick: false,
    );
    addTearDown(endless.dispose);
    for (var i = 0; i < 6; i++) {
      final hint = const AssistanceQueries().hint(endless.harbor.state)!;
      proof.apply(
        endless.harbor,
        endless.harbor.move(
          endless.harbor.select(hint.cargoId!)!,
          hint.destination!,
        ),
      );
    }
    for (var i = 0; i < 151; i++) {
      clock.now++;
      endless.harbor.pulseTime();
    }
    expect(endless.journal.compactionCount, greaterThan(0));
    endless.harbor.pause();
    await endless.pendingSave;
    final one = CloudSync(
      app: a,
      provider: SupabaseCloud(client),
      owner: user.id,
      authorized: () => true,
    );
    addTearDown(one.dispose);
    await one.sync();
    expect(one.phase, SyncPhase.synced);
    final b = await proof.owner(TestStore());
    addTearDown(b.dispose);
    await b.updatePreferences((p) => p.copyWith(music: false));
    final two = CloudSync(
      app: b,
      provider: SupabaseCloud(client),
      owner: user.id,
      authorized: () => true,
    );
    addTearDown(two.dispose);
    await two.restore(confirmed: true);
    expect(b.profile!.id, a.profile!.id);
    expect(b.playerProgression.toJson(), a.playerProgression.toJson());
    expect(b.dailyProgress.toJson(), a.dailyProgress.toJson());
    expect(b.preferences.music, isFalse);
    final resumed = EndlessController(
      app: b,
      configuration: configuration,
      sessionId: EntityId('cloud-resumed'),
      resume: true,
      autoTick: false,
    );
    addTearDown(resumed.dispose);
    expect(EndlessStatistics(resumed.harbor.state).physicalShipped, 6);
    expect(resumed.journal.compactionCount, endless.journal.compactionCount);
    final pending = a.playerProgression.rewards.values.firstWhere(
      (r) => !r.claimed,
    );
    await a.claimPlayerReward(pending.claimId);
    await one.sync();
    expect(one.phase, SyncPhase.synced);
    await b.updateName('Other device');
    final local = b.personalSnapshot();
    await two.sync();
    expect(two.phase, SyncPhase.conflict);
    expect(b.personalSnapshot(), local);
    await two.restore(confirmed: true);
    expect(
      b.playerProgression.wallet.balance,
      a.playerProgression.wallet.balance,
    );
    final before = b.playerProgression.wallet.balance;
    await b.claimPlayerReward(pending.claimId);
    expect(b.playerProgression.wallet.balance, before);
    final payload = CloudEnvelope.encodeSnapshot(user.id, a.personalSnapshot());
    // Size evidence from real gameplay, not a synthetic zero-value profile.
    // ignore: avoid_print
    print(
      'Real private snapshot bytes: ${utf8.encode(payload).length}; compactions: ${endless.journal.compactionCount}',
    );
  });
}
