import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/store_policy.dart';
import 'package:flutter/foundation.dart';

import '../infrastructure/game_api_client.dart';
import 'app_session.dart';

final class StoreController extends ChangeNotifier {
  StoreController({
    required this.app,
    required this.transport,
    required this.owner,
    required this.authorized,
  });
  final AppSession app;
  final RankedTransport transport;
  final String owner;
  final bool Function() authorized;
  Map<String, Object?>? wallet;
  Map<String, Object?>? catalog;
  CommercePhase phase = CommercePhase.pending;
  String? error;
  bool _busy = false, _disposed = false;
  bool get busy => _busy;
  Map<String, Object?>? get pending =>
      (app.onlineLocal['storePending'] as Map?)?[owner] is Map
      ? Map<String, Object?>.from(
          (app.onlineLocal['storePending'] as Map)[owner] as Map,
        )
      : null;
  Future<void> _persist(Map<String, Object?>? value, String local, int epoch) =>
      app.updateOnlineLocal(
        (m) {
          final map = Map<String, Object?>.from(
            m['storePending'] as Map? ?? {},
          );
          if (value == null) {
            map.remove(owner);
          } else {
            map[owner] = value;
          }
          return {...m, 'storePending': map};
        },
        localOwner: local,
        epoch: epoch,
      );
  Future<void> refresh() => _run(() async {
    final value = await transport.request('GET', '/v1/store/catalog');
    if (value['version'] != StorePolicy.version ||
        value['currency'] != StorePolicy.currency ||
        value['products'] is! List) {
      throw const OnlineFailure('catalog_unavailable');
    }
    for (final p in value['products'] as List) {
      StorePolicy.validate(Map<String, Object?>.from(p as Map));
    }
    catalog = value;
    wallet = await transport.request('GET', '/v1/store/wallet');
    phase = pending == null ? CommercePhase.finalized : CommercePhase.retry;
  });
  Future<void> purchase() => _run(() async {
    final local = app.journeyOwnerKey!, epoch = app.ownerEpoch;
    final retry = pending != null;
    final record =
        pending ??
        {
          'operation': operationUuid(),
          'product': 'verified-hint',
          'policy': StorePolicy.version,
        };
    await _persist(record, local, epoch);
    void checkOwner() {
      if (_disposed ||
          !authorized() ||
          app.journeyOwnerKey != local ||
          app.ownerEpoch != epoch)
        throw const OnlineFailure('stale_session');
    }

    checkOwner();
    phase = CommercePhase.intent;
    var exists = false;
    if (retry) {
      try {
        final status = await transport.request(
          'GET',
          '/v1/store/status/${record['operation']}',
        );
        if (status['product'] == 'verified-hint' &&
            {'rejected', 'canceled'}.contains(status['state']) &&
            status['receipt'] == null) {
          checkOwner();
          await _persist(null, local, epoch);
          throw const OnlineFailure('purchase_rejected');
        }
        if (status['product'] != 'verified-hint' ||
            !{'pending', 'committed', 'finalized'}.contains(status['state'])) {
          throw const OnlineFailure('purchase_rejected');
        }
        exists = true;
      } on OnlineFailure catch (e) {
        if (e.code != 'intent_unavailable') rethrow;
      }
    }
    checkOwner();
    if (!exists)
      await transport.request('POST', '/v1/store/intents', body: record);
    checkOwner();
    phase = CommercePhase.pending;
    final receipt = await transport.request(
      'POST',
      '/v1/store/purchase',
      body: {'intent': record['operation']},
    );
    checkOwner();
    if (receipt['state'] == 'pending') {
      phase = CommercePhase.pending;
      return;
    }
    if (receipt['state'] != 'committed' ||
        receipt['intent'] != record['operation'] ||
        receipt['entitlement'] != record['operation'] ||
        receipt['policy'] != StorePolicy.version) {
      throw const OnlineFailure('invalid_evidence');
    }
    await _persist(null, local, epoch);
    checkOwner();
    phase = CommercePhase.committed;
    wallet = await transport.request('GET', '/v1/store/wallet');
  });
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) throw StateError('Store operation pending');
    if (_disposed || !authorized())
      throw const OnlineFailure('online_unavailable');
    final local = app.journeyOwnerKey, epoch = app.ownerEpoch;
    _busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
      if (!authorized() ||
          local != app.journeyOwnerKey ||
          epoch != app.ownerEpoch) {
        wallet = null;
        throw const OnlineFailure('stale_session');
      }
    } catch (e) {
      wallet = null;
      error = e is OnlineFailure ? e.code : 'store_retry';
      phase = CommercePhase.retry;
      rethrow;
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
