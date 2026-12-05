import 'dart:async';

import 'package:backend_contracts/store_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:mobile/application/rewarded_flow.dart';
import 'package:mobile/infrastructure/game_api_client.dart';
import 'package:mobile/infrastructure/native_monetization.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

PurchaseDetails item(PurchaseStatus status) => PurchaseDetails(
  productID: 'dev.harbor.credit25',
  verificationData: PurchaseVerificationData(
    localVerificationData: '',
    serverVerificationData: 'fixture-token',
    source: 'fixture',
  ),
  transactionDate: null,
  status: status,
)..pendingCompletePurchase = true;
void main() {
  test('IAP pending/canceled/error never verify or complete; durable grant precedes finish, restore and duplicate are exact', () async {
    var verifies = 0, finishes = 0, committed = false;
    final d = PurchaseDelivery(
      valid: () => true,
      verifyDurably: (_) async {
        verifies++;
        committed = true;
        return true;
      },
      finish: (_) async {
        expect(committed, true);
        finishes++;
      },
      status: (s) {
        if (s == PurchaseStatus.purchased || s == PurchaseStatus.restored) {
          expect(committed && finishes > 0, true);
        }
      },
    );
    for (final s in [
      PurchaseStatus.pending,
      PurchaseStatus.canceled,
      PurchaseStatus.error,
    ])
      await d.accept(item(s));
    expect(verifies, 0);
    expect(finishes, 0);
    await Future.wait([
      d.accept(item(PurchaseStatus.purchased)),
      d.accept(item(PurchaseStatus.purchased)),
    ]);
    await d.accept(item(PurchaseStatus.restored));
    expect(verifies, 1);
    expect(finishes, 1);
    d.dispose();
  });
  test('IAP verification/finish failure remains retryable, stale account cannot finalize a paid result', () async {
    var finishes = 0, attempts = 0, fail = true, valid = true;
    final d = PurchaseDelivery(
      valid: () => valid,
      verifyDurably: (_) async {
        attempts++;
        return true;
      },
      finish: (_) async {
        finishes++;
        if (fail) throw StateError('ack lost');
      },
      status: (_) {},
    );
    await d.accept(item(PurchaseStatus.purchased));
    fail = false;
    await d.accept(item(PurchaseStatus.restored));
    expect(attempts, 2);
    expect(finishes, 2);
    final gate = Completer<bool>(),
        stale = PurchaseDelivery(
          valid: () => valid,
          verifyDurably: (_) => gate.future,
          finish: (_) async => failTest('stale completion'),
          status: (_) {},
        );
    final pending = stale.accept(item(PurchaseStatus.purchased));
    valid = false;
    gate.complete(true);
    await pending;
    d.dispose();
    stale.dispose();
  });
  test('rewarded explicit opt-in/consent/ranked gates, duplicate SDK callback is pending only; server proof controls grant', () async {
    final app = await proof.owner(TestStore()),
        transport = _AdTransport(),
        presentation = _AdPresentation();
    addTearDown(app.dispose);
    var paused = 0, resumed = 0;
    final flow = RewardedFlow(
      app: app,
      owner: 'a',
      transport: transport,
      presentation: presentation,
      authorized: () => true,
      pause: () => paused++,
      resume: () => resumed++,
    );
    addTearDown(flow.dispose);
    for (final condition in [
      (false, true, false),
      (true, false, false),
      (true, true, true),
    ])
      await expectLater(
        flow.show(
          optedIn: condition.$1,
          consentReady: condition.$2,
          ranked: condition.$3,
        ),
        throwsStateError,
      );
    expect(transport.starts, 0);
    await flow.show(optedIn: true, consentReady: true, ranked: false);
    expect(flow.phase, CommercePhase.pending);
    expect(app.playerProgression.wallet.balance, 0);
    expect(paused, 1);
    expect(resumed, 1);
    await flow.show(optedIn: true, consentReady: true, ranked: false);
    expect(transport.starts, 1);
    expect(paused, 1);
    transport.verified = true;
    await flow.refresh();
    expect(flow.phase, CommercePhase.committed);
    expect(flow.pending, isNull);
    expect(app.playerProgression.wallet.balance, 0);
  });
  test('rewarded no-fill/timeout and late account callbacks preserve durable pending, no local grant or second ad', () async {
    final app = await proof.owner(TestStore()),
        transport = _AdTransport(),
        presentation = _AdPresentation();
    addTearDown(app.dispose);
    var authorized = true;
    presentation.gate = Completer<void>();
    final flow = RewardedFlow(
      app: app,
      owner: 'a',
      transport: transport,
      presentation: presentation,
      authorized: () => authorized,
      pause: () {},
      resume: () {},
      timeout: const Duration(milliseconds: 20),
    );
    addTearDown(flow.dispose);
    final work = flow.show(optedIn: true, consentReady: true, ranked: false),
        rejected = expectLater(work, throwsA(isA<TimeoutException>()));
    await Future<void>.delayed(Duration.zero);
    await expectLater(
      flow.show(optedIn: true, consentReady: true, ranked: false),
      throwsStateError,
    );
    await rejected;
    expect(flow.pending, isNotNull);
    expect(flow.phase, CommercePhase.retry);
    await flow.show(optedIn: true, consentReady: true, ranked: false);
    expect(transport.starts, 1);
    authorized = false;
    presentation.signal?.call();
    expect(app.playerProgression.wallet.balance, 0);
    expect(transport.starts, 1);
  });
}

Never failTest(String message) => throw TestFailure(message);

final class _AdTransport implements RankedTransport {
  bool verified = false;
  int starts = 0;
  @override
  Future<Map<String, Object?>> request(
    String method,
    String path, {
    Map<String, Object?>? body,
  }) async {
    if (method == 'POST') {
      starts++;
      return {'intent': 'fixture-intent', 'nonce': 'fixture-nonce'};
    }
    return {'state': verified ? 'committed' : 'pending'};
  }
}

final class _AdPresentation implements RewardedPresentation {
  Completer<void>? gate;
  void Function()? signal;
  @override
  Future<void> present(String nonce, void Function() onEarnedSignal) async {
    signal = onEarnedSignal;
    onEarnedSignal();
    onEarnedSignal();
    await gate?.future;
  }

  @override
  void dispose() {}
}
