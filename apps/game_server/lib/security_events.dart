import 'dart:convert';

/// Fixed code allowlist, no request/body/owner/token. At most 40 events/minute
/// per process; repeated attack codes cannot grow a map or log without bound.
final class SecurityEvents {
  SecurityEvents({required this.write, this.limit = 40});
  final void Function(String) write;
  final int limit;
  DateTime _start = DateTime.now();
  int _count = 0;
  static const codes = {
    'authentication_required',
    'invalid_session',
    'invalid_claims',
    'revoked_session',
    'rate_limited',
    'busy',
    'invalid_payload',
    'invalid_submission',
    'operation_conflict',
    'provider_identity_used',
    'invalid_evidence',
    'account_closed',
    'restore_quarantine',
    'reauthentication_required',
    'financial_retention_review',
    'fulfillment_capacity',
    'closure_held',
    'closure_closed',
    'body_limit',
    'header_limit',
    'query_limit',
    'request_timeout',
    'service_unavailable',
  };
  void emit(String code, String correlation) {
    final now = DateTime.now();
    if (now.difference(_start) >= const Duration(minutes: 1)) {
      _start = now;
      _count = 0;
    }
    if (_count++ >= limit) return;
    write(
      jsonEncode({
        'event': 'security',
        'code': codes.contains(code) ? code : 'rejected',
        'correlation': RegExp(r'^[a-f0-9-]{36}$').hasMatch(correlation)
            ? correlation
            : 'redacted',
      }),
    );
  }
}

final class LocalAdmission {
  final _buckets = <String, (int, int)>{};
  bool allow(String key, {int limit = 120}) {
    final minute = DateTime.now().millisecondsSinceEpoch ~/ 60000;
    final old = _buckets.remove(key);
    final hits = old?.$1 == minute ? old!.$2 + 1 : 1;
    if (_buckets.length >= 256) _buckets.remove(_buckets.keys.first);
    _buckets[key] = (minute, hits);
    return hits <= limit;
  }
}
