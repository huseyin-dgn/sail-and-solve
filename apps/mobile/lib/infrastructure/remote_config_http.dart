import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Public read only; no Authorization, device ID, profile, token or progress.
final class RemoteConfigHttp {
  RemoteConfigHttp({String? base, http.Client? client})
    : base = base ?? const String.fromEnvironment('GAME_API_URL'),
      _client = client ?? http.Client();
  final String base;
  final http.Client _client;
  bool get configured => base.isNotEmpty;

  Future<Object?> load() => loadPath('/v1/config', limit: 16384);

  Future<Object?> loadPath(String path, {required int limit}) async {
    if (limit < 1 ||
        limit > 262144 ||
        !(path == '/v1/config' ||
            path == '/v1/content' ||
            RegExp(r'^/v1/content/[a-f0-9-]{36}$').hasMatch(path))) {
      throw const FormatException('Invalid public path');
    }
    final root = Uri.tryParse(base);
    if (root == null ||
        root.host.isEmpty ||
        root.userInfo.isNotEmpty ||
        root.hasQuery ||
        root.hasFragment ||
        (root.path.isNotEmpty && root.path != '/') ||
        !(root.scheme == 'https' ||
            (root.scheme == 'http' &&
                const {
                  '127.0.0.1',
                  'localhost',
                  '10.0.2.2',
                }.contains(root.host)))) {
      throw const FormatException('Invalid config endpoint');
    }
    final watch = Stopwatch()..start();
    const budget = Duration(seconds: 6);
    final response = await _client
        .send(
          http.Request('GET', root.replace(path: path))
            ..followRedirects = false
            ..headers['Accept'] = 'application/json',
        )
        .timeout(budget);
    final iterator = StreamIterator<List<int>>(response.stream);
    final bytes = <int>[];
    try {
      if (response.statusCode != 200)
        throw const FormatException('Config unavailable');
      while (true) {
        final remaining = budget - watch.elapsed;
        if (remaining <= Duration.zero)
          throw TimeoutException('Config deadline');
        if (!await iterator.moveNext().timeout(remaining)) break;
        if (bytes.length + iterator.current.length > limit) {
          throw const FormatException('Config body limit');
        }
        bytes.addAll(iterator.current);
      }
      return jsonDecode(utf8.decode(bytes));
    } finally {
      await iterator.cancel();
    }
  }

  void close() => _client.close();
}
