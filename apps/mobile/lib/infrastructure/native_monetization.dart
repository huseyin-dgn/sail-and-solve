import 'dart:async';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/store_policy.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../application/rewarded_flow.dart';

bool get nativeCommercePlatform =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// No SDK request or provider initialization happens at construction/startup.
/// Live enablement is deliberately absent from the application configuration.
final class NativeRewardedAdapter {
  NativeRewardedAdapter({
    this.readiness = const MonetizationReadiness(),
    this.testAds = false,
  }) {
    if (testAds && kReleaseMode)
      throw StateError('Test ads forbidden in release');
  }
  final MonetizationReadiness readiness;
  final bool testAds;
  static const androidTestApp = 'ca-app-pub-3940256099942544~3347511713';
  static const androidTestUnit = 'ca-app-pub-3940256099942544/5224354917';
  static const iosTestApp = 'ca-app-pub-3940256099942544~1458002511';
  static const iosTestUnit = 'ca-app-pub-3940256099942544/1712485313';
  bool _busy = false, _disposed = false;
  int _generation = 0;
  RewardedAd? _ad;
  Future<bool> consent({required bool userChosen}) async {
    if (!userChosen ||
        !nativeCommercePlatform ||
        !readiness.productionConfig ||
        (readiness.fixture && !testAds) ||
        (testAds && kReleaseMode))
      return false;
    final done = Completer<bool>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () {
        ConsentForm.loadAndShowConsentFormIfRequired((error) async {
          if (!done.isCompleted)
            done.complete(
              error == null &&
                  await ConsentInformation.instance.canRequestAds(),
            );
        });
      },
      (error) {
        if (!done.isCompleted) done.complete(false);
      },
    );
    return done.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () => false,
    );
  }

  Future<void> privacyOptions() async {
    if (!nativeCommercePlatform || !readiness.productionConfig) return;
    if (await ConsentInformation.instance
            .getPrivacyOptionsRequirementStatus() ==
        PrivacyOptionsRequirementStatus.required) {
      ConsentForm.showPrivacyOptionsForm((_) {});
    }
  }

  Future<void> show({
    required String unit,
    required String nonce,
    required bool ranked,
    required bool Function() ownerValid,
    required void Function() pendingSignal,
    required void Function() pause,
    required void Function() resume,
  }) async {
    final testReady =
        testAds &&
        !kReleaseMode &&
        readiness.fixture &&
        readiness.native &&
        readiness.providerVerified &&
        readiness.accountBinding &&
        readiness.capacity &&
        readiness.consent &&
        readiness.productionConfig;
    final expectedTestUnit = defaultTargetPlatform == TargetPlatform.iOS
        ? iosTestUnit
        : androidTestUnit;
    if (_busy ||
        _disposed ||
        !nativeCommercePlatform ||
        (!testReady &&
            !readiness.allowed(release: kReleaseMode, ranked: ranked)) ||
        ranked ||
        unit.isEmpty ||
        (testAds
            ? unit != expectedTestUnit
            : unit.contains('3940256099942544')) ||
        !ownerValid())
      throw StateError('rewarded_unavailable');
    // Reserve synchronously, before the first SDK await.
    _busy = true;
    final generation = ++_generation, done = Completer<void>();
    var signaled = false;
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    var paused = false;
    try {
      if (!await ConsentInformation.instance.canRequestAds() ||
          _disposed ||
          generation != _generation ||
          !ownerValid()) {
        throw StateError('rewarded_unavailable');
      }
      pause();
      paused = true;
      await MobileAds.instance.initialize();
      if (_disposed || generation != _generation || !ownerValid()) return;
      await RewardedAd.load(
        adUnitId: unit,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) async {
            if (_disposed || generation != _generation || !ownerValid()) {
              ad.dispose();
              finish();
              return;
            }
            _ad = ad;
            try {
              await ad.setServerSideOptions(
                ServerSideVerificationOptions(customData: nonce),
              );
              ad.fullScreenContentCallback = FullScreenContentCallback(
                onAdDismissedFullScreenContent: (_) => finish(),
                onAdFailedToShowFullScreenContent: (_, error) => finish(),
              );
              if (_disposed || generation != _generation || !ownerValid()) {
                finish();
                return;
              }
              await ad.show(
                onUserEarnedReward: (_, reward) {
                  if (!signaled &&
                      !_disposed &&
                      generation == _generation &&
                      ownerValid()) {
                    signaled = true;
                    pendingSignal();
                  }
                },
              );
            } catch (_) {
              finish();
            }
          },
          onAdFailedToLoad: (_) => finish(),
        ),
      );
      await done.future.timeout(const Duration(seconds: 45));
    } finally {
      ++_generation;
      _ad?.dispose();
      _ad = null;
      _busy = false;
      if (paused && !_disposed && ownerValid()) resume();
    }
  }

  void dispose() {
    _disposed = true;
    ++_generation;
    _ad?.dispose();
    _ad = null;
  }
}

abstract interface class PurchasePlatform {
  bool get available;
  Future<List<ProductDetails>> query();
  void listen({
    required bool Function() ownerValid,
    required Future<bool> Function(PurchaseDetails) verifyDurably,
    required void Function(PurchaseStatus) status,
  });
  Future<void> buy(
    ProductDetails product, {
    required String accountBinding,
    required bool durableIntent,
    required bool verifiedAccount,
    required bool ranked,
  });
  Future<void> restore();
  Future<void> dispose();
}

