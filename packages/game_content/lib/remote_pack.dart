import 'dart:convert';

import 'package:game_core/game_core.dart';

import 'content_pack.dart';
import 'recipe.dart';

/// A small immutable downloadable campaign using the already shipped generator,
/// not executable code, assets, a new rule engine, or an online score source.
/// A new package gets a new UUID; an existing level/version is never replaced.
final class RemotePack {
  RemotePack._(this.id, this.content);
  static const maximumBytes = 120000;
  static const maximumLevels = 3;
  static final _id = RegExp(
    r'^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$',
  );
  static final _key = RegExp(r'^[a-z0-9][a-z0-9-]{0,15}$');
  static bool validId(Object? v) => v is String && _id.hasMatch(v);
  static bool validKey(Object? v) => v is String && _key.hasMatch(v);
  final String id;
  final ContentPack content;

  static GenerationConfiguration validateRecipe(
    String id,
    String key,
    Map<String, Object?> recipe,
  ) {
    if (!validId(id) ||
        !validKey(key) ||
        recipe['namespace'] != 'remote-v1/$id/$key/') {
      throw const FormatException('Invalid remote namespace');
    }
    // Limit the v1 wire contract, not the existing generator or bundled levels.
    // No custom shapes, tactical search or arbitrary input to the renderer.
    const ranges = <String, (int, int)>{
      'schema': (1, 1),
      'seed': (0, 1000000),
      'cargo': (1, 24),
      'maximumCargo': (1, 24),
      'layers': (1, 5),
      'attempts': (1, 3),
      'moveLimit': (1, 256),
      'maxVisited': (1, 10000),
      'maxExpanded': (1, 2000),
      'maxDepth': (1, 256),
      'maxBytes': (1, 64000000),
      'verticalPercent': (0, 100),
      'minimumGraphDepth': (0, 4),
      'maximumDirectBlockers': (1, 24),
      'minimumShipUnits': (1, 48),
      'maximumShipUnits': (1, 48),
      'storageCapacity': (0, 24),
      'retrievals': (0, 24),
      'timeMilliseconds': (1000, 3600000),
      'colors': (1, 3),
      'categories': (1, 2),
    };
    for (final e in recipe.entries) {
      final range = ranges[e.key], value = e.value;
      if (range != null) {
        if (value is! int || value < range.$1 || value > range.$2)
          throw const FormatException('Recipe limit');
      } else if (e.key == 'namespace') {
        // Checked above.
      } else if (e.key == 'profile') {
        if (!const {'normal', 'narrow', 'dense', 'irregular'}.contains(value))
          throw const FormatException('Recipe profile');
      } else if (e.key == 'mechanic') {
        if (!GenerationMechanic.values.any((m) => m.name == value))
          throw const FormatException('Recipe mechanic');
      } else if (e.key == 'strategy') {
        if (value != 'greedy') throw const FormatException('Recipe strategy');
      } else if (e.key == 'tactical') {
        if (value != false)
          throw const FormatException('Tactical remote recipes not supported');
      } else if (e.key == 'storageTutorial') {
        if (value is! bool) throw const FormatException('Recipe flag');
      } else if (e.key == 'minimumFillRatio' || e.key == 'maximumFillRatio') {
        if (value is! num || !value.isFinite || value < 0 || value > 1)
          throw const FormatException('Recipe ratio');
      } else {
        throw const FormatException('Unsupported remote recipe field');
      }
    }
    if (!recipe.containsKey('cargo') || !recipe.containsKey('seed'))
      throw const FormatException('Recipe requires cargo and seed');
    return generationRecipe(recipe);
  }

