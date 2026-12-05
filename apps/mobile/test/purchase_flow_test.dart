import 'dart:async';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/store_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:mobile/application/purchase_flow.dart';
import 'package:mobile/infrastructure/game_api_client.dart';
import 'package:mobile/infrastructure/native_monetization.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

final class _Platform implements PurchasePlatform {
  @override
  bool available = true;
  int sheets = 0, disposed = 0;
  late Future<bool> Function(PurchaseDetails) verify;
  late bool Function() ownerValid;
  void Function()? onBuy;
  @override
  Future<List<ProductDetails>> query() async => [
    ProductDetails(
      id: 'dev.harbor.credit25',
      title: 'Development',
      description: '',
      price: 'localized price',
      rawPrice: 1,
      currencyCode: 'TEST',
    ),
  ];
  @override
  void listen({
    required bool Function() ownerValid,
    required Future<bool> Function(PurchaseDetails) verifyDurably,
    required void Function(PurchaseStatus) status,
  }) {
    this.ownerValid = ownerValid;
    verify = verifyDurably;
  }

  @override
  Future<void> buy(
    ProductDetails product, {
    required String accountBinding,
    required bool durableIntent,
    required bool verifiedAccount,
    required bool ranked,
  }) async {
    expect(durableIntent && verifiedAccount && !ranked, true);
    expect(accountBinding, contentChecksum('play-owner/account-a'));
    sheets++;
    onBuy?.call();
  }

  @override
  Future<void> restore() async {}
  @override
  Future<void> dispose() async {
    disposed++;
  }
}

final class _Transport implements RankedTransport {
  final calls = <String>[];
  String state = 'committed';
  Completer<Map<String, Object?>>? verification;
  @override
  Future<Map<String, Object?>> request(
    String method,
    String path, {
    Map<String, Object?>? body,
  }) async {
    calls.add(path);
    if (path.endsWith('/intents'))
      return {
        'intent': body!['operation'],
        'sku': 'dev.harbor.credit25',
        'accountBinding': contentChecksum('play-owner/account-a'),
      };
    if (path.endsWith('/verify'))
      return verification?.future ??
          {
            'state': state,
            if (state == 'finalized') 'receipt': {'durable': true},
          };
    if (path.contains('/status/'))
      return {
        'state': state,
        if (state == 'finalized') 'receipt': {'durable': true},
      };
    if (path.endsWith('/recover'))
      return {
        'state': 'finalized',
        'receipt': {'durable': true},
      };
    throw StateError('Unexpected request');
  }
}

PurchaseDetails _item() => PurchaseDetails(
  productID: 'dev.harbor.credit25',
  verificationData: PurchaseVerificationData(
    localVerificationData: '',
    serverVerificationData: 'fixture-not-real-token',
    source: 'fixture',
  ),
  transactionDate: null,
  status: PurchaseStatus.purchased,
);
void main() {
  test('native sheet follows durable owner-bound intent; SDK evidence needs finalized receipt, no personal credit', () async {
    final app = await proof.owner(TestStore()),
        platform = _Platform(),
        transport = _Transport();
    addTearDown(app.dispose);
    final flow = PurchaseFlow(
      app: app,
      owner: 'account-a',
      transport: transport,
      platform: platform,
      authorized: () => true,
    );
    addTearDown(flow.dispose);
    final personal = app.playerProgression.toJson();
    await flow.connect();
    platform.onBuy = () {
      expect(flow.pending?['intent'], isNotNull);
    };
    await expectLater(flow.buy(ranked: true), throwsA(isA<OnlineFailure>()));
    expect(platform.sheets, 0);
    await flow.buy(ranked: false);
    expect(platform.sheets, 1);
    expect(flow.phase, CommercePhase.pending);
    expect(await platform.verify(_item()), false);
    expect(flow.pending, isNotNull);
    transport.state = 'finalized';
    expect(await platform.verify(_item()), true);
    // SDK finish may still fail; retain exact intent for explicit recovery.
    expect(flow.pending, isNotNull);
    expect(app.playerProgression.toJson(), personal);
    expect(flow.pending.toString(), isNot(contains('fixture-not-real-token')));
  });
  test('reconstructed flow recovers one exact pending intent without a second sheet or periodic polling', () async {
    final app = await proof.owner(TestStore()), transport = _Transport();
    addTearDown(app.dispose);
    final first = PurchaseFlow(
      app: app,
      owner: 'account-a',
      transport: transport,
      platform: _Platform(),
      authorized: () => true,
    );
    await first.connect();
    await first.buy(ranked: false);
    final id = first.pending!['intent'];
    first.dispose();
    final platform = _Platform(),
        next = PurchaseFlow(
          app: app,
          owner: 'account-a',
          transport: transport,
          platform: platform,
          authorized: () => true,
        );
    addTearDown(next.dispose);
    await next.connect();
    transport.calls.clear();
    await next.buy(ranked: false);
    expect(platform.sheets, 0);
    expect(next.pending, isNull);
    expect(next.phase, CommercePhase.finalized);
    expect(transport.calls, ['/v1/iap/status/$id', '/v1/iap/recover']);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(transport.calls.length, 2);
  });
  test('late purchase verification cannot acknowledge across auth or local owner changes', () async {
    final app = await proof.owner(TestStore()),
        platform = _Platform(),
        transport = _Transport();
    addTearDown(app.dispose);
    var authorized = true;
    final flow = PurchaseFlow(
      app: app,
      owner: 'account-a',
      transport: transport,
      platform: platform,
      authorized: () => authorized,
    );
    addTearDown(flow.dispose);
    await flow.connect();
    await flow.buy(ranked: false);
    transport.verification = Completer<Map<String, Object?>>();
    final verification = platform.verify(_item());
    authorized = false;
    transport.verification!.complete({
      'state': 'finalized',
      'receipt': {'durable': true},
    });
    await expectLater(verification, throwsA(isA<OnlineFailure>()));
    expect(flow.pending, isNotNull);
    expect(platform.ownerValid(), false);
  });
}
