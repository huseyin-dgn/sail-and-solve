import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/development/physical_production_campaign.dart';
import 'package:mobile/development/physical_production_manifest.g.dart';

void main() {
  test('compiled manifest exactly matches independently certified content', () {
    expect(
      PhysicalProductionCampaign.hasCompiledManifest,
      isTrue,
      reason: 'Run dart run tool/compile_physical_campaign.dart first',
    );
    final watch = Stopwatch()..start();
    final campaign = PhysicalProductionCampaign.catalog;
    expect(campaign.levels, hasLength(24));
    final elapsed = watch.elapsedMilliseconds;
    final fresh = PhysicalProductionCampaign.compileManifest();
    expect(physicalProductionManifestJson, fresh);
    final (base, extension) = PhysicalProductionCampaign.readManifest(fresh);
    final rows = [...base, ...extension];
    for (var i = 0; i < rows.length; i++) {
      final c = campaign.levels[i].buildConfiguration();
      expect(c.id, rows[i].configuration.id);
      expect(
        gameStateFingerprint(physicalEndlessProofState(c)),
        rows[i].fingerprint,
      );
    }
    // ignore: avoid_print
    print(
      'compiled 24-level catalog ms=$elapsed; offline certificate check ms=${watch.elapsedMilliseconds - elapsed}',
    );
  }, timeout: const Timeout(Duration(minutes: 5)));

  test(
    'corrupted compiled configuration fingerprint and recipe fail closed',
    () {
      final source = jsonDecode(physicalProductionManifestJson) as Map;
      final ext = source['extension'] as List;
      final row = ext.first as Map;
      row['fingerprint'] = 'changed';
      expect(
        () => PhysicalProductionCampaign.readManifest(jsonEncode(source)),
        throwsArgumentError,
      );
      final other = jsonDecode(physicalProductionManifestJson) as Map;
      (other['base'] as List).removeLast();
      expect(
        () => PhysicalProductionCampaign.readManifest(jsonEncode(other)),
        throwsArgumentError,
      );
    },
  );

  test(
    'compiled profile is default unless legacy build explicitly selected',
    () {
      const enabled = bool.fromEnvironment(
        'PHYSICAL_PRODUCTION_CANDIDATE',
        defaultValue: true,
      );
      expect(PhysicalContentRouting.candidateEnabledByBuild, enabled);
      final selected = PhysicalContentRouting.campaign();
      if (enabled) expect(selected.levels, hasLength(24));
      expect(
        PhysicalContentRouting.campaign(candidateEnabled: false).id,
        isNot(PhysicalProductionCampaign.catalog.id),
      );
    },
  );

  test('visual cache evicts older layouts without changing geometry', () {
    final catalog = PhysicalProductionCampaign.catalog;
    final id = catalog.levels.first.id;
    final a = PhysicalContentRouting.journeyLevel(id, candidateEnabled: true);
    for (final entry in catalog.levels.skip(1).take(5)) {
      PhysicalContentRouting.journeyLevel(entry.id, candidateEnabled: true);
    }
    final b = PhysicalContentRouting.journeyLevel(id, candidateEnabled: true);
    expect(b, isNot(same(a)));
    expect(b.configuration, same(a.configuration));
    expect(
      b.configuration.initialTransfer.yard.physicalLayoutData,
      a.configuration.initialTransfer.yard.physicalLayoutData,
    );
  });
}
