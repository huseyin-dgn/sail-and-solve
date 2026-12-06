import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/remote_config.dart';
import 'package:flutter/foundation.dart';

/// In-memory public presentation configuration. No personal/cloud save cache,
/// periodic timer or background network request. Failed reads fall back to the
/// shipped contract; authoritative online admission remains on the server.
final class RemoteConfigController extends ChangeNotifier {
  RemoteConfigController({required this.load, DateTime Function()? clock})
    : clock = clock ?? DateTime.now;
  final Future<Object?> Function() load;
  final DateTime Function() clock;
  RemoteConfig current = RemoteConfig.bundled;
  DateTime? lastAttempt;
  bool busy = false, unavailable = false, _disposed = false;
  int _highest = 0;
  String? _fingerprint;

  Future<void> refresh({bool force = false}) async {
    if (_disposed || busy) return;
    final now = clock();
    final previous = lastAttempt;
    final interval = force
        ? const Duration(seconds: 15)
        : const Duration(minutes: 5);
    if (previous != null &&
        !now.isBefore(previous) &&
        now.difference(previous) < interval)
      return;
    lastAttempt = now;
    busy = true;
    notifyListeners();
    try {
      final next = RemoteConfig.fromJson(await load());
      if (_disposed) return;
      final digest = contentChecksum(canonicalJson(next.values));
      if (next.revision < _highest ||
          (next.revision == _highest && digest != _fingerprint)) {
        throw const FormatException('Stale or changed config revision');
      }
      _highest = next.revision;
      _fingerprint = digest;
      current = next;
      unavailable = false;
    } catch (_) {
      if (!_disposed) {
        current = RemoteConfig.bundled;
        unavailable = true;
      }
    } finally {
      if (!_disposed) {
        busy = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
