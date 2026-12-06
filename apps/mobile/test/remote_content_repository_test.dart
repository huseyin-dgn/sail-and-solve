import 'dart:async';
import 'dart:convert';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_content/remote_pack.dart';
import 'package:game_core/game_core.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/infrastructure/remote_config_http.dart';
import 'package:mobile/infrastructure/remote_content_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../packages/game_content/test/remote_pack_test.dart'
    show fixturePack, id;
import 'test_store.dart';

class MemoryPreferences implements SharedPreferencesAsync {
  final values = <String, String>{};
  @override
  Future<String?> getString(String key) async => values[key];
  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Unexpected storage operation');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('public HTTP rejects redirects, size, invalid origin and timeout without auth identifiers', () async {
    var response = http.Response('{}', 200);
    var calls = 0;
    final client = MockClient((r) async {
      calls++;
      expect(r.followRedirects, false);
      expect(r.headers.containsKey('authorization'), false);
      if (calls == 3) throw TimeoutException('mock');
      return response;
    });
    final api = RemoteConfigHttp(base: 'http://127.0.0.1:8089', client: client);
    addTearDown(api.close);
    expect(await api.load(), {});
    response = http.Response('', 302);
    await expectLater(api.load(), throwsFormatException);
    await expectLater(api.load(), throwsA(isA<TimeoutException>()));
    response = http.Response(' ' * 16385, 200);
    await expectLater(api.load(), throwsFormatException);
    final invalid = RemoteConfigHttp(
      base: 'http://example.invalid',
      client: client,
    );
    await expectLater(invalid.load(), throwsFormatException);
  });
  test('verified cache, offline replay, durable Journey reload and no duplicate reward', () async {
    final payload = jsonEncode(fixturePack());
    var online = true;
    final wire = {
      'id': id,
      'digest': contentChecksum(payload),
      'payload': payload,
    };
    final client = MockClient((r) async {
      if (!online) throw TimeoutException('offline');
      return http.Response(jsonEncode(wire), 200);
    });
    final prefs = MemoryPreferences(),
        repo = RemoteContentRepository(
          http: RemoteConfigHttp(base: 'http://127.0.0.1:8089', client: client),
          preferences: prefs,
        );
    addTearDown(repo.close);
    final item = RemoteContentItem(id, wire['digest']!, 1);
    final opened = await repo.open(item);
    expect(opened.cached, true);
    online = false;
    final cached = (await repo.cached())!;
    expect(cached.id, id);
    final store = TestStore();
    final app = AppSession(store: store);
    await app.load();
    await app.startGuest();
    addTearDown(app.dispose);
    Future<void> win(AppSession a, RemotePack pack) async {
      final campaign = pack.content.campaign(),
          launch = a.beginJourney(
            pack.content.campaign(),
            pack.content.campaign().startLevelId,
          );
      var state = GameState.initial(
        configuration: launch.attempt.configuration,
        sessionId: launch.attempt.sessionId,
      );
      state = const GameEngine()
          .execute(state, StartGame(sessionId: state.sessionId))
          .state;
      for (final step in pack.content.entries.single.level.certificate.steps) {
        final r = const GameEngine().execute(
          state,
          decodeGameCommand({
            ...Map<String, Object?>.from(step['command'] as Map),
            'session': state.sessionId.value,
            'version': state.version,
          }, state),
        );
        expect(r.isApplied, true);
        state = r.state;
      }
      expect(state.status, GameSessionStatus.won);
      await a.saveJourney(launch, state);
      expect(
        campaign.completed(a.journeyProgress(campaign), campaign.levels.single),
        true,
      );
    }

    await win(app, cached);
    final wallet = app.playerProgression.wallet.balance,
        xp = app.playerProgression.xp;
    final reloaded = AppSession(store: store);
    await reloaded.load();
    addTearDown(reloaded.dispose);
    await win(reloaded, (await repo.cached())!);
    expect(reloaded.playerProgression.wallet.balance, wallet);
    expect(reloaded.playerProgression.xp, xp);
    await expectLater(repo.open(item), throwsA(isA<TimeoutException>()));
    expect((await repo.cached())!.id, id);
    prefs.values[RemoteContentRepository.cacheKey] = '{}';
    await expectLater(repo.cached(), throwsFormatException);
  });
  test(
    'same known immutable id cannot change even with a newly valid certificate',
    () async {
      final a = jsonEncode(fixturePack()), b = jsonEncode(fixturePack(seed: 4));
      var payload = a;
      final repo = RemoteContentRepository(
        preferences: MemoryPreferences(),
        http: RemoteConfigHttp(
          base: 'http://127.0.0.1:8089',
          client: MockClient(
            (r) async => http.Response(
              jsonEncode({
                'id': id,
                'digest': contentChecksum(payload),
                'payload': payload,
              }),
              200,
            ),
          ),
        ),
      );
      addTearDown(repo.close);
      await repo.open(RemoteContentItem(id, contentChecksum(a), 1));
      payload = b;
      await expectLater(
        repo.open(RemoteContentItem(id, contentChecksum(b), 1)),
        throwsFormatException,
      );
      expect(
        (await repo.cached())!.content.entries.single.contentFingerprint,
        RemotePack.parse(a).content.entries.single.contentFingerprint,
      );
    },
  );
  test(
    'a verified online download repairs corrupt cache metadata for the same id',
    () async {
      final payload = jsonEncode(fixturePack()), prefs = MemoryPreferences();
      final wire = {
        'id': id,
        'digest': contentChecksum(payload),
        'payload': payload,
      };
      prefs.values[RemoteContentRepository.cacheKey] = jsonEncode({
        ...wire,
        'digest': '0' * 64,
      });
      final repo = RemoteContentRepository(
        preferences: prefs,
        http: RemoteConfigHttp(
          base: 'http://127.0.0.1:8089',
          client: MockClient((r) async => http.Response(jsonEncode(wire), 200)),
        ),
      );
      addTearDown(repo.close);
      final opened = await repo.open(
        RemoteContentItem(id, contentChecksum(payload), 1),
      );
      expect(opened.cached, true);
      expect((await repo.cached())!.id, id);
    },
  );
}
