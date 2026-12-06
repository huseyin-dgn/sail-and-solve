import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:http/http.dart' as http;

final class LocalUser {
  LocalUser(this.id, this.email, this.password, this.access, this.refresh);
  final String id, email, password, access, refresh;
}

final class LocalFixture {
  LocalFixture() {
    final root = File('../../.local/supabase-status.json');
    final raw = root.readAsBytesSync();
    final decoded = raw.length > 2 && raw[0] == 255 && raw[1] == 254
        ? String.fromCharCodes([
            for (var i = 2; i + 1 < raw.length; i += 2)
              raw[i] + raw[i + 1] * 256,
          ])
        : utf8.decode(raw).replaceFirst('\ufeff', '');
    config = Map<String, Object?>.from(jsonDecode(decoded) as Map);
    if (Uri.parse(url).host != '127.0.0.1')
      throw StateError('Integration requires isolated localhost Supabase');
  }
  late final Map<String, Object?> config;
  final client = http.Client();
  final users = <String>[];
  String get url => config['API_URL'] as String;
  String get key => config['ANON_KEY'] as String;
  String get service => config['SERVICE_ROLE_KEY'] as String;
  Map<String, String> headers([String? token]) => {
    'apikey': key,
    'Authorization': 'Bearer ${token ?? key}',
    'Content-Type': 'application/json',
  };
  Future<http.Response> auth(
    String path,
    Map<String, Object?> body, {
    String? token,
    String method = 'POST',
  }) async {
    final request = http.Request(method, Uri.parse('$url/auth/v1/$path'))
      ..headers.addAll(headers(token))
      ..body = jsonEncode(body);
    return http.Response.fromStream(await client.send(request));
  }

  Future<LocalUser> createUser(String prefix) async {
    final email = '$prefix-${operationUuid().substring(0, 8)}@example.test',
        password = 'Local-test-29-Strong!';
    final signup = await auth('signup', {'email': email, 'password': password});
    if (signup.statusCode != 200)
      throw StateError('Local signup failed (${signup.statusCode})');
    final id = (jsonDecode(signup.body) as Map)['id'] as String;
    users.add(id);
    await confirmEmail(email);
    return login(email, password);
  }

  Future<LocalUser> login(String email, String password) async {
    final response = await auth('token?grant_type=password', {
      'email': email,
      'password': password,
    });
    if (response.statusCode != 200)
      throw StateError('Local login failed (${response.statusCode})');
    final data = jsonDecode(response.body) as Map;
    return LocalUser(
      (data['user'] as Map)['id'] as String,
      email,
      password,
      data['access_token'] as String,
      data['refresh_token'] as String,
    );
  }

  Future<LocalUser> anonymous() async {
    final response = await auth('signup', {});
    if (response.statusCode != 200)
      throw StateError('Local anonymous signup failed');
    final data = jsonDecode(response.body) as Map,
        id = (data['user'] as Map)['id'] as String;
    users.add(id);
    return LocalUser(
      id,
      '',
      '',
      data['access_token'] as String,
      data['refresh_token'] as String,
    );
  }

  Future<Uri> mailLink(String email) async {
    const mail = 'http://127.0.0.1:54324';
    for (var n = 0; n < 25; n++) {
      final inbox = jsonDecode(
        (await client.get(Uri.parse('$mail/api/v1/messages'))).body,
      ) as Map;
      final messages = (inbox['messages'] as List? ?? [])
          .where(
            (m) => (m['To'] as List? ?? []).any((t) => t['Address'] == email),
          )
          .toList();
      if (messages.isNotEmpty) {
        final data = jsonDecode(
          (await client.get(
            Uri.parse('$mail/api/v1/message/${messages.first['ID']}'),
          )).body,
        ) as Map;
        final html = data['HTML'] as String? ?? data['Text'] as String? ?? '';
        final match = RegExp(r'https?[^\s"<>]+/auth/v1/verify[^\s"<>]+')
            .firstMatch(html);
        if (match != null)
          return Uri.parse(match.group(0)!.replaceAll('&amp;', '&'));
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    throw StateError('Local test email did not arrive');
  }

  Future<String?> confirmEmail(String email) async {
    final request = http.Request('GET', await mailLink(email))
      ..followRedirects = false;
    final response = await client.send(request);
    if (![302, 303].contains(response.statusCode))
      throw StateError('Local confirmation failed');
    return response.headers['location'];
  }

  Future<http.Response> rpc(
    String function,
    Map<String, Object?> args, {
    String? token,
  }) => client.post(
    Uri.parse('$url/rest/v1/rpc/$function'),
    headers: headers(token),
    body: jsonEncode(args),
  );
  Future<Object?> adminRpc(String function, Map<String, Object?> args) async {
    final response = await client.post(
      Uri.parse('$url/rest/v1/rpc/$function'),
      headers: {
        'apikey': service,
        'Authorization': 'Bearer $service',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(args),
    );
    if (response.statusCode != 200)
      throw StateError('Service RPC failed (${response.statusCode})');
    return jsonDecode(response.body);
  }

  Future<void> close() async {
    for (final id in users) {
      await client.delete(
        Uri.parse('$url/auth/v1/admin/users/$id'),
        headers: {'apikey': service, 'Authorization': 'Bearer $service'},
      );
    }
    client.close();
  }

  Future<void> isolatedSql(String sql) async {
    // Test-only clock/lease fixtures. This fixed container belongs solely to
    // the task; production API never constructs or executes raw SQL strings.
    final process = await Process.start('docker', [
      'exec',
      '-i',
      'supabase_db_sail-solve-gc29',
      'psql',
      '-U',
      'postgres',
      '-d',
      'postgres',
      '-v',
      'ON_ERROR_STOP=1',
    ]);
    final output = process.stdout.drain<void>();
    final errors = process.stderr.transform(utf8.decoder).join();
    process.stdin.write(sql);
    await process.stdin.close();
    final status = await process.exitCode;
    await output;
    final error = await errors;
    if (status != 0) {
      await File('../../.local/sql-fixture-errors.private.log')
          .writeAsString(error);
      throw StateError('Isolated SQL fixture failed (private local evidence)');
    }
  }
}
