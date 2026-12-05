import 'dart:async';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/store_policy.dart';
import 'package:flutter/foundation.dart';

import '../infrastructure/game_api_client.dart';
import 'app_session.dart';

abstract interface class RewardedPresentation {
  Future<void> present(String nonce, void Function() onEarnedSignal);
  void dispose();
}

/// Client callbacks are signals only. The only grant authority is persisted
/// provider proof in the server ledger. No periodic polling or local rewards.
final class RewardedFlow extends ChangeNotifier {
  RewardedFlow({
    required this.app,
    required this.owner,
    required this.transport,
    required this.presentation,
    required this.authorized,
    required this.pause,
    required this.resume,
    this.timeout = const Duration(seconds: 45),
  });
  final AppSession app;
  final String owner;
  final RankedTransport transport;
  final RewardedPresentation presentation;
  final bool Function() authorized;
  final void Function() pause, resume;
  final Duration timeout;
  CommercePhase phase = CommercePhase.unavailable;
  bool _busy = false, _disposed = false;
  int _generation = 0;
  Map<String, Object?>? get pending {
    final raw = (app.onlineLocal['adPending'] as Map?)?[owner];
    return raw is Map ? Map<String, Object?>.from(raw) : null;
  }

  Future<void> _save(Map<String, Object?>? value, String local, int epoch) =>
      app.updateOnlineLocal(
        (m) {
          final map = Map<String, Object?>.from(m['adPending'] as Map? ?? {});
          if (value == null) {
            map.remove(owner);
          } else {
            map[owner] = value;
          }
          return {...m, 'adPending': map};
        },
        localOwner: local,
        epoch: epoch,
      );
  Future<void> show({
    required bool optedIn,
    required bool consentReady,
    required bool ranked,
  }) async {
    if (_busy ||
        _disposed ||
        !optedIn ||
        !consentReady ||
        ranked ||
        app.journeyOwnerKey == null ||
        !authorized())
      throw StateError('rewarded_unavailable');
    _busy = true;
    final generation = ++_generation,
        local = app.journeyOwnerKey!,
        epoch = app.ownerEpoch;
    bool valid() =>
        !_disposed &&
        generation == _generation &&
        authorized() &&
        local == app.journeyOwnerKey &&
        epoch == app.ownerEpoch;
    try {
      var intent = pending;
      if (intent?['intent'] != null) {
        await _refresh();
        if (!valid()) throw StateError('Stale rewarded owner');
        // Never present an already issued nonce again, including legacy
        // records. A callback may still arrive after dismissal or a crash.
        // Only a subsequent explicit action can start a new resolved intent.
        return;
      }
      if (intent == null) {
        intent = {'operation': operationUuid()};
        await _save(intent, local, epoch);
      }
      if (!valid()) throw StateError('Stale rewarded owner');
      final issued = await transport.request(
        'POST',
        '/v1/ads/intents',
        body: {'operation': intent['operation']},
      );
      if (!valid()) throw StateError('Stale rewarded owner');
      intent = {...intent, ...issued};
      if (issued['intent'] is! String || issued['nonce'] is! String) {
        throw StateError('Invalid rewarded intent');
      }
      // Persist the issued nonce before attempting SDK presentation.
      intent = {...intent, 'presentationStarted': true};
      await _save(intent, local, epoch);
      if (!valid()) throw StateError('Stale rewarded owner');
      phase = CommercePhase.pending;
      notifyListeners();
      pause();
      try {
        await presentation
            .present(intent['nonce'] as String, () {
              if (valid()) {
                phase = CommercePhase.pending;
                notifyListeners();
              }
            })
            .timeout(timeout);
      } finally {
        if (valid()) resume();
      }
      if (!valid()) throw StateError('Stale rewarded owner');
      await _refresh();
    } catch (_) {
      if (valid()) {
        phase = CommercePhase.retry;
        notifyListeners();
      }
      rethrow;
    } finally {
      ++_generation; // Fence callbacks from the completed presentation.
      _busy = false;
    }
  }

  Future<void> refresh() async {
    if (_busy || _disposed || !authorized()) return;
    _busy = true;
    try {
      await _refresh();
    } finally {
      _busy = false;
    }
  }

  Future<void> _refresh() async {
    final record = pending;
    if (record == null ||
        record['intent'] is! String ||
        !authorized() ||
        _disposed ||
        app.journeyOwnerKey == null)
      return;
    final generation = _generation,
        local = app.journeyOwnerKey!,
        epoch = app.ownerEpoch;
    final value = await transport.request(
      'GET',
      '/v1/ads/status/${record['intent']}',
    );
    if (_disposed ||
        generation != _generation ||
        !authorized() ||
        local != app.journeyOwnerKey ||
        epoch != app.ownerEpoch)
      throw StateError('Stale rewarded owner');
    final state = value['state'];
    if (state == 'committed' ||
        state == 'finalized' ||
        state == 'canceled' ||
        state == 'rejected' ||
        state == 'reversed') {
      await _save(null, local, epoch);
      if (_disposed ||
          generation != _generation ||
          !authorized() ||
          local != app.journeyOwnerKey ||
          epoch != app.ownerEpoch)
        return;
      phase = switch (state) {
        'canceled' => CommercePhase.canceled,
        'rejected' => CommercePhase.rejected,
        'reversed' => CommercePhase.reversed,
        _ => CommercePhase.committed,
      };
    } else {
      phase = state == 'review' ? CommercePhase.review : CommercePhase.pending;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_generation;
    presentation.dispose();
    super.dispose();
  }
}