final class NativePurchaseAdapter implements PurchasePlatform {
  NativePurchaseAdapter({this.readiness = const MonetizationReadiness()});
  final MonetizationReadiness readiness;
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  bool _disposed = false, _checkout = false;
  int _epoch = 0;
  PurchaseDelivery? _delivery;
  bool get available =>
      !_disposed &&
      nativeCommercePlatform &&
      readiness.allowed(release: kReleaseMode, ranked: false);
  Future<List<ProductDetails>> query() async {
    if (!available || !await InAppPurchase.instance.isAvailable())
      return const [];
    final result = await InAppPurchase.instance.queryProductDetails({
      'dev.harbor.credit25',
    });
    if (result.error != null || result.notFoundIDs.isNotEmpty) return const [];
    return result.productDetails;
  }

  void listen({
    required bool Function() ownerValid,
    required Future<bool> Function(PurchaseDetails) verifyDurably,
    required void Function(PurchaseStatus) status,
  }) {
    if (!available || _subscription != null) return;
    final epoch = ++_epoch;
    final delivery = PurchaseDelivery(
      valid: () => !_disposed && epoch == _epoch && ownerValid(),
      verifyDurably: verifyDurably,
      finish: InAppPurchase.instance.completePurchase,
      status: status,
    );
    _delivery = delivery;
    _subscription = InAppPurchase.instance.purchaseStream.listen(
      (items) async {
        for (final item in items) {
          await delivery.accept(item);
        }
      },
      onError: (Object _) {
        if (!_disposed && ownerValid()) status(PurchaseStatus.error);
      },
    );
  }

  Future<void> buy(
    ProductDetails product, {
    required String accountBinding,
    required bool durableIntent,
    required bool verifiedAccount,
    required bool ranked,
  }) async {
    if (!available ||
        _checkout ||
        _subscription == null ||
        !verifiedAccount ||
        !durableIntent ||
        ranked ||
        accountBinding.isEmpty ||
        accountBinding.length > 64 ||
        product.id != 'dev.harbor.credit25')
      throw StateError('iap_unavailable');
    if (defaultTargetPlatform == TargetPlatform.android &&
            !RegExp(r'^[a-f0-9]{64}$').hasMatch(accountBinding) ||
        defaultTargetPlatform == TargetPlatform.iOS &&
            !validUuid(accountBinding)) {
      throw StateError('iap_account_binding_unavailable');
    }
    // The runtime remains disabled until native Play obfuscation and Apple UUID
    // appAccountToken association are demonstrated against the real stores.
    _checkout = true;
    try {
      final started = await InAppPurchase.instance.buyConsumable(
        purchaseParam: PurchaseParam(
          productDetails: product,
          applicationUserName: accountBinding,
        ),
        autoConsume: false,
      );
      if (!started) throw StateError('iap_checkout_not_started');
    } finally {
      _checkout = false;
    }
  }

  Future<void> restore() async {
    if (available) await InAppPurchase.instance.restorePurchases();
  }

  Future<void> dispose() async {
    _disposed = true;
    ++_epoch;
    _delivery?.dispose();
    await _subscription?.cancel();
  }
}

/// SDK stream delivery state, separated so pending/cancel/retry/owner fencing can
/// be tested without a device or presenting a platform payment sheet.
final class PurchaseDelivery {
  PurchaseDelivery({
    required this.valid,
    required this.verifyDurably,
    required this.finish,
    required this.status,
  });
  final bool Function() valid;
  final Future<bool> Function(PurchaseDetails) verifyDurably;
  final Future<void> Function(PurchaseDetails) finish;
  final void Function(PurchaseStatus) status;
  final _processing = <String>{}, _completed = <String>{};
  bool _disposed = false;
  Future<void> accept(PurchaseDetails item) async {
    if (_disposed || !valid()) return;
    if (item.status != PurchaseStatus.purchased &&
        item.status != PurchaseStatus.restored) {
      status(item.status);
      return;
    }
    final evidence = item.verificationData.serverVerificationData;
    if (evidence.isEmpty ||
        evidence.length > 8192 ||
        item.productID != 'dev.harbor.credit25') {
      status(PurchaseStatus.error);
      return;
    }
    final key = contentChecksum(evidence);
    if (_completed.contains(key)) {
      status(item.status);
      return;
    }
    if (!_processing.add(key)) return;
    // A native purchased/restored event is not durable server fulfillment.
    status(PurchaseStatus.pending);
    try {
      final committed = await verifyDurably(item);
      if (committed && !_disposed && valid()) {
        if (item.pendingCompletePurchase) await finish(item);
        if (!_disposed && valid()) {
          // Only a memory cache: eviction forces authoritative re-verification.
          if (_completed.length >= 128) _completed.remove(_completed.first);
          _completed.add(key);
          status(item.status);
        }
      }
    } catch (_) {
      if (!_disposed && valid()) status(PurchaseStatus.error);
    } finally {
      _processing.remove(key);
    }
  }

  void dispose() {
    _disposed = true;
  }
}

final class NativeRewardedPresentation implements RewardedPresentation {
  NativeRewardedPresentation({
    required this.adapter,
    required this.unit,
    required this.ownerValid,
  });
  final NativeRewardedAdapter adapter;
  final String unit;
  final bool Function() ownerValid;
  @override
  Future<void> present(String nonce, void Function() onEarnedSignal) =>
      adapter.show(
        unit: unit,
        nonce: nonce,
        ranked: false,
        ownerValid: ownerValid,
        pendingSignal: onEarnedSignal,
        pause: () {},
        resume: () {},
      );
  @override
  void dispose() => adapter.dispose();
}
