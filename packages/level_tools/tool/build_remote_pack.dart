import 'dart:convert';
import 'dart:io';

import 'package:game_content/remote_pack.dart';
import 'package:game_core/game_core.dart';

/// Usage: dart run tool/build_remote_pack.dart recipes.json output.json
/// Input: {"id":"<new UUID v4>","recipes":[{"key":"first","recipe":{"seed":3,"cargo":3,"layers":1,"colors":1}}]}
/// Output contains a replayable certificate; never auto-publishes or overwrites.
void main(List<String> args) {
  try {
    if (args.length != 2)
      throw const FormatException('Expected input and output files');
    final input = File(args[0]), output = File(args[1]);
    if (input.lengthSync() > 16384 || output.existsSync())
      throw const FormatException('Input limit or output exists');
    final raw = jsonDecode(input.readAsStringSync());
    if (raw is! Map ||
        raw.length != 2 ||
        !RemotePack.validId(raw['id']) ||
        raw['recipes'] is! List)
      throw const FormatException('Recipe envelope');
    final id = raw['id'] as String, rows = raw['recipes'] as List;
    if (rows.isEmpty || rows.length > RemotePack.maximumLevels)
      throw const FormatException('Recipe count');
    final entries = <Map<String, Object?>>[], keys = <String>{};
    for (final row in rows) {
      if (row is! Map ||
          row.length != 2 ||
          !RemotePack.validKey(row['key']) ||
          row['recipe'] is! Map)
        throw const FormatException('Recipe row');
      final key = row['key'] as String;
      if (!keys.add(key)) throw const FormatException('Duplicate key');
      final recipe = <String, Object?>{
        'attempts': 1,
        'strategy': 'greedy',
        'maxDepth': 128,
        'maxVisited': 6000,
        'maxExpanded': 2000,
        'maxBytes': 64000000,
        ...Map<String, Object?>.from(row['recipe'] as Map),
        'namespace': 'remote-v1/$id/$key/',
      };
      final result = const ProceduralLevelGenerator().generate(
        RemotePack.validateRecipe(id, key, recipe),
      );
      final level = result.level;
      if (level == null)
        throw const FormatException(
          'No verified solution within recipe budget',
        );
      final encoded = level.toJson()..remove('state');
      final cert = encoded['certificate'] as Map;
      cert['steps'] = [
        for (final s in level.certificate.steps) {'command': s['command']},
      ];
      entries.add({
        'key': key,
        'profile': recipe['mechanic'] ?? recipe['profile'] ?? 'ordinary',
        'status': 'verified',
        'recipe': recipe,
        'level': encoded,
      });
    }
    final payload = jsonEncode({'schema': 1, 'id': id, 'entries': entries});
    RemotePack.parse(payload);
    output.writeAsStringSync(payload, flush: true);
    stdout.writeln('Verified remote pack written; no publication performed.');
  } catch (_) {
    stderr.writeln(
      'Remote pack generation/validation rejected. Check recipe, bounds and output path.',
    );
    exitCode = 1;
  }
}
