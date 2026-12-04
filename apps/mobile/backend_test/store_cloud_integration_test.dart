import 'dart:convert';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:http/http.dart' as http;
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
  test('real API + ledger + Core consumption; earlier cloud backup cannot recreate server money or entitlement', () async {
    final f = LocalFixture();
    addTearDown(f.close);
    final u = await f.createUser('store-cloud');
    f.users.remove(u.id);
    final auth = SupabaseClient(f.url, f.key);
    addTearDown(auth.dispose);
    await auth.auth.signInWithPassword(email: u.email, password: u.password);
    Future<Map<String, Object?>> api(
      String path,
      Map<String, Object?>? body,
    ) async {
      final r =
          http.Request(
              body == null ? 'GET' : 'POST',
              Uri.parse('http://127.0.0.1:8088$path'),
            )
            ..headers.addAll({
              'Authorization': 'Bearer ${u.access}',
              'Content-Type': 'application/json',
            });
      if (body != null) r.body = jsonEncode(body);
      final response = await http.Response.fromStream(await f.client.send(r));
      if (response.statusCode != 200)
        throw StateError('API rejected ${response.statusCode}');
      return Map<String, Object?>.from(jsonDecode(response.body) as Map);
    }

    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final j = JourneyController(
      app: app,
      campaign: proof.campaign,
      levelId: proof.first,
      autoTick: false,
    );
    await proof.winFirst(j);
    j.dispose();
    expect(app.playerProgression.wallet.balance, 90);
    await auth.rpc(
      'bind_local_profile',
      params: {'p_local_profile': app.profile!.id},
    );
    await app.bindAccount(u.id);
    final configuration = EndlessDevelopment.configuration(
          assistance: EndlessDevelopment.assistance(paidHintLimit: 3),
        ),
        c = EndlessController(
          app: app,
          configuration: configuration,
          sessionId: EntityId('store-e2e'),
          autoTick: false,
        );
    addTearDown(c.dispose);
    await c.save();
    final cloud = CloudSync(
      app: app,
      provider: SupabaseCloud(auth),
      owner: u.id,
      authorized: () => true,
    );
    await cloud.sync();
    expect(cloud.phase, SyncPhase.synced);
    cloud.dispose();
    // Explicit isolated trusted test seed; no client amount or grant endpoint.
    final seed = await f.adminRpc('service_econ_intent', {
      'p_owner': u.id,
      'p_operation': operationUuid(),
      'p_product': 'dev-credit-pack',
      'p_policy': 1,
      'p_provider': true,
    }) as Map;
    await f.adminRpc('service_econ_provider_grant', {
      'p_owner': u.id,
      'p_intent': seed['intent'],
      'p_nonce': seed['nonce'],
      'p_provider': 'play-test',
      'p_identity': contentChecksum(operationUuid()),
    });
    final operation = operationUuid();
    await api('/v1/store/intents', {
      'operation': operation,
      'product': 'verified-hint',
      'policy': 1,
    });
    final bought = await api('/v1/store/purchase', {'intent': operation});
    expect(bought['balance'], 20);
    await c.purchaseVerified(
      authOwner: u.id,
      entitlement: operation,
      authorized: () => true,
      consume: (body) async {
        final private = CloudEnvelope.encodeSnapshot(
          u.id,
          app.personalSnapshot(),
        );
        expect(private, isNot(contains('hintPending')));
        expect(private, isNot(contains(operation)));
        return api('/v1/store/consume', body);
      },
    );
    expect(c.harbor.state.runtime.paidHints, 1);
    expect(app.playerProgression.wallet.balance, 90);
    final b = await proof.owner(TestStore());
    addTearDown(b.dispose);
    final restore = CloudSync(
      app: b,
      provider: SupabaseCloud(auth),
      owner: u.id,
      authorized: () => true,
    );
    addTearDown(restore.dispose);
    await restore.restore(confirmed: true);
    expect(b.playerProgression.wallet.balance, 90);
    expect((await api('/v1/store/wallet', null))['balance'], 20);
    final view = await api('/v1/store/wallet', null);
    expect((view['entitlements'] as List).single['status'], 'consumed');
    await expectLater(
      api('/v1/store/consume', {
        'entitlement': operation,
        'operation': operationUuid(),
        'target': 'second-device',
        'revision': 0,
        'fingerprint': contentChecksum('restored'),
        'mode': 'personal-endless',
      }),
      throwsStateError,
    );
    expect((await api('/v1/store/wallet', null))['balance'], 20);
  });
}
