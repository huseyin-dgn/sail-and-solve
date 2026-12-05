import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/store_policy.dart';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../infrastructure/game_api_client.dart';
import '../infrastructure/native_monetization.dart';
import 'app_session.dart';

/// The client persists only an intent, never a payment token/key. Recovery is
/// explicit and bounded to that intent; the server loads its encrypted journal.
final class PurchaseFlow extends ChangeNotifier {
  PurchaseFlow({
    required this.app,
    required this.owner,
    required this.transport,
    required this.platform,
    required this.authorized,
  });
  final AppSession app;
  final String owner;
  final RankedTransport transport;
  final PurchasePlatform platform;
  final bool Function() authorized;
  CommercePhase phase = CommercePhase.unavailable;
  List<ProductDetails> products = const [];
  bool _disposed = false, _busy = false, _listening = false;
  bool get available => !_disposed && platform.available && authorized();
  Map<String, Object?>? get pending {
    final value = (app.onlineLocal['iapPending'] as Map?)?[owner];
    return value is Map ? Map<String, Object?>.from(value) : null;
  }

  bool _valid(String local, int epoch) =>
      !_disposed &&
      authorized() &&
      app.journeyOwnerKey == local &&
      app.ownerEpoch == epoch;
  void _check(String local, int epoch) {
    if (!_valid(local, epoch)) throw const OnlineFailure('stale_session');
  }

  Future<void> _save(Map<String, Object?>? value, String local, int epoch) =>
      app.updateOnlineLocal(
        (m) {
          final map = Map<String, Object?>.from(m['iapPending'] as Map? ?? {});
          if (value == null) {
            map.remove(owner);
          } else {
            map[owner] = value;
          }
          return {...m, 'iapPending': map};
        },
        localOwner: local,
        epoch: epoch,
      );

  Future<void> connect() async {
    if (!available || _listening) return;
    final local = app.journeyOwnerKey!, epoch = app.ownerEpoch;
    _listening = true;
    platform.listen(
      ownerValid: () => _valid(local, epoch),
      verifyDurably: _verify,
      status: (status) {
        if (!_valid(local, epoch)) return;
        phase = switch (status) {
          PurchaseStatus.purchased ||
          PurchaseStatus.restored => CommercePhase.finalized,
          PurchaseStatus.canceled => CommercePhase.canceled,
          PurchaseStatus.error => CommercePhase.retry,
          _ => CommercePhase.pending,
        };
        notifyListeners();
      },
    );
    final found = await platform.query();
    _check(local, epoch);
    products = found.where((p) => p.id == 'dev.harbor.credit25').toList();
    notifyListeners();
  }

  Future<void> buy({required bool ranked}) async {
    if (!available || ranked || _busy || !_listening || products.length != 1) {
      throw const OnlineFailure('iap_unavailable');
    }
    _busy = true;
    final local = app.journeyOwnerKey!, epoch = app.ownerEpoch;
    try {
      if (pending != null) {
        await recover(); // Never launch another sheet for unresolved payment.
        return;
      }
      var record = <String, Object?>{'operation': operationUuid()};
      await _save(record, local, epoch);
      _check(local, epoch);
      record = {
        ...record,
        ...await transport.request(
          'POST',
          '/v1/iap/intents',
          body: {'operation': record['operation']},
        ),
      };
      _check(local, epoch);
      if (record['intent'] is! String ||
          record['sku'] != products.single.id ||
          record['accountBinding'] != contentChecksum('play-owner/$owner')) {
        throw const OnlineFailure('invalid_evidence');
      }
      await _save(record, local, epoch);
      _check(local, epoch);
      phase = CommercePhase.pending;
      notifyListeners();
      await platform.buy(
        products.single,
        accountBinding: record['accountBinding'] as String,
        durableIntent: true,
        verifiedAccount: authorized(),
        ranked: ranked,
      );
      _check(local, epoch);
    } finally {
      _busy = false;
    }
  }

  Future<bool> _verify(PurchaseDetails item) async {
    final record = pending, local = app.journeyOwnerKey, epoch = app.ownerEpoch;
    if (!available ||
        local == null ||
        record?['intent'] is! String ||
        item.productID != record!['sku'] ||
        item.verificationData.serverVerificationData.isEmpty)
      return false;
    final value = await transport.request(
      'POST',
      '/v1/iap/verify',
      body: {
        'intent': record['intent'],
        'token': item.verificationData.serverVerificationData,
      },
    );
    _check(local, epoch);
    // A durable grant with failed provider finalization is still pending here.
    if (value['state'] != 'finalized' || value['receipt'] == null) return false;
    // Keep the durable intent through SDK finish failures. Explicit recovery
    // clears it only after an authoritative finalized status is observed.
    return true;
  }

  Future<void> recover() async {
    if (!available) throw const OnlineFailure('iap_unavailable');
    final record = pending,
        local = app.journeyOwnerKey!,
        epoch = app.ownerEpoch;
    if (record == null) return;
    var id = record['intent'];
    if (id == null) {
      final issued = await transport.request(
        'POST',
        '/v1/iap/intents',
        body: {'operation': record['operation']},
      );
      _check(local, epoch);
      await _save({...record, ...issued}, local, epoch);
      id = issued['intent'];
    }
    if (id is! String) throw const OnlineFailure('invalid_evidence');
    // One status + at most one recovery request per explicit user action.
    var value = await transport.request('GET', '/v1/iap/status/$id');
    _check(local, epoch);
    if (value['state'] == 'pending' || value['state'] == 'committed') {
      value = await transport.request(
        'POST',
        '/v1/iap/recover',
        body: {'intent': id},
      );
      _check(local, epoch);
    }
    final state = value['state'];
    if ({'finalized', 'canceled', 'rejected', 'reversed'}.contains(state)) {
      if (state == 'finalized' && value['receipt'] == null) {
        throw const OnlineFailure('invalid_evidence');
      }
      await _save(null, local, epoch);
      _check(local, epoch);
    }
    phase = switch (state) {
      'finalized' => CommercePhase.finalized,
      'canceled' => CommercePhase.canceled,
      'reversed' => CommercePhase.reversed,
      'rejected' => CommercePhase.rejected,
      'review' => CommercePhase.review,
      _ => CommercePhase.pending,
    };
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    platform.dispose();
    super.dispose();
  }
}