  factory RemotePack.parse(String payload) {
    if (utf8.encode(payload).length > maximumBytes)
      throw const FormatException('Pack byte limit');
    final raw = jsonDecode(payload);
    final pending = <(Object?, int)>[(raw, 0)];
    var nodes = 0;
    while (pending.isNotEmpty) {
      final (value, depth) = pending.removeLast();
      if (++nodes > 20000 ||
          depth > 12 ||
          (value is String && value.length > 65536))
        throw const FormatException('Pack structure limit');
      if (value is Map) {
        for (final e in value.entries) {
          if (e.key is! String || (e.key as String).length > 128)
            throw const FormatException('Pack key limit');
          pending.add((e.value, depth + 1));
        }
      }
      if (value is List) {
        for (final e in value) {
          pending.add((e, depth + 1));
        }
      }
    }
    if (raw is! Map ||
        raw.length != 3 ||
        raw['schema'] != 1 ||
        !validId(raw['id']) ||
        raw['entries'] is! List)
      throw const FormatException('Pack envelope');
    final id = raw['id'] as String, rows = raw['entries'] as List;
    if (rows.isEmpty || rows.length > maximumLevels)
      throw const FormatException('Pack level count');
    final entries = <ContentEntry>[],
        keys = <String>{},
        structures = <String>{};
    for (final row in rows) {
      if (row is! Map ||
          !validKey(row['key']) ||
          row['status'] != 'verified' ||
          row['recipe'] is! Map ||
          row['level'] is! Map ||
          row['profile'] is! String ||
          (row['profile'] as String).length > 32 ||
          row.keys.any(
            (k) => !const {
              'key',
              'profile',
              'tutorial',
              'recipe',
              'status',
              'level',
            }.contains(k),
          ))
        throw const FormatException('Pack entry');
      final key = row['key'] as String;
      if (!keys.add(key)) throw const FormatException('Duplicate pack key');
      final recipe = Map<String, Object?>.from(row['recipe'] as Map);
      validateRecipe(id, key, recipe);
      final level = row['level'] as Map;
      if (level.containsKey('state') ||
          level['attempt'] is! int ||
          (level['attempt'] as int) < 0 ||
          (level['attempt'] as int) > 2 ||
          level['certificate'] is! Map ||
          level['difficulty'] is! Map ||
          level['structure'] is! String)
        throw const FormatException('Pack level');
      final certificate = level['certificate'] as Map,
          steps = certificate['steps'];
      if (steps is! List ||
          steps.isEmpty ||
          steps.length > 128 ||
          certificate['finiteHorizon'] != false ||
          certificate['levelVersion'] != 1 ||
          certificate['budget'] is! Map)
        throw const FormatException('Pack witness');
      final budget = certificate['budget'] as Map;
      for (final e in {
        'visited': 10000,
        'expanded': 2000,
        'depth': 256,
        'bytes': 64000000,
      }.entries) {
        final value = budget[e.key];
        if (value is! int || value <= 0 || value > e.value)
          throw const FormatException('Witness budget');
      }
      // Strictly limit witness nesting and size before invoking Core. A remote
      // pack does not carry saved game snapshots or restore/checkpoint commands.
      for (final step in steps) {
        if (step is! Map ||
            step['command'] is! Map ||
            utf8.encode(jsonEncode(step)).length > 8192)
          throw const FormatException('Witness step');
        final command = step['command'] as Map;
        if (command.keys.any(
              (k) => const {
                'checkpoint',
                'snapshot',
                'state',
                'restore',
              }.contains(k),
            ) ||
            const {'restore', 'checkpoint'}.contains(command['kind']))
          throw const FormatException('Unsupported witness command');
      }
      final entry = ContentEntry.fromJson(Map<String, Object?>.from(row));
      if (!entry.level.configuration.id.value.startsWith(
            'remote-v1/$id/$key/',
          ) ||
          !structures.add(entry.level.structuralFingerprint))
        throw const FormatException('Pack identity or duplicate structure');
      entries.add(entry);
    }
    return RemotePack._(
      id,
      ContentPack(
        id: 'remote-v1/$id',
        version: 1,
        economyVersion: 1,
        entries: entries,
      ),
    );
  }
}
