import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

final requestDeadlineKey = Object();

Duration remainingIoBudget() {
  final deadline = Zone.current[requestDeadlineKey] as DateTime?;
  final left =
      deadline?.difference(DateTime.now()) ?? const Duration(seconds: 8);
  if (left <= Duration.zero) throw TimeoutException('Request deadline');
  return left < const Duration(seconds: 8) ? left : const Duration(seconds: 8);
}

Future<List<int>> readBoundedBytes(
  Stream<List<int>> stream, {
  required int limit,
  required Duration timeout,
  Future<void> Function()? beforeTimeoutClose,
}) async {
  final done = Completer<List<int>>(), bytes = <int>[];
  var timedOut = false;
  final timer = Timer(timeout, () {
    timedOut = true;
    if (!done.isCompleted)
      done.completeError(TimeoutException('Read deadline'));
  });
  final sub = stream.listen(
    (chunk) {
      if (done.isCompleted) return;
      if (bytes.length + chunk.length > limit) {
        done.completeError(const FormatException('Response/body limit'));
      } else {
        bytes.addAll(chunk);
      }
    },
    onError: (Object error) {
      if (!done.isCompleted) done.completeError(error);
    },
    onDone: () {
      if (!done.isCompleted) done.complete(bytes);
    },
  );
  try {
    return await done.future;
  } finally {
    timer.cancel();
    try {
      if (timedOut && beforeTimeoutClose != null) await beforeTimeoutClose();
    } finally {
      await sub.cancel();
    }
  }
}

Future<http.Response> boundedHttp(
  http.Client client,
  String method,
  Uri uri, {
  required Map<String, String> headers,
  Map<String, Object?>? body,
  int limit = 524288,
}) async {
  final watch = Stopwatch()..start(), budget = remainingIoBudget();
  final request = http.Request(method, uri)
    ..followRedirects = false
    ..headers.addAll(headers);
  if (body != null) request.body = jsonEncode(body);
  final response = await client.send(request).timeout(budget);
  final left = budget - watch.elapsed;
  if (left <= Duration.zero) throw TimeoutException('Provider deadline');
  final bytes = await readBoundedBytes(
    response.stream,
    limit: limit,
    timeout: left,
  );
  return http.Response.bytes(
    bytes,
    response.statusCode,
    headers: response.headers,
  );
}
