import 'dart:async';
import 'dart:convert';

import 'package:backend_contracts/store_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/application/online_account.dart';
import 'package:mobile/application/store_controller.dart';
import 'package:mobile/infrastructure/game_api_client.dart';
import 'package:mobile/infrastructure/native_monetization.dart';
import 'package:mobile/infrastructure/supabase_account.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

EndlessController run(AppSession app) => EndlessController(
  app: app,
  configuration: EndlessDevelopment.configuration(
    assistance: EndlessDevelopment.assistance(paidHintLimit: 3),
  ),
  sessionId: EntityId('store-core'),
  autoTick: false,
);
Map<String, Object?> receipt(Map<String, Object?> b) => {
  ...b,
  'state': 'committed',
};
Future<void> linkedBaseline(AppSession app, String owner) async {
  await app.bindAccount(owner);
  await app.updateOnlineLocal(
    (m) => {
      ...m,
      'sync': {
        ...(m['sync'] as Map? ?? {}),
        '$owner/${app.profile!.id}': {'revision': 1},
      },
    },
    localOwner: app.journeyOwnerKey!,
    epoch: app.ownerEpoch,
  );
}

void main() {
  test('terminal unpaid intent clears only its durable pending record without retrying a purchase', () async {
    final app = await proof.owner(TestStore()),
        transport = _Transport()..fail = true;
    addTearDown(app.dispose);
    final controller = StoreController(
      app: app,
      transport: transport,
      owner: 'a',
      authorized: () => true,
    );
    addTearDown(controller.dispose);
    await expectLater(controller.purchase(), throwsA(isA<OnlineFailure>()));
    expect(controller.pending, isNotNull);
    transport.status = 'rejected';
    await expectLater(controller.purchase(), throwsA(isA<OnlineFailure>()));
    expect(controller.pending, isNull);
    expect(transport.purchases, 1);
    expect(transport.operations.length, 1);
    expect(app.playerProgression.wallet.balance, 0);
  });
  test('pending and mismatched server responses never finalize or clear the intent', () async {
    final app = await proof.owner(TestStore()),
        transport = _Transport()..purchaseState = 'pending';
    addTearDown(app.dispose);
    final c = StoreController(
      app: app,
      transport: transport,
      owner: 'a',
      authorized: () => true,
    );
    addTearDown(c.dispose);
    await c.purchase();
    final operation = c.pending!['operation'];
    expect(c.phase, CommercePhase.pending);
    transport.purchaseState = 'committed';
    transport.badReceipt = true;
    await expectLater(c.purchase(), throwsA(isA<OnlineFailure>()));
    expect(c.pending!['operation'], operation);
    expect(c.phase, CommercePhase.retry);
    transport.badReceipt = false;
    await c.purchase();
    expect(c.phase, CommercePhase.committed);
    expect(c.pending, isNull);
    expect(transport.operations.toSet(), {operation});
    expect(app.playerProgression.wallet.balance, 0);
  });
  test('actual Core server hint is prepared before authorization, keeps offline wallet/free rights, no ranked reward', () async {
    final store = TestStore(), app = await proof.owner(store), c = run(app);
    addTearDown(c.dispose);
    addTearDown(app.dispose);
    await linkedBaseline(app, 'account-a');
    final money = app.playerProgression.toJson(),
        free = const AssistanceQueries()
            .snapshot(c.harbor.state)
            .firstWhere((v) => v.kind == AssistanceKind.hint)
            .remaining;
    var requests = 0;
    await c.purchaseVerified(
      authOwner: 'account-a',
      entitlement: 'entitlement-a',
      authorized: () => true,
      consume: (body) async {
        requests++;
        expect(app.pendingVerifiedHint('account-a'), isNotNull);
        expect(c.harbor.state.runtime.paidHints, 0);
        expect(c.harbor.canInteract, false);
        return receipt(body);
      },
    );
    expect(requests, 1);
    expect(c.harbor.state.runtime.paidHints, 1);
    expect(c.harbor.state.runtime.hint, isNotNull);
    expect(
      const AssistanceQueries()
          .snapshot(c.harbor.state)
          .firstWhere((v) => v.kind == AssistanceKind.hint)
          .remaining,
      free,
    );
    expect(app.playerProgression.toJson(), money);
    expect(app.pendingVerifiedHint('account-a'), isNull);
  });
  test('server ack loss/crash preserves exact operation; explicit retry restores prepared run once without local debit', () async {
    final store = TestStore(), app = await proof.owner(store), c = run(app);
    addTearDown(c.dispose);
    addTearDown(app.dispose);
    await linkedBaseline(app, 'account-a');
    Map<String, Object?>? request;
    await expectLater(
      c.purchaseVerified(
        authOwner: 'account-a',
        entitlement: 'entitlement-a',
        authorized: () => true,
        consume: (body) async {
          request = body;
          throw TimeoutException('ack lost');
        },
      ),
      throwsA(isA<TimeoutException>()),
    );
    expect(c.harbor.state.runtime.paidHints, 0);
    expect(app.pendingVerifiedHint('account-a'), isNotNull);
    final restored = await proof.owner(store);
    addTearDown(restored.dispose);
    await restored.endGuest();
    await expectLater(
      restored.recoverVerifiedHint(
        authOwner: 'account-a',
        confirmed: true,
        authorized: () => true,
        consume: (b) async => receipt(b),
      ),
      throwsStateError,
    );
    await restored.startGuest();
    await restored.recoverVerifiedHint(
      authOwner: 'account-a',
      confirmed: true,
      authorized: () => true,
      consume: (body) async {
        expect(body, request);
        return receipt(body);
      },
    );
    final result = EndlessJournal.restore(
      restored.endlessSnapshot,
      configuration: c.configuration,
      owner: restored.journeyOwnerKey!,
      resumedSessionId: EntityId('recovered'),
    );
    expect(result.state.runtime.paidHints, 1);
    expect(restored.playerProgression.wallet.balance, 0);
    expect(restored.pendingVerifiedHint('account-a'), isNull);
    await expectLater(
      restored.recoverVerifiedHint(
        authOwner: 'account-a',
        confirmed: true,
        authorized: () => true,
        consume: (body) async => receipt(body),
      ),
      throwsStateError,
    );
  });
  test('local pending failure prevents network and post-grant save failure remains recoverable; stale owner rejected', () async {
    final store = TestStore(), app = await proof.owner(store), c = run(app);
    addTearDown(c.dispose);
    addTearDown(app.dispose);
    await linkedBaseline(app, 'a');
    var requests = 0;
    store.failWrite = true;
    await expectLater(
      c.purchaseVerified(
        authOwner: 'a',
        entitlement: 'e',
        authorized: () => true,
        consume: (b) async {
          requests++;
          return receipt(b);
        },
      ),
      throwsStateError,
    );
    expect(requests, 0);
    expect(c.harbor.state.runtime.paidHints, 0);
    store.failWrite = false;
    await expectLater(
      c.purchaseVerified(
        authOwner: 'a',
        entitlement: 'e',
        authorized: () => true,
        consume: (b) async {
          store.failWrite = true;
          return receipt(b);
        },
      ),
      throwsStateError,
    );
    store.failWrite = false;
    expect(app.pendingVerifiedHint('a'), isNotNull);
    expect(c.harbor.state.runtime.paidHints, 0);
    await expectLater(
      app.recoverVerifiedHint(
        authOwner: 'b',
        confirmed: true,
        authorized: () => true,
        consume: (b) async => receipt(b),
      ),
      throwsStateError,
    );
    await expectLater(
      app.recoverVerifiedHint(
        authOwner: 'a',
        confirmed: true,
        authorized: () => false,
        consume: (b) async => receipt(b),
      ),
      throwsStateError,
    );
    await expectLater(app.bindAccount('other-account'), throwsStateError);
    await expectLater(app.clearAll(), throwsStateError);
    await expectLater(app.resetProfile(), throwsStateError);
    expect(app.pendingVerifiedHint('a'), isNotNull);
    final other = await proof.owner(TestStore()), otherRun = run(other);
    addTearDown(otherRun.dispose);
    addTearDown(other.dispose);
    await other.bindAccount('other-account');
    await expectLater(
      otherRun.purchaseVerified(
        authOwner: 'a',
        entitlement: 'new-right',
        authorized: () => true,
        consume: (b) async {
          requests++;
          return receipt(b);
        },
      ),
      throwsStateError,
    );
    expect(requests, 0);
    expect(app.playerProgression.wallet.balance, 0);
  });
  test('late server response after account loss never applies, double tap cannot start a second debit', () async {
    final store = TestStore(), app = await proof.owner(store), c = run(app);
    addTearDown(c.dispose);
    addTearDown(app.dispose);
    await linkedBaseline(app, 'a');
    var authorized = true;
    final gate = Completer<Map<String, Object?>>();
    final pending = c.purchaseVerified(
      authOwner: 'a',
      entitlement: 'e',
      authorized: () => authorized,
      consume: (b) => gate.future,
    );
    final rejected = expectLater(pending, throwsStateError);
    await Future<void>.delayed(Duration.zero);
    await expectLater(
      c.purchaseVerified(
        authOwner: 'a',
        entitlement: 'e',
        authorized: () => true,
        consume: (b) async => receipt(b),
      ),
      throwsStateError,
    );
    authorized = false;
    gate.complete(
      receipt(
        Map<String, Object?>.from(
          app.pendingVerifiedHint('a')!['request'] as Map,
        ),
      ),
    );
    await rejected;
    expect(c.harbor.state.runtime.paidHints, 0);
    expect(app.pendingVerifiedHint('a'), isNotNull);
    await expectLater(
      c.purchaseVerified(
        authOwner: 'different-auth-owner',
        entitlement: 'other-right',
        authorized: () => true,
        consume: (b) async => receipt(b),
      ),
      throwsStateError,
    );
  });
  test('durable purchase retry uses same intent, rejects local write failure and stale transport callback', () async {
    final store = TestStore(),
        app = await proof.owner(store),
        transport = _Transport();
    addTearDown(app.dispose);
    final c = StoreController(
      app: app,
      transport: transport,
      owner: 'a',
      authorized: () => true,
    );
    addTearDown(c.dispose);
    store.failWrite = true;
    await expectLater(c.purchase(), throwsStateError);
    expect(transport.operations, isEmpty);
    store.failWrite = false;
    transport.fail = true;
    await expectLater(c.purchase(), throwsA(isA<OnlineFailure>()));
    expect(c.pending, isNotNull);
    final previous = c.pending!;
    await app.updateOnlineLocal(
      (m) => {
        ...m,
        'storePending': {
          ...(m['storePending'] as Map),
          'a': {...previous, 'policy': 999},
        },
      },
      localOwner: app.journeyOwnerKey!,
      epoch: app.ownerEpoch,
    );
    transport.fail = false;
    await c.purchase();
    expect(transport.operations.toSet().length, 1);
    expect(c.pending, isNull);
    expect(c.phase, CommercePhase.committed);
    expect(app.playerProgression.wallet.balance, 0);
    var allowed = true;
    final switched = _Transport()..afterIntent = () => allowed = false;
    final old = StoreController(
      app: app,
      transport: switched,
      owner: 'old-owner',
      authorized: () => allowed,
    );
    addTearDown(old.dispose);
    await expectLater(old.purchase(), throwsA(isA<OnlineFailure>()));
    expect(switched.purchases, 0);
    final closingTransport = _Transport();
    late StoreController closing;
    closing = StoreController(
      app: app,
      transport: closingTransport,
      owner: 'closing-owner',
      authorized: () => true,
    );
    closingTransport.afterIntent = closing.dispose;
    await expectLater(closing.purchase(), throwsA(isA<OnlineFailure>()));
    expect(closingTransport.purchases, 0);
  });
  test('native platform/production defaults refuse ads, IAP and test-provider release regardless of UI signals', () async {
    final ads = NativeRewardedAdapter(), iap = NativePurchaseAdapter();
    expect(iap.available, false);
    expect(await iap.query(), isEmpty);
    await expectLater(
      ads.show(
        unit: 'live-unit',
        nonce: 'nonce',
        ranked: false,
        ownerValid: () => true,
        pendingSignal: () => fail('must not earn'),
        pause: () => fail('must not pause'),
        resume: () => fail('must not resume'),
      ),
      throwsStateError,
    );
    expect(await ads.consent(userChosen: false), false);
    ads.dispose();
    await iap.dispose();
    const fixture = MonetizationReadiness(
      native: true,
      providerVerified: true,
      accountBinding: true,
      capacity: true,
      consent: true,
      productionConfig: true,
      fixture: true,
    );
    expect(fixture.allowed(release: true, ranked: false), false);
  });
  test('API refuses an SDK principal different from displayed identity before any financial request', () async {
    const id = 'aaaaaaaa-aaaa-4aaa-aaaa-aaaaaaaaaaaa';
    final user = {
      'id': id,
      'aud': 'authenticated',
      'role': 'authenticated',
      'created_at': '2026-12-04T00:00:00Z',
      'email_confirmed_at': '2026-12-04T00:00:00Z',
      'app_metadata': {},
      'user_metadata': {},
      'identities': [],
      'is_anonymous': false,
    };
    final claims = base64Url.encode(
      utf8.encode(
        jsonEncode({
          'sub': id,
          'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
        }),
      ),
    );
    final sdk = SupabaseClient(
      'http://127.0.0.1:54321',
      'fixture',
      httpClient: MockClient(
        (r) async => http.Response(
          jsonEncode(
            r.url.path.endsWith('/token')
                ? {
                    'access_token': 'e30.$claims.signature',
                    'refresh_token': 'fixture',
                    'token_type': 'bearer',
                    'expires_in': 3600,
                    'user': user,
                  }
                : user,
          ),
          200,
        ),
      ),
    );
    addTearDown(sdk.dispose);
    await sdk.auth.setSession('fixture');
    final account = SupabaseAccount(sdk);
    addTearDown(account.dispose);
    await Future<void>.delayed(Duration.zero);
    await account.refreshIdentity();
    account.identity = const AccountIdentity(
      'bbbbbbbb-bbbb-4bbb-bbbb-bbbbbbbbbbbb',
      anonymous: false,
      confirmed: true,
    );
    account.phase = AccountPhase.authenticated;
    var requests = 0;
    final api = GameApiClient(
      account,
      url: 'http://127.0.0.1:8088',
      client: MockClient((r) async {
        requests++;
        return http.Response('{}', 200);
      }),
    );
    addTearDown(api.close);
    await expectLater(
      api.request('POST', '/v1/store/purchase', body: {'intent': 'fixture'}),
      throwsA(
        isA<OnlineFailure>().having((e) => e.code, 'code', 'stale_session'),
      ),
    );
    expect(requests, 0);
  });
}

final class _Transport implements RankedTransport {
  String status = 'committed', purchaseState = 'committed';
  bool badReceipt = false;
  Object? lastOperation;
  bool fail = false;
  final operations = <Object?>[];
  void Function()? afterIntent;
  int purchases = 0;
  @override
  Future<Map<String, Object?>> request(
    String method,
    String path, {
    Map<String, Object?>? body,
  }) async {
    if (path.contains('/status/'))
      return {'product': 'verified-hint', 'state': status};
    if (path.endsWith('intents')) {
      operations.add(body!['operation']);
      lastOperation = body['operation'];
      afterIntent?.call();
      return {'intent': body['operation']};
    }
    if (path.endsWith('purchase')) purchases++;
    if (path.endsWith('purchase') && fail) throw const OnlineFailure('timeout');
    return {
      'state': purchaseState,
      'balance': 0,
      'intent': badReceipt ? 'other' : lastOperation,
      'entitlement': lastOperation,
      'policy': StorePolicy.version,
    };
  }
}
