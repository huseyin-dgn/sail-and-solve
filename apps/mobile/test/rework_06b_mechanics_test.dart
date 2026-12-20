import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/development/physical_production_campaign.dart';

import 'physical_advanced_dynamic_campaign_test.dart' as certified;

EndlessWave productionWave(int number) {
  final recipe = number <= 4
      ? PhysicalAdvancedGenerationRecipe(
          seed: 17,
          stage: number - 1,
          family: const [
            PhysicalAdvancedGenerationFamily.areasOnly,
            PhysicalAdvancedGenerationFamily.areasAndTransformation,
            PhysicalAdvancedGenerationFamily.allFive,
            PhysicalAdvancedGenerationFamily.allSix,
          ][number - 1],
          manualBalance: number >= 3,
        )
      : PhysicalProductionCampaign.extension[number - 5].recipe;
  return const PhysicalAdvancedProceduralGenerator().generate(recipe)!;
}

Object? rewrite(Object? value, Map<String, String> aliases) {
  if (value is String) return aliases[value] ?? value;
  if (value is List) return [for (final v in value) rewrite(v, aliases)];
  if (value is Map) {
    return {
      for (final e in value.entries)
        aliases[e.key] ?? e.key: rewrite(e.value, aliases),
    };
  }
  return value;
}

Map<String, Object?> productionReproduction(int number) {
  final wave = productionWave(number);
  const engine = GameEngine();
  var reference = GameState.initial(
    sessionId: EntityId('06b-$number'),
    configuration: wave.configuration,
  );
  reference = engine
      .execute(reference, StartGame(sessionId: reference.sessionId))
      .state;
  var broken = reference;
  EntityId? stranded;
  final aliases = <String, String>{};
  final replay = <Map<String, Object?>>[];
  String? losingCommand;
  for (final step in wave.physicalCertificate!.steps) {
    final command = certified.rebase(step['command'] as Map, reference);
    if (stranded == null && command is TransformCargo) {
      final choices = const GameQueries().transformations(broken).choices;
      for (final choice in choices) {
        final recipe = broken.configuration.transformation!.recipeById(
          choice.recipeId,
        )!;
        if (recipe.kind != TransformationKind.split) continue;
        final id = choice.sources.keys.single;
        for (final store in broken.transfer.storages) {
          final areas = <EntityId?>[
            if (broken.configuration.consequence?.enabled != true) null,
            ...?broken.configuration.consequence?.areas.map((a) => a.id),
          ];
          for (final area in areas) {
            final move = TransferCargo(
              sessionId: broken.sessionId,
              expectedVersion: broken.version,
              transfer: CargoTransferCommand(
                cargoId: id,
                source: broken.transfer.locate(id)!.address,
                destination: CargoDestination.storage(store.id),
                areaId: area,
                confirmStorage: true,
              ),
            );
            final attempted = engine.execute(broken, move);
            if (attempted.isApplied) {
              final before = jsonEncode(canonicalGameState(broken));
              final advice = const TransformationSafetyQueries().beforeTransfer(
                broken,
                move.transfer,
              );
              expect(
                advice,
                isNotNull,
                reason: 'required raw input must be explained before it is stranded',
              );
              expect(advice!.cargoIds, contains(id));
              expect(jsonEncode(canonicalGameState(broken)), before);
              stranded = id;
              broken = attempted.state;
              replay.add(encodeGameCommand(move));
              break;
            }
          }
          if (stranded != null) break;
        }
        if (stranded != null) break;
      }
    }
    final good = engine.execute(reference, command);
    expect(good.isApplied, isTrue, reason: '$number ${command.runtimeType}');
    reference = good.state;
    if (broken.isTerminal) continue;
    final data = Map<String, Object?>.from(
      rewrite(encodeGameCommand(command), aliases) as Map,
    );
    data['version'] = broken.version;
    try {
      final badCommand = decodeGameCommand(data, broken);
      final before = jsonEncode(canonicalGameState(broken));
      final advice = const TransformationSafetyQueries().beforeCommand(
        broken,
        badCommand,
      );
      expect(jsonEncode(canonicalGameState(broken)), before);
      final result = engine.execute(broken, badCommand);
      if (!result.isApplied) continue;
      if (good.transformation != null && result.transformation != null) {
        final from = good.transformation!.record.outputs;
        final to = result.transformation!.record.outputs;
        for (var i = 0; i < from.length; i++) {
          aliases[from[i].id.value] = to[i].id.value;
        }
      }
      broken = result.state;
      replay.add(encodeGameCommand(badCommand));
      if (broken.status == GameSessionStatus.lost) {
        expect(
          advice?.endsRun,
          isTrue,
          reason:
              'legacy-save defeat must be warned through the actual transition',
        );
        losingCommand = badCommand.runtimeType.toString();
      }
    } on StateError {
      // A certificate reference to an output of the skipped split is absent.
    }
  }
  expect(reference.status, GameSessionStatus.won);
  expect(stranded, isNotNull);
  final result = {
    'level': number,
    'configuration': wave.configuration.id.value,
    'initialFingerprint': wave.physicalCertificate!.initialFingerprint,
    'stranded': stranded!.value,
    'status': broken.status.name,
    'reason': broken.outcome?.reason.name,
    'losingCommand': losingCommand,
    'legalMoves': broken.outcome?.legalMoves.count,
    'wagonRemaining': broken.transfer.yard.remainingCargoCount,
    'commands': replay,
  };
  final folder = Directory('../../build/rework-06b/reproductions')
    ..createSync(recursive: true);
  File('${folder.path}/level-$number.json')
      .writeAsStringSync(jsonEncode(result));
  // ignore: avoid_print
  print(
    jsonEncode(
      {...result}
        ..remove('commands')
        ..remove('initialFingerprint'),
    ),
  );
  expect(broken.status, GameSessionStatus.lost);
  expect(broken.transfer.locate(stranded)!.kind, CargoLocationKind.storage);
  return result;
}

void main() {
  for (final number in [2, 3, 7, 10, 13, 23]) {
    test('production $number reproduces stranded raw cargo independently', () {
      productionReproduction(number);
    });
  }
}
