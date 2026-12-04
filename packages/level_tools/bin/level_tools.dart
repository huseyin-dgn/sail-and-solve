import 'dart:convert';
import 'dart:io';

import 'package:game_content/beta_data.dart';
import 'package:game_content/beta_pack.dart';
import 'package:game_content/game_content.dart';
import 'package:game_core/game_core.dart';
import 'package:level_tools/level_tools.dart';

void main(List<String> args) {
  try {
    if (args.isEmpty)
      throw ArgumentError(
        'generate|solve|verify|alternatives --config file --out file [--batch count]',
      );
    final options = <String, String>{};
    for (var i = 1; i < args.length; i += 2) {
      if (i + 1 >= args.length || !args[i].startsWith('--'))
        throw ArgumentError('Expected --option value');
      options[args[i].substring(2)] = args[i + 1];
    }
    if (['pack-report', 'verify-pack', 'export-beta'].contains(args.first)) {
      final pack = loadBetaPack();
      final value = args.first == 'export-beta'
          ? betaPackJson
          : jsonEncode(pack.report());
      if (options['out'] == null) {
        stdout.writeln(value);
      } else {
        File(options['out']!).writeAsStringSync('$value\n');
      }
      return;
    }
    final input = options['config'] == null
        ? <String, Object?>{}
        : Map<String, Object?>.from(
            jsonDecode(File(options['config']!).readAsStringSync()) as Map,
          );
    final recipe = Map<String, Object?>.from(input['recipe'] as Map? ?? input);
    for (final key in [
      'seed',
      'cargo',
      'layers',
      'maxExpanded',
      'maxVisited',
      'maxDepth',
      'maxBytes',
    ]) {
      if (options[key] != null) recipe[key] = int.parse(options[key]!);
    }
    for (final key in ['profile', 'mechanic', 'strategy']) {
      if (options[key] != null) recipe[key] = options[key];
    }
    final batch = int.parse(options['batch'] ?? '1');
    if (batch <= 0 || batch > 100) throw ArgumentError('Batch must be 1..100');
    final outputs = <Object?>[];
    for (var i = 0; i < batch; i++) {
      final item = {...recipe, 'seed': (recipe['seed'] as int? ?? 1) + i};
      final result = const ProceduralLevelGenerator().generate(
        generationRecipe(item),
      );
      final level = result.level;
      final data = <String, Object?>{
        'recipe': item,
        'status': result.status.name,
        'attempts': result.attempts,
        'microseconds': result.microseconds,
        'detail': result.detail,
      };
      if (level != null) {
        VerifiedContentRegistry().register(level);
        final ready = GameState.initial(
          configuration: level.configuration,
          sessionId: EntityId('generated-${level.seed}'),
        );
        final state = const GameEngine()
            .execute(ready, StartGame(sessionId: ready.sessionId))
            .state;
        switch (args.first) {
          case 'generate' || 'solve':
            data['level'] = level.toJson();
          case 'verify':
            final exported = input['level'] as Map?;
            if (exported == null ||
                exported['schema'] != 1 ||
                exported['generator'] != 1 ||
                exported['contentVersion'] != 1) {
              throw ArgumentError('Unsupported exported level version');
            }
            final certificate = (input['level'] as Map?)?['certificate'];
            data['verified'] = verifySolutionCertificate(certificate, state);
            if (data['verified'] != true) exitCode = 1;
          case 'alternatives':
            data['alternatives'] = const PuzzleSolver()
                .analyzeFirstActions(
                  state,
                  budget: generationRecipe(item).solverBudget,
                )
                .map((b) => b.toJson())
                .toList();
          default:
            throw ArgumentError('Unknown command');
        }
      } else {
        exitCode = 1;
      }
      outputs.add(data);
    }
    final json = jsonEncode(batch == 1 ? outputs.single : outputs);
    if (options['out'] == null) {
      stdout.writeln(json);
    } else {
      File(options['out']!).writeAsStringSync('$json\n');
    }
  } catch (error) {
    stderr.writeln(
      jsonEncode({'status': 'invalidInput', 'detail': error.toString()}),
    );
    exitCode = 2;
  }
}
