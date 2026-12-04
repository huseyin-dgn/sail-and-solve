import 'dart:convert';
import 'dart:io';

import 'package:game_content/game_content.dart';
import 'package:level_tools/level_tools.dart';

/// Small, explicitly development-only pack. Unverified large candidates appear
/// in the manifest with their true status and are never registered/exported.
void main(List<String> args) {
  final directory = Directory(args.single)..createSync(recursive: true);
  final recipes = <String, Map<String, Object?>>{
    'tutorial': {'seed': 3, 'cargo': 4, 'layers': 1},
    'tactical': {'seed': 7, 'cargo': 3, 'layers': 2, 'tactical': true},
    'narrow': {'seed': 2, 'cargo': 6, 'layers': 3, 'profile': 'narrow'},
    'dense': {'seed': 2, 'cargo': 12, 'layers': 4, 'profile': 'dense'},
    'irregular': {'seed': 2, 'cargo': 6, 'layers': 3, 'profile': 'irregular'},
    for (final m in GenerationMechanic.values.where(
      (m) => m != GenerationMechanic.ordinary,
    ))
      m.name: {'seed': 6, 'cargo': 4, 'layers': 2, 'mechanic': m.name},
    'large30': {'seed': 2, 'cargo': 30, 'layers': 3, 'attempts': 1},
    'large48': {
      'seed': 2,
      'cargo': 48,
      'layers': 4,
      'attempts': 1,
      'maxBytes': 96000000,
    },
    'capacity96': {'seed': 2, 'cargo': 96, 'layers': 4, 'attempts': 1},
  };
  final registry = VerifiedContentRegistry(),
      manifest = <Map<String, Object?>>[];
  for (final e in recipes.entries) {
    final r = const ProceduralLevelGenerator().generate(
      generationRecipe(e.value),
    );
    manifest.add({
      'name': e.key,
      'recipe': e.value,
      'status': r.status.name,
      'microseconds': r.microseconds,
      'attempts': r.attempts,
      'visited': r.solver?.visited,
      'expanded': r.solver?.expanded,
      'estimatedBytes': r.solver?.bytes,
      'detail': r.detail,
    });
    if (r.level != null) {
      registry.register(r.level!);
      File('${directory.path}/${e.key}.json').writeAsStringSync(
        jsonEncode({
          'recipe': e.value,
          'status': r.status.name,
          'level': r.level!.toJson(),
        }),
      );
    } else {
      final obsolete = File('${directory.path}/${e.key}.json');
      if (obsolete.existsSync()) obsolete.deleteSync();
    }
  }
  // The application campaign is deliberately untouched.
  File('${directory.path}/manifest.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert({
      'schema': 1,
      'status': 'development',
      'generator': 1,
      'registeredDevelopmentLevels': registry.levels.length,
      'entries': manifest,
    }),
  );
  stdout.writeln(
    'Development pack: ${manifest.where((e) => e['status'] == 'verified').length}/${manifest.length} verified',
  );
}
