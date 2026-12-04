import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

Object? canonicalValue(Object? value) {
  if (value is Map) {
    final keys = value.keys.cast<String>().toList()..sort();
    return {for (final key in keys) key: canonicalValue(value[key])};
  }
  if (value is List) return value.map(canonicalValue).toList();
  if (value is double && !value.isFinite) throw ArgumentError('Nonfinite JSON');
  return value;
}

String canonicalJson(Object? value) => jsonEncode(canonicalValue(value));
String contentChecksum(String value) =>
    sha256.convert(utf8.encode(value)).toString();
bool validUuid(String value) => RegExp(
  r'^[a-f0-9]{8}-[a-f0-9]{4}-[1-5][a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$',
).hasMatch(value);
const cloudMaximumBytes = 2 * 1024 * 1024;
bool boundedJsonTree(
  Object? value, {
  int maximumDepth = 12,
  int maximumNodes = 20000,
  int maximumString = 65536,
}) {
  final pending = <(Object?, int)>[(value, 0)];
  var count = 0;
  while (pending.isNotEmpty) {
    final (node, depth) = pending.removeLast();
    if (++count > maximumNodes || depth > maximumDepth) return false;
    if (node is String && node.length > maximumString) return false;
    if (node is Map) {
      for (final entry in node.entries) {
        if (entry.key is! String || (entry.key as String).length > 128)
          return false;
        pending.add((entry.value, depth + 1));
      }
    } else if (node is List) {
      for (final item in node) {
        pending.add((item, depth + 1));
      }
    }
  }
  return true;
}

String operationUuid() {
  final random = Random.secure(),
      bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final s = bytes.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
  return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
}

final class CloudEnvelope {
  CloudEnvelope({
    required this.owner,
    required this.payload,
    required this.revision,
    required this.checksum,
    required this.serverTime,
  }) {
    if (!validUuid(owner) ||
        revision < 1 ||
        revision > 9007199254740991 ||
        utf8.encode(payload).length > cloudMaximumBytes ||
        contentChecksum(payload) != checksum) {
      throw ArgumentError('Invalid cloud envelope');
    }
    final value = jsonDecode(payload);
    if (value is! Map ||
        value['schema'] != 1 ||
        value['owner'] != owner ||
        value['contentVersion'] != 1 ||
        value['policyVersion'] != 1 ||
        value['snapshot'] is! Map) {
      throw ArgumentError('Incompatible private backup');
    }
  }
  factory CloudEnvelope.fromJson(Map value) => CloudEnvelope(
    owner: value['owner'] as String,
    payload: value['payload'] as String,
    revision: value['revision'] as int,
    checksum: value['checksum'] as String,
    serverTime: DateTime.parse(value['serverTime'] as String).toUtc(),
  );
  final String owner, payload, checksum;
  final int revision;
  final DateTime serverTime;
  Map<String, Object?> get snapshot => Map<String, Object?>.from(
    (jsonDecode(payload) as Map)['snapshot'] as Map,
  );
  Map<String, Object?> toJson() => {
    'owner': owner,
    'revision': revision,
    'payload': payload,
    'checksum': checksum,
    'serverTime': serverTime.toIso8601String(),
  };
  // Checkpoint/journal codecs deliberately verify exact serialized projections.
  // Preserve their map order; hash this opaque wire payload without rewriting it.
  static String encodeSnapshot(String owner, Map<String, Object?> snapshot) =>
      jsonEncode({
        'schema': 1,
        'owner': owner,
        'contentVersion': 1,
        'policyVersion': 1,
        'snapshot': snapshot,
      });
}

enum SyncPhase {
  unavailable,
  idle,
  dirty,
  syncing,
  synced,
  offline,
  conflict,
  expired,
  rateLimited,
  serverUnavailable,
  oversized,
  corrupt,
  quota,
  failure,
}
