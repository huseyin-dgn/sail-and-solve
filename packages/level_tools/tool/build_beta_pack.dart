import 'dart:convert';
import 'dart:io';

import 'package:game_content/content_pack.dart';
import 'package:game_content/game_content.dart';
import 'package:level_tools/level_tools.dart';

void main() {
  final directory = Directory('../game_content/beta')
    ..createSync(recursive: true);
  final manifest = <Map<String, Object?>>[],
      accepted = <Map<String, Object?>>[];
  final structures = <String>{};
  final recipes = <String, Map<String, Object?>>{
    'basic': {'seed': 3, 'cargo': 3, 'layers': 1, 'colors': 1},
    'sizes': {'seed': 4, 'cargo': 5, 'layers': 1},
    'storage-fifo': {
      'seed': 6,
      'cargo': 4,
      'layers': 4,
      'colors': 2,
      'storageTutorial': true,
    },
    for (var n = 0; n < 4; n++)
      'tactical$n': {'seed': 7 + n, 'cargo': 3, 'layers': 2, 'tactical': true},
    for (final m in GenerationMechanic.values.where(
      (m) => m != GenerationMechanic.ordinary,
    ))
      for (var n = 0; n < 2; n++)
        '${m.name}$n': {
          'seed': 6 + n,
          'cargo': 4 + n * 2,
          'layers': 2,
          'mechanic': m.name,
        },
    for (var n = 0; n < 16; n++)
      'arena$n': {
        'seed': 20 + n,
        'cargo': 6 + n,
        'layers': 2 + n % 4,
        'profile': ['normal', 'narrow', 'irregular', 'dense'][n % 4],
      },
    for (final n in [30, 48, 96, 108])
      'large$n': {
        'seed': 2,
        'cargo': n,
        'layers': n >= 96 ? 5 : 4,
        'maxBytes': 128000000,
        'maxDepth': 500,
      },
  };
  final registry = VerifiedContentRegistry();
  for (final e in recipes.entries) {
    final recipe = <String, Object?>{
      ...e.value,
      'namespace': 'beta-v1/${e.key}/',
      'attempts': 1,
      'maxExpanded': 2000,
      'maxVisited': 6000,
      'maxBytes': 128000000,
      'maxDepth': 500,
    };
    final result = const ProceduralLevelGenerator().generate(
      generationRecipe(recipe),
    );
    final level = result.level;
    final duplicate =
        level != null && !structures.add(level.structuralFingerprint);
    manifest.add({
      'key': e.key,
      'recipe': recipe,
      'status': duplicate ? 'duplicate' : result.status.name,
      'detail': result.detail,
      'expanded': result.solver?.expanded,
      'bytes': result.solver?.bytes,
    });
    if (level == null || duplicate) continue;
    registry.register(level);
    final encoded = level.toJson()..remove('state');
    final certificate = encoded['certificate'] as Map;
    certificate['steps'] = [
      for (final step in level.certificate.steps) {'command': step['command']},
    ];
    accepted.add({
      'key': e.key,
      'profile': e.key.startsWith('tactical')
          ? 'tactical'
          : recipe['mechanic'] ?? recipe['profile'] ?? 'ordinary',
      'tutorial': e.key == 'basic'
          ? ['sendCargo']
          : e.key == 'sizes'
          ? ['cargoSizes']
          : [],
      'recipe': recipe,
      'status': 'verified',
      'level': encoded,
    });
    stdout.writeln('${e.key}: verified');
  }
  const lessons = [
    'basic',
    'tactical0',
    'sizes',
    'arena0',
    'arena1',
    'storage-fifo',
    'future0',
    'consequence0',
    'linked0',
    'balance0',
    'transformation0',
    'linkedFuture0',
  ];
  int order(Map<String, Object?> e) {
    final i = lessons.indexOf(e['key'] as String);
    return i < 0 ? 100 + manifest.indexWhere((m) => m['key'] == e['key']) : i;
  }

  accepted.sort((a, b) => order(a).compareTo(order(b)));
  final pack = ContentPack(
    id: 'journey-beta-v1',
    version: 1,
    economyVersion: 1,
    entries: accepted.map(ContentEntry.fromJson),
  );
  File('${directory.path}/manifest.json').writeAsStringSync(
    jsonEncode({'schema': 1, 'entries': manifest, ...pack.report()}),
  );
  File('../game_content/lib/beta_data.dart').writeAsStringSync(
    'const String betaPackJson = ${jsonEncode(jsonEncode(accepted)).replaceAll(r'$', r'\$')};\n',
  );
  stdout.writeln(
    'Accepted ${accepted.length}/${recipes.length}, unique ${structures.length}',
  );
}
