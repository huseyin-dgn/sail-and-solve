import 'dart:convert';

import 'package:game_content/remote_pack.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

const id = '46f6b2a1-38af-432c-8c92-7f21e3f64a30';
Map<String, Object?> fixturePack({String packId = id, int seed = 3}) {
  final id = packId;
  const key = 'first';
  final recipe = <String, Object?>{
    'seed': seed,
    'cargo': 3,
    'layers': 1,
    'colors': 1,
    'namespace': 'remote-v1/$id/$key/',
    'attempts': 1,
    'maxDepth': 128,
    'maxVisited': 6000,
    'maxExpanded': 2000,
    'maxBytes': 64000000,
  };
  final generated = const ProceduralLevelGenerator()
      .generate(RemotePack.validateRecipe(id, key, recipe))
      .level!;
  final encoded = generated.toJson()..remove('state');
  final cert = encoded['certificate'] as Map;
  cert['steps'] = [
    for (final s in generated.certificate.steps) {'command': s['command']},
  ];
  return {
    'schema': 1,
    'id': id,
    'entries': [
      {
        'key': key,
        'profile': 'ordinary',
        'recipe': recipe,
        'status': 'verified',
        'level': encoded,
      },
    ],
  };
}

void main() {
  test('real generated remote content independently replays and namespaced campaign is stable', () {
    final raw = fixturePack(),
        a = RemotePack.parse(jsonEncode(raw)),
        b = RemotePack.parse(jsonEncode(raw));
    expect(a.id, id);
    expect(a.content.campaign().id.value, 'remote-v1/$id');
    expect(
      a.content.entries.single.contentFingerprint,
      b.content.entries.single.contentFingerprint,
    );
    expect(
      a.content.entries.single.level.configuration.id.value,
      startsWith('remote-v1/$id/first/'),
    );
    final c = a.content.campaign(),
        p = JourneyProgress(campaignId: c.id, campaignVersion: c.version);
    final attempt = c.begin(p, c.startLevelId, EntityId('remote-test'));
    var state = GameState.initial(
      configuration: attempt.configuration,
      sessionId: attempt.sessionId,
    );
    state = const GameEngine()
        .execute(state, StartGame(sessionId: state.sessionId))
        .state;
    for (final step in a.content.entries.single.level.certificate.steps) {
      final result = const GameEngine().execute(
        state,
        decodeGameCommand({
          ...Map<String, Object?>.from(step['command'] as Map),
          'session': state.sessionId.value,
          'version': state.version,
        }, state),
      );
      expect(result.isApplied, isTrue);
      state = result.state;
    }
    expect(state.status, GameSessionStatus.won);
    expect(
      c.completed(p.record(c, attempt.finish(state)), c.levels.single),
      isTrue,
    );
  });
  test('tampered certificate, namespace, invalid limits and duplicate keys rejected', () {
    final raw = fixturePack(), row = (raw['entries'] as List).single as Map;
    final level = row['level'] as Map;
    expect(
      () => RemotePack.parse(
        jsonEncode({
          ...raw,
          'entries': [row, row],
        }),
      ),
      throwsFormatException,
    );
    expect(
      () => RemotePack.parse(
        jsonEncode({
          ...raw,
          'entries': [
            {
              ...row,
              'recipe': {...(row['recipe'] as Map), 'cargo': 1000},
            },
          ],
        }),
      ),
      throwsFormatException,
    );
    expect(
      () => RemotePack.parse(
        jsonEncode({
          ...raw,
          'entries': [
            {
              ...row,
              'recipe': {
                ...(row['recipe'] as Map),
                'namespace': 'beta-v1/first/',
              },
            },
          ],
        }),
      ),
      throwsFormatException,
    );
    expect(
      () => RemotePack.parse(
        jsonEncode({
          ...raw,
          'entries': [
            {
              ...row,
              'level': {
                ...level,
                'certificate': {
                  ...(level['certificate'] as Map),
                  'final': 'forged',
                },
              },
            },
          ],
        }),
      ),
      throwsA(anyOf(isA<ArgumentError>(), isA<FormatException>())),
    );
  });
  test(
    'remote byte, structure, recipe and certificate bounds precede Core replay',
    () {
      final raw = fixturePack(),
          row = (raw['entries'] as List).single as Map,
          level = row['level'] as Map;
      expect(() => RemotePack.parse(' ' * 120001), throwsFormatException);
      Object nested = 0;
      for (var n = 0; n < 14; n++) {
        nested = [nested];
      }
      expect(
        () => RemotePack.parse(jsonEncode({...raw, 'extra': nested})),
        throwsFormatException,
      );
      for (final change in [
        {'layers': 6},
        {'tactical': true},
        {'colors': 4},
        {'maxVisited': 10001},
        {'unknown': 1},
      ]) {
        expect(
          () => RemotePack.parse(
            jsonEncode({
              ...raw,
              'entries': [
                {
                  ...row,
                  'recipe': {...(row['recipe'] as Map), ...change},
                },
              ],
            }),
          ),
          throwsFormatException,
        );
      }
      final cert = level['certificate'] as Map;
      expect(
        () => RemotePack.parse(
          jsonEncode({
            ...raw,
            'entries': [
              {
                ...row,
                'level': {
                  ...level,
                  'certificate': {
                    ...cert,
                    'steps': List.filled(129, (cert['steps'] as List).first),
                  },
                },
              },
            ],
          }),
        ),
        throwsFormatException,
      );
    },
  );
}
