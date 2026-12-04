import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/ranked_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/ranked_controller.dart';
import 'package:mobile/infrastructure/game_api_client.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

class LocalReplayTransport implements RankedTransport {
  Map<String, Object?>? last;
  bool offline = false;
  @override
  Future<Map<String, Object?>> request(
    String method,
    String path, {
    Map<String, Object?>? body,
  }) async {
    last = body;
    if (offline) throw const OnlineFailure('offline');
    return RankedPolicy.replay(body!['run'] as String, 317, body).toJson();
  }
}

void main() {
  Future<void> play(RankedController c) async {
    for (var n = 0; n < 12; n++) {
      final hint = const AssistanceQueries().hint(c.harbor.state)!;
      final r = c.harbor.move(
        c.harbor.select(hint.cargoId!)!,
        hint.destination!,
      );
      expect(r!.isApplied, isTrue);
      if (c.harbor.transition != null)
        c.harbor.finishAnimation(c.harbor.transition!.serial);
    }
  }

  test('real ranked engine policy and transcript do not grant personal XP or currency', () async {
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final before = app.playerProgression.toJson(), api = LocalReplayTransport();
    final c = RankedController(
      app: app,
      transport: api,
      owner: 'a',
      authorized: () => true,
      issued: RankedPolicy.issued(
        operationUuid(),
        317,
        DateTime.utc(2026),
        DateTime.utc(2027),
      ),
    );
    addTearDown(c.dispose);
    await play(c);
    expect(c.shipped, 12);
    expect(c.harbor.state.status, GameSessionStatus.paused);
    await c.submit();
    expect(c.phase, RankedPhase.verified);
    expect(c.receipt!['score'], greaterThan(0));
    expect(app.playerProgression.toJson(), before);
  });
  test('offline submission persists exact command proposal and retries same operation', () async {
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final api = LocalReplayTransport()..offline = true;
    final c = RankedController(
      app: app,
      transport: api,
      owner: 'a',
      authorized: () => true,
      issued: RankedPolicy.issued(
        operationUuid(),
        317,
        DateTime.utc(2026),
        DateTime.utc(2027),
      ),
    );
    addTearDown(c.dispose);
    await play(c);
    await c.submit();
    expect(c.phase, RankedPhase.pending);
    final id = api.last!['operation'];
    expect((app.onlineLocal['ranked'] as Map)['a'], isNotNull);
    api.offline = false;
    await c.submit();
    expect(api.last!['operation'], id);
    expect(c.phase, RankedPhase.verified);
  });
  test('profile change invalidates ranked run and client fingerprint mismatch is rejected', () async {
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final api = LocalReplayTransport();
    final issued = RankedPolicy.issued(
      operationUuid(),
      317,
      DateTime.utc(2026),
      DateTime.utc(2027),
    );
    expect(
      () => RankedController(
        app: app,
        transport: api,
        owner: 'a',
        authorized: () => true,
        issued: {...issued, 'initialFingerprint': 'forged'},
      ),
      throwsArgumentError,
    );
    final c = RankedController(
      app: app,
      transport: api,
      owner: 'a',
      authorized: () => true,
      issued: issued,
    );
    addTearDown(c.dispose);
    await app.resetProfile();
    expect(c.valid, isFalse);
    await c.submit();
    expect(api.last, isNull);
  });
}
