import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:game_content/remote_pack.dart';

import 'supabase_gateway.dart';

void _verifyPack(List<Object> message) {
  final port = message[0] as SendPort;
  try {
    RemotePack.parse(message[1] as String);
    port.send(true);
  } catch (_) {
    port.send(false);
  }
}

/// Shared per-server instance: at most one CPU-bound replay for publication.
final class RemoteContentApi {
  RemoteContentApi(this.gateway);
  final SupabaseGateway gateway;
  bool _validating = false;

  Future<Object?> read(String path) async {
    if (path == '/v1/content') return gateway.rpc('service_content_list', {});
    final id = path.substring('/v1/content/'.length);
    if (!RemotePack.validId(id)) throw const ApiFailure(404, 'not_found');
    final data = await gateway.rpc('service_content_get', {'p_id': id});
    if (data == null) throw const ApiFailure(404, 'not_found');
    if (data is! Map ||
        data['id'] != id ||
        data['payload'] is! String ||
        data['digest'] != contentChecksum(data['payload'] as String)) {
      throw const ApiFailure(503, 'config_unavailable');
    }
    return {'id': id, 'digest': data['digest'], 'payload': data['payload']};
  }

  Future<Object?> publish(Map<String, Object?> body, VerifiedUser user) async {
    if (!user.ranked || !user.recentProof)
      throw const ApiFailure(403, 'reauthentication_required');
    if (body.length != 1 || body['pack'] is! Map)
      throw const ApiFailure(400, 'invalid_payload');
    final payload = canonicalJson(body['pack']);
    if (utf8.encode(payload).length > RemotePack.maximumBytes)
      throw const ApiFailure(413, 'body_limit');
    if (_validating) throw const ApiFailure(503, 'busy');
    _validating = true;
    Isolate? worker;
    final receive = ReceivePort();
    try {
      if (await gateway.rpc('service_content_preflight', {
            'p_owner': user.id,
            'p_session': user.session,
            'p_recent': user.recentProof,
          }) !=
          true)
        throw const ApiFailure(403, 'admin_forbidden');
      worker = await Isolate.spawn(_verifyPack, [receive.sendPort, payload]);
      if (await receive.first.timeout(const Duration(seconds: 5)) != true) {
        throw const ApiFailure(400, 'invalid_content');
      }
      return await gateway.rpc('service_content_publish', {
        'p_owner': user.id,
        'p_session': user.session,
        'p_recent': user.recentProof,
        'p_payload': payload,
        'p_digest': contentChecksum(payload),
      });
    } on TimeoutException {
      throw const ApiFailure(503, 'content_validation_timeout');
    } finally {
      worker?.kill(priority: Isolate.immediate);
      receive.close();
      _validating = false;
    }
  }
}
