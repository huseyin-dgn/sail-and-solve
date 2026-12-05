import 'dart:convert';

import 'package:game_server/provider_verification.dart';
import 'package:game_server/supabase_gateway.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  const sku = 'dev.harbor.credit25';
  const owner = 'fixture-account-binding';
  var state = 'PENDING';
  var account = owner;
  var refunded = 1;
  late GooglePlayVerifier verifier;
  setUp(() {
    state = 'PENDING';
    account = owner;
    refunded = 1;
    verifier = GooglePlayVerifier(
      client: MockClient((request) async {
        expect(request.url.host, 'androidpublisher.googleapis.com');
        return http.Response(
          jsonEncode({
            'purchaseStateContext': {'purchaseState': state},
            'obfuscatedExternalAccountId': account,
            'testPurchaseContext': {'fopType': 'TEST'},
            'productLineItem': [
              {
                'productId': sku,
                'productOfferDetails': {
                  'quantity': 1,
                  'refundableQuantity': refunded,
                  'consumptionState': 'CONSUMPTION_STATE_YET_TO_BE_CONSUMED',
                },
              },
            ],
          }),
          200,
        );
      }),
      accessToken: () async => 'fixture-only',
      packageName: 'dev.sail.fixture',
      testEnvironment: true,
    );
  });
  tearDown(() => verifier.client.close());
  Future<PlayEvidence> verify() =>
      verifier.verify(token: 'fixture-token', sku: sku, accountBinding: owner);
  Matcher failure(String code) =>
      throwsA(isA<ApiFailure>().having((e) => e.code, 'code', code));

  test(
    'pending and cancellation require verified account association',
    () async {
      account = 'another-account';
      await expectLater(verify(), failure('invalid_evidence'));
      state = 'CANCELLED';
      await expectLater(verify(), failure('invalid_evidence'));
      account = owner;
      await expectLater(verify(), failure('provider_canceled'));
      state = 'PENDING';
      await expectLater(verify(), failure('provider_pending'));
    },
  );

  test('single-unit full refund cannot be fulfilled again', () async {
    state = 'PURCHASED';
    expect((await verify()).alreadyConsumed, false);
    refunded = 0;
    await expectLater(verify(), failure('provider_canceled'));
    refunded = 2;
    await expectLater(verify(), failure('invalid_evidence'));
  });
}
