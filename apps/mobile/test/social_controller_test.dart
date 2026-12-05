import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/social_controller.dart';
import 'package:mobile/infrastructure/game_api_client.dart';

const invitation = 'd9583909-842b-45db-8a22-197707250017';
Map<String, Object?> snapshot() => {
  'enabled': true,
  'inviteCode': invitation,
  'connections': [],
  'blocked': [],
  'leaderboard': [],
  'policy': 'ranked-endless-beta-v1',
};

final class FakeTransport implements RankedTransport {
  int count = 0;
  String? method, path;
  Map<String, Object?>? body;
  Future<Map<String, Object?>> Function() reply = () async => snapshot();
  @override
  Future<Map<String, Object?>> request(
    String method,
    String path, {
    Map<String, Object?>? body,
  }) {
    count++;
    this.method = method;
    this.path = path;
    this.body = body;
    return reply();
  }
}

void main() {
  test('explicit refresh/mutation, server projection only, no duplicate busy request', () async {
    final transport = FakeTransport();
    final controller = SocialController(
      transport: transport,
      authorized: () => true,
    );
    addTearDown(controller.dispose);
    expect(transport.count, 0);
    await controller.refresh();
    expect(transport.path, '/v1/social');
    expect(controller.data!['inviteCode'], invitation);
    final gate = Completer<Map<String, Object?>>();
    transport.reply = () => gate.future;
    final pending = controller.act('send', invitation);
    await controller.act('send', invitation);
    expect(transport.count, 2);
    expect(transport.body, {'action': 'send', 'target': invitation});
    gate.complete(snapshot());
    await pending;
    expect(controller.busy, false);
  });
  test('late response is discarded on account change and no request is sent when unauthorized', () async {
    final transport = FakeTransport();
    var authorized = true;
    final controller = SocialController(
      transport: transport,
      authorized: () => authorized,
    );
    addTearDown(controller.dispose);
    final gate = Completer<Map<String, Object?>>();
    transport.reply = () => gate.future;
    final pending = controller.refresh();
    authorized = false;
    controller.invalidate();
    gate.complete(snapshot());
    await pending;
    expect(controller.data, isNull);
    await controller.refresh();
    expect(transport.count, 1);
  });
  test('untrusted malformed response does not become visible data', () async {
    final transport = FakeTransport()..reply = () async => {'enabled': true};
    final controller = SocialController(
      transport: transport,
      authorized: () => true,
    );
    addTearDown(controller.dispose);
    await controller.refresh();
    expect(controller.data, isNull);
    expect(controller.error, 'invalid_response');
  });
}
