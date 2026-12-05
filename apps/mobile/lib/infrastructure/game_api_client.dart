import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'supabase_account.dart';

final class OnlineFailure implements Exception {
  const OnlineFailure(this.code);
  final String code;
  @override
  String toString() => code;
}

abstract interface class RankedTransport {
  Future<Map<String, Object?>> request(
    String method,
    String path, {
    Map<String, Object?>? body,
  });
}

final class GameApiClient implements RankedTransport {
  GameApiClient(this.account, {String? url, http.Client? client})
    : url = url ?? const String.fromEnvironment('GAME_API_URL'),
      client = client ?? http.Client();
  final SupabaseAccount account;
  final String url;
  final http.Client client;
  bool get configured => url.isNotEmpty;
  @override
  Future<Map<String, Object?>> request(
    String method,
    String path, {
    Map<String, Object?>? body,
  }) async {
    if (!configured || !account.online || account.token == null)
      throw const OnlineFailure('online_unavailable');
    if (account.client.auth.currentUser?.id != account.identity?.id)
      throw const OnlineFailure('stale_session');
    final epoch = account.sessionEpoch,
        owner = account.identity!.id,
        uri = Uri.parse('$url$path');
    if (uri.scheme != 'https' &&
        !['127.0.0.1', 'localhost', '10.0.2.2'].contains(uri.host))
      throw const OnlineFailure('tls_required');
    final watch = Stopwatch()..start();
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll({
        'Authorization': 'Bearer ${account.token}',
        'Content-Type': 'application/json',
      });
    if (body != null) request.body = jsonEncode(body);
    final response = await client
        .send(request)
        .timeout(const Duration(seconds: 12));
    final bytes = <int>[];
    final iterator = StreamIterator<List<int>>(response.stream);
    try {
      while (true) {
        final remaining = const Duration(seconds: 12) - watch.elapsed;
        if (remaining <= Duration.zero)
          throw const OnlineFailure('server_timeout');
        if (!await iterator.moveNext().timeout(remaining)) break;
        final part = iterator.current;
        if (bytes.length + part.length > 262144)
          throw const OnlineFailure('response_limit');
        bytes.addAll(part);
      }
    } finally {
      await iterator.cancel();
    }
    if (epoch != account.sessionEpoch ||
        owner != account.identity?.id ||
        owner != account.client.auth.currentUser?.id)
      throw const OnlineFailure('stale_session');
    if (response.statusCode >= 300 && response.statusCode < 400)
      throw const OnlineFailure('redirect_rejected');
    final data = jsonDecode(utf8.decode(bytes));
    if (response.statusCode >= 400)
      throw OnlineFailure(
        data is Map
            ? data['error'] as String? ?? 'server_unavailable'
            : 'server_unavailable',
      );
    if (data is! Map) throw const OnlineFailure('invalid_response');
    return Map<String, Object?>.from(data);
  }

  void close() => client.close();
}
