import 'dart:convert';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:flutter/foundation.dart';
import 'package:game_content/remote_pack.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'remote_config_http.dart';

RemotePack _parseRemotePack(String payload) => RemotePack.parse(payload);

final class RemoteContentItem {
  const RemoteContentItem(this.id, this.digest, this.levels);
  final String id, digest;
  final int levels;
  factory RemoteContentItem.fromJson(Object? raw) {
    if (raw is! Map ||
        raw.length != 3 ||
        !RemotePack.validId(raw['id']) ||
        raw['digest'] is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(raw['digest'] as String) ||
        raw['levels'] is! int ||
        (raw['levels'] as int) < 1 ||
        (raw['levels'] as int) > 3)
      throw const FormatException('Invalid content metadata');
    return RemoteContentItem(
      raw['id'] as String,
      raw['digest'] as String,
      raw['levels'] as int,
    );
  }
}

/// One replaceable, device-wide cache, separate from all personal save data.
/// Losing/evicting the cache never erases campaign progress or earned rewards.
final class RemoteContentRepository {
  RemoteContentRepository({
    RemoteConfigHttp? http,
    SharedPreferencesAsync? preferences,
  }) : http = http ?? RemoteConfigHttp(),
       preferences = preferences ?? SharedPreferencesAsync();
  final RemoteConfigHttp http;
  final SharedPreferencesAsync preferences;
  static const cacheKey = 'sail_and_solve.remote_pack.v1';
  bool get configured => http.configured;

  Future<List<RemoteContentItem>> list() async {
    final raw = await http.loadPath('/v1/content', limit: 16384);
    if (raw is! Map ||
        raw.length != 1 ||
        raw['packs'] is! List ||
        (raw['packs'] as List).length > 16)
      throw const FormatException('Content list limit');
    final items = (raw['packs'] as List)
        .map(RemoteContentItem.fromJson)
        .toList();
    if (items.map((x) => x.id).toSet().length != items.length)
      throw const FormatException('Duplicate content IDs');
    return List.unmodifiable(items);
  }

  Future<RemotePack> _decode(Object? raw, {RemoteContentItem? expected}) async {
    if (raw is! Map ||
        raw.length != 3 ||
        !RemotePack.validId(raw['id']) ||
        raw['digest'] is! String ||
        raw['payload'] is! String)
      throw const FormatException('Invalid content envelope');
    final payload = raw['payload'] as String;
    if (utf8.encode(payload).length > RemotePack.maximumBytes ||
        contentChecksum(payload) != raw['digest'] ||
        (expected != null &&
            (raw['id'] != expected.id || raw['digest'] != expected.digest)))
      throw const FormatException('Content digest mismatch');
    // Native compute uses an isolate. Web is synchronous within its small
    // bounded pack budget; device responsiveness is a GC-35 measurement gate.
    final pack = await compute(_parseRemotePack, payload);
    if (pack.id != raw['id'] ||
        (expected != null && pack.content.entries.length != expected.levels))
      throw const FormatException('Content identity mismatch');
    return pack;
  }

  Future<Map<String, Object?>?> _cachedEnvelope() async {
    final encoded = await preferences.getString(cacheKey);
    if (encoded == null) return null;
    if (utf8.encode(encoded).length > 262144)
      throw const FormatException('Content cache limit');
    final decoded = jsonDecode(encoded);
    if (decoded is! Map) throw const FormatException('Content cache');
    return Map<String, Object?>.from(decoded);
  }

  Future<RemotePack?> cached() async {
    final raw = await _cachedEnvelope();
    return raw == null ? null : await _decode(raw);
  }

  Future<({RemotePack pack, bool cached})> open(RemoteContentItem item) async {
    final raw = await http.loadPath('/v1/content/${item.id}', limit: 262144);
    final pack = await _decode(raw, expected: item);
    Map<String, Object?>? previous;
    try {
      previous = await _cachedEnvelope();
    } catch (_) {
      /* corrupt cache is replaceable */
    }
    if (previous?['id'] == item.id && previous?['digest'] != item.digest) {
      // A restored/incorrect server must not replace a known immutable ID.
      // Ignore malformed caches only after full verification, never on mismatch.
      var validPrevious = false;
      try {
        await _decode(previous);
        validPrevious = true;
      } catch (_) {
        /* A fully verified download may repair an untrusted corrupt cache. */
      }
      if (validPrevious)
        throw const FormatException('Immutable content changed');
    }
    var saved = false;
    try {
      await preferences.setString(cacheKey, jsonEncode(raw));
      saved = true;
    } catch (_) {
      /* Playing online does not require a successful cache write. */
    }
    return (pack: pack, cached: saved);
  }

  void close() => http.close();
}
