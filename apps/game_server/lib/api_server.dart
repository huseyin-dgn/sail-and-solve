import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:backend_contracts/backend_contracts.dart';

import 'monetization_api.dart';
import 'supabase_gateway.dart';

typedef RankedHandler = Future<Object?> Function(
  String method,
  String path,
  Map<String, Object?> body,
  VerifiedUser user,
);

final class GameApi {
  GameApi(
    this.gateway, {
    required this.origins,
    this.ranked,
    this.economy,
    this.monetization,
    bool allowFixtureProviders = false,
  }) {
    if (monetization?.fixture == true && !allowFixtureProviders) {
      throw StateError('Fixture providers forbidden in runtime router');
    }
  }
  final SupabaseGateway gateway;
  final Set<String> origins;
  final RankedHandler? ranked;
  final RankedHandler? economy;
  final MonetizationApi? monetization;
  int _inflight = 0;
  Future<void> handle(HttpRequest request) async {
    final response = request.response, origin = request.headers.value('origin');
    response.headers.contentType = ContentType.json;
    response.headers.set('Cache-Control', 'no-store');
    response.headers.set('X-Content-Type-Options', 'nosniff');
    if (origin != null && !origins.contains(origin)) {
      await _send(response, 403, {'error': 'origin_denied'});
      return;
    }
    if (origin != null) {
      response.headers.set('Access-Control-Allow-Origin', origin);
      response.headers.set('Vary', 'Origin');
      response.headers.set(
        'Access-Control-Allow-Headers',
        'Authorization,Content-Type',
      );
      response.headers.set(
        'Access-Control-Allow-Methods',
        'GET,POST,DELETE,OPTIONS',
      );
    }
    if (request.method == 'OPTIONS') {
      response.statusCode = 204;
      await response.close();
      return;
    }
    if (request.method == 'GET' && request.uri.path == '/health') {
      await _send(response, 200, {'status': 'ok', 'protocol': 1});
      return;
    }
    if (_inflight >= 8) {
      await _send(response, 503, {'error': 'busy'});
      return;
    }
    _inflight++;
    try {
      final body = <String, Object?>{};
      if (request.method != 'GET') {
        if (request.contentLength > 262144) {
          response.persistentConnection = false;
          // Drain a small, finite rejected request without retaining its body,
          // so clients receive the explicit 413 rather than a reset socket.
          if (request.contentLength <= 2097152)
            await request.drain<void>().timeout(const Duration(seconds: 2));
          throw const ApiFailure(413, 'body_limit');
        }
        if (request.headers.contentType?.mimeType != 'application/json')
          throw const ApiFailure(415, 'json_required');
        final bytes = <int>[];
        await for (final part in request.timeout(const Duration(seconds: 5))) {
          if (bytes.length + part.length > 262144)
            throw const ApiFailure(413, 'body_limit');
          bytes.addAll(part);
        }
        final decoded = jsonDecode(utf8.decode(bytes));
        if (decoded is! Map<String, dynamic>)
          throw const ApiFailure(400, 'object_required');
        body.addAll(decoded);
        if (!boundedJsonTree(body))
          throw const ApiFailure(413, 'structure_limit');
      }
      await gateway.rpc('service_api_budget', {'p_owner': null});
      if (request.uri.path.startsWith('/v1/providers/')) {
        final provider = monetization;
        if (provider == null) throw const ApiFailure(404, 'not_found');
        final rawQueries = request.headers['x-ssv-raw-query'];
        if (rawQueries != null && rawQueries.length != 1) {
          throw const ApiFailure(400, 'invalid_evidence');
        }
        final result = await provider.callback(
          request.method,
          request.uri,
          body,
          request.headers.value('authorization'),
          rawSsvQuery: rawQueries?.single,
        );
        await _send(response, 200, result);
        return;
      }
      final user = await gateway.authenticate(
        request.headers.value('authorization'),
        ranked: request.uri.path != '/v1/account',
      );
      await gateway.rpc('service_api_budget', {'p_owner': user.id});
      if (request.uri.path == '/v1/account' && request.method == 'DELETE') {
        if (body.length != 1 || body['confirm'] != true)
          throw const ApiFailure(400, 'confirmation_required');
        await gateway.deleteAccount(user);
        await _send(response, 200, {'deleted': true});
      } else {
        final path = request.uri.path;
        final handler =
            monetization != null &&
                (path.startsWith('/v1/ads/') ||
                    path.startsWith('/v1/iap/') ||
                    path.startsWith('/v1/monetization/'))
            ? monetization!.handle
            : path.startsWith('/v1/store/')
            ? economy
            : path.startsWith('/v1/ads/') && economy != null
            ? economy
            : ranked;
        if (handler == null) throw const ApiFailure(404, 'not_found');
        final result = await handler(
          request.method,
          request.uri.toString(),
          body,
          user,
        );
        await _send(response, 200, result);
      }
    } on ApiFailure catch (e) {
      await _send(response, e.status, {'error': e.code});
    } on FormatException {
      await _send(response, 400, {'error': 'invalid_json'});
    } on TimeoutException {
      await _send(response, 503, {'error': 'timeout'});
    } catch (_) {
      await _send(response, 503, {'error': 'service_unavailable'});
    } finally {
      _inflight--;
    }
  }

  Future<void> _send(HttpResponse response, int status, Object? value) async {
    response.statusCode = status;
    response.write(jsonEncode(value));
    await response.close();
  }
}
