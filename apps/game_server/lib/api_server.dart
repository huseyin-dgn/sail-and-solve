import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:backend_contracts/backend_contracts.dart';

import 'bounded_io.dart';
import 'config_admin_panel.dart';
import 'monetization_api.dart';
import 'remote_config_api.dart';
import 'remote_content_api.dart';
import 'security_events.dart';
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
    this.adminPanel,
    this.ranked,
    this.social,
    this.push,
    this.economy,
    this.monetization,
    bool allowFixtureProviders = false,
    this.events,
  }) {
    if (monetization?.fixture == true && !allowFixtureProviders) {
      throw StateError('Fixture providers forbidden in runtime router');
    }
  }
  final SupabaseGateway gateway;
  final Set<String> origins;
  final ConfigAdminPanel? adminPanel;
  late final RemoteContentApi _remoteContent = RemoteContentApi(gateway);
  final RankedHandler? ranked;
  final RankedHandler? social;
  final RankedHandler? push;
  final RankedHandler? economy;
  final MonetizationApi? monetization;
  final SecurityEvents? events;
  final _admission = LocalAdmission();
  int _inflight = 0;
  Future<void> handle(HttpRequest request) => runZoned(
    () => _handle(request),
    zoneValues: {
      requestDeadlineKey: DateTime.now().add(const Duration(seconds: 25)),
    },
  );
  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    try {
      var bytes = 0, count = 0;
      request.headers.forEach((name, values) {
        bytes += name.length + values.fold<int>(0, (n, v) => n + v.length);
        count += values.length;
      });
      if (bytes > 16384 || count > 128)
        throw const ApiFailure(431, 'header_limit');
      for (final name in [
        'origin',
        'authorization',
        'content-type',
        'content-length',
        'host',
        'x-ssv-raw-query',
      ]) {
        if ((request.headers[name]?.length ?? 0) > 1)
          throw const ApiFailure(400, 'ambiguous_header');
      }
    } on ApiFailure catch (e) {
      await _send(response, e.status, {'error': e.code});
      return;
    }
    final origin = request.headers.value('origin');
    final correlation = operationUuid();
    response.headers.set('X-Request-Id', correlation);
    response.headers.contentType = ContentType.json;
    response.headers.set('Cache-Control', 'no-store');
    response.headers.set('X-Content-Type-Options', 'nosniff');
    final route = request.uri.path;
    final adminRoute = const {
      '/admin/config',
      '/v1/admin/config',
      '/v1/admin/content',
    }.contains(route);
    if (adminRoute && (adminPanel == null || !adminPanel!.accepts(request))) {
      await _send(response, 404, {'error': 'not_found'});
      return;
    }
    if (origin != null &&
        !origins.contains(origin) &&
        !(adminRoute && adminPanel?.origin == origin)) {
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
    if (request.method == 'GET' &&
        request.uri.path == '/health' &&
        !request.uri.hasQuery) {
      await _send(response, 200, {'status': 'ok', 'protocol': 1});
      return;
    }
    if (_inflight >= 8) {
      await _send(response, 503, {'error': 'busy'});
      return;
    }
    _inflight++;
    try {
      if (!{'GET', 'POST', 'DELETE'}.contains(request.method))
        throw const ApiFailure(405, 'method_not_allowed');
      if (request.uri.toString().length > 8192 ||
          request.uri.queryParametersAll.values.any((v) => v.length != 1))
        throw const ApiFailure(400, 'query_limit');
      if (!request.uri.path.startsWith('/v1/providers/')) {
        final allowed = request.uri.path == '/v1/leaderboard'
            ? {'limit', 'offset'}
            : request.uri.path == '/v1/store/wallet'
            ? {'offset'}
            : <String>{};
        if (request.uri.queryParameters.keys.any((k) => !allowed.contains(k)))
          throw const ApiFailure(400, 'invalid_payload');
      }
      final authorization = request.headers.value('authorization');
      if (!_admission.allow(
        contentChecksum(authorization ?? 'no-auth'),
        limit: authorization == null ? 30 : 120,
      ))
        throw const ApiFailure(429, 'rate_limited');
      final body = <String, Object?>{};
      if (request.method == 'GET' &&
          (request.contentLength > 0 ||
              request.headers.value('transfer-encoding') != null))
        throw const ApiFailure(400, 'invalid_payload');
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
        final List<int> bytes;
        try {
          bytes = await readBoundedBytes(
            request,
            limit: 262144,
            timeout: const Duration(seconds: 5),
            beforeTimeoutClose: () async {
              response.persistentConnection = false;
              events?.emit('request_timeout', correlation);
              await _send(response, 408, {'error': 'request_timeout'});
            },
          );
        } on FormatException {
          throw const ApiFailure(413, 'body_limit');
        } on TimeoutException {
          // The 408 must be flushed before canceling HttpRequest's stream;
          // cancellation closes its socket. No second response is attempted.
          return;
        }
        final decoded = jsonDecode(utf8.decode(bytes));
        if (decoded is! Map<String, dynamic>)
          throw const ApiFailure(400, 'object_required');
        body.addAll(decoded);
        if (!boundedJsonTree(body))
          throw const ApiFailure(413, 'structure_limit');
      }
      if (route == '/admin/config') {
        if (request.method != 'GET' || request.uri.hasQuery) {
          throw const ApiFailure(405, 'method_not_allowed');
        }
        await adminPanel!.serve(response);
        return;
      }
      if (route == '/v1/config' ||
          route == '/v1/content' ||
          route.startsWith('/v1/content/')) {
        if (request.method != 'GET' ||
            request.uri.hasQuery ||
            authorization != null) {
          throw const ApiFailure(400, 'invalid_payload');
        }
        final result = route == '/v1/config'
            ? await RemoteConfigApi(gateway).publicView()
            : await _remoteContent.read(route);
        await _send(response, 200, result);
        return;
      }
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
        ranked: !request.uri.path.startsWith('/v1/account'),
        allowClosing: request.uri.path.startsWith('/v1/account/'),
      );
      await gateway.rpc('service_api_budget', {'p_owner': user.id});
      await gateway.rpc('service_api_budget', {'p_owner': null});
      if (route == '/v1/admin/config' || route == '/v1/admin/content') {
        if (request.uri.hasQuery)
          throw const ApiFailure(400, 'invalid_payload');
        if (route == '/v1/admin/content' && request.method != 'POST') {
          throw const ApiFailure(405, 'method_not_allowed');
        }
        final result = route == '/v1/admin/config'
            ? await RemoteConfigApi(gateway).admin(request.method, body, user)
            : await _remoteContent.publish(body, user);
        await _send(response, 200, result);
        return;
      }
      if (request.method == 'GET' &&
          request.uri.path == '/v1/account/closure') {
        await _send(
          response,
          200,
          await gateway.rpc('service_closure_status', {'p_owner': user.id}),
        );
        return;
      }
      if (request.method == 'POST' && request.uri.path == '/v1/account/close') {
        if (body.length != 2 ||
            body['confirm'] != true ||
            body['operation'] is! String ||
            !validUuid(body['operation'] as String))
          throw const ApiFailure(400, 'confirmation_required');
        final result = await gateway.closeAccount(
          user,
          body['operation'] as String,
        );
        events?.emit(
          result['deleted'] == true ? 'closure_closed' : 'closure_held',
          correlation,
        );
        await _send(response, result['deleted'] == true ? 200 : 202, result);
        return;
      }
      if (request.uri.path == '/v1/account' && request.method == 'DELETE') {
        if (body.length != 1 || body['confirm'] != true)
          throw const ApiFailure(400, 'confirmation_required');
        await gateway.deleteAccount(user);
        await _send(response, 200, {'deleted': true});
      } else {
        final path = request.uri.path;
        final handler = (path == '/v1/push' || path.startsWith('/v1/push/'))
            ? push
            : (path == '/v1/social' || path.startsWith('/v1/social/'))
            ? social
            : monetization != null &&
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
      events?.emit(e.code, correlation);
      await _send(response, e.status, {'error': e.code});
    } on FormatException {
      await _send(response, 400, {'error': 'invalid_json'});
    } on TimeoutException {
      await _send(response, 503, {'error': 'timeout'});
    } catch (_) {
      events?.emit('service_unavailable', correlation);
      await _send(response, 503, {'error': 'service_unavailable'});
    } finally {
      _inflight--;
    }
  }

  Future<void> _send(HttpResponse response, int status, Object? value) async {
    var encoded = jsonEncode(value);
    if (utf8.encode(encoded).length > 524288) {
      status = 503;
      encoded = '{"error":"response_limit"}';
    }
    response.statusCode = status;
    response.write(encoded);
    await response.close().timeout(const Duration(seconds: 5));
  }
}
