import 'package:backend_contracts/backend_contracts.dart';
import 'package:flutter/foundation.dart';

import '../infrastructure/game_api_client.dart';

final class SocialController extends ChangeNotifier {
  SocialController({required this.transport, required this.authorized});
  final RankedTransport transport;
  final bool Function() authorized;
  Map<String, Object?>? data;
  String? error;
  bool busy = false, _disposed = false;
  int _generation = 0;

  void invalidate() {
    if (_disposed) return;
    ++_generation;
    data = null;
    error = null;
    busy = false;
    notifyListeners();
  }

  Future<void> refresh() => _run(null, null);
  Future<void> act(String action, [String? target]) => _run(action, target);

  Future<void> _run(String? action, String? target) async {
    if (_disposed || busy || !authorized()) return;
    if (action == 'send' && (target == null || !validUuid(target))) {
      error = 'social_unavailable';
      notifyListeners();
      return;
    }
    final generation = ++_generation;
    busy = true;
    error = null;
    notifyListeners();
    bool current() => !_disposed && generation == _generation && authorized();
    try {
      final result = await transport.request(
        action == null ? 'GET' : 'POST',
        action == null ? '/v1/social' : '/v1/social/action',
        body: action == null
            ? null
            : {'action': action, if (target != null) 'target': target},
      );
      if (!current()) return;
      if (!_validProjection(result)) {
        throw const OnlineFailure('invalid_response');
      }
      data = result;
    } on OnlineFailure catch (e) {
      if (current()) {
        data = null;
        error = e.code;
      }
    } catch (_) {
      if (current()) {
        data = null;
        error = 'server_unavailable';
      }
    } finally {
      if (!_disposed && generation == _generation) {
        busy = false;
        if (!authorized()) {
          data = null;
          error = null;
        }
        notifyListeners();
      }
    }
  }

  bool _validProjection(Map<String, Object?> result) {
    final enabled = result['enabled'];
    final code = result['inviteCode'];
    final connections = result['connections'];
    final blocks = result['blocked'];
    final board = result['leaderboard'];
    bool uuid(Object? value) => value is String && validUuid(value);
    bool name(Object? value) => value is String && value.length <= 32;
    if (enabled is! bool ||
        (enabled ? !uuid(code) : code != null) ||
        result['policy'] != 'ranked-endless-beta-v1' ||
        connections is! List ||
        connections.length > 50 ||
        blocks is! List ||
        blocks.length > 100 ||
        board is! List ||
        board.length > 51)
      return false;
    if (!enabled &&
        (connections.isNotEmpty || blocks.isNotEmpty || board.isNotEmpty))
      return false;
    return connections.every(
          (row) =>
              row is Map &&
              uuid(row['id']) &&
              uuid(row['peer']) &&
              name(row['name']) &&
              const {'incoming', 'outgoing', 'accepted'}.contains(row['state']),
        ) &&
        blocks.every(
          (row) => row is Map && uuid(row['id']) && name(row['name']),
        ) &&
        board.every(
          (row) =>
              row is Map &&
              name(row['name']) &&
              row['own'] is bool &&
              row['rank'] is int &&
              (row['rank'] as int) > 0 &&
              row['score'] is int &&
              (row['score'] as int) >= 0 &&
              (row['score'] as int) <= 9007199254740991,
        );
  }

  @override
  void dispose() {
    _disposed = true;
    ++_generation;
    super.dispose();
  }
}
