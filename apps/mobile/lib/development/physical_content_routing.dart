import 'package:game_core/game_core.dart';

import 'dense_arena_levels.dart';
import 'journey_campaign.dart';
import 'physical_development_content.dart';
import 'physical_production_campaign.dart';
import 'physical_production_manifest.g.dart';

/// Default to the compiled release candidate only after the offline build
/// step. Explicit false still selects legacy content; no save migration.
abstract final class PhysicalContentRouting {
  static const candidateEnabledByBuild = bool.fromEnvironment(
    'PHYSICAL_PRODUCTION_CANDIDATE',
    defaultValue: physicalProductionManifestJson != '',
  );
  static JourneyCampaign get _candidateCampaign =>
      PhysicalProductionCampaign.catalog;
  static final _previousCandidateEndless =
      PhysicalDevelopmentContent.advancedDynamicEndless();
  static final _candidateEndless =
      PhysicalAdvancedDynamicEndlessDevelopment.configuration(
        variedWaves: true,
      );
  static const denseEndlessEnabledByBuild = bool.fromEnvironment(
    'PHYSICAL_DENSE_ENDLESS',
    defaultValue: true,
  );
  static final _denseEndless =
      PhysicalAdvancedDynamicEndlessDevelopment.configuration(
        variedWaves: true,
        denseWaves: true,
      );
  static final _candidateLevels = <EntityId, DenseArenaLevel>{};

  static JourneyCampaign campaign({
    bool candidateEnabled = candidateEnabledByBuild,
  }) => candidateEnabled
      ? _candidateCampaign
      : JourneyDevelopmentCampaign.catalog;

  static DenseArenaLevel journeyLevel(
    EntityId id, {
    bool candidateEnabled = candidateEnabledByBuild,
  }) {
    if (!candidateEnabled) return JourneyDevelopmentCampaign.level(id);
    final entry = _candidateCampaign.level(id);
    if (entry == null) throw ArgumentError('Unknown physical candidate level');
    final cached = _candidateLevels.remove(id);
    if (cached != null) {
      _candidateLevels[id] = cached;
      return cached;
    }
    final level = PhysicalDevelopmentContent.level(entry.buildConfiguration());
    // Only visual layouts are evicted, not immutable campaign configuration.
    // Repeated visits remain deterministic; avoid retaining all arena layouts.
    if (_candidateLevels.length >= 4) {
      _candidateLevels.remove(_candidateLevels.keys.first);
    }
    _candidateLevels[id] = level;
    return level;
  }

  static GameConfiguration endless({
    required int paidHintLimit,
    bool candidateEnabled = candidateEnabledByBuild,
    bool denseEnabled = denseEndlessEnabledByBuild,
    bool resume = false,
    Object? snapshot,
  }) {
    if (!resume && candidateEnabled)
      return denseEnabled ? _denseEndless : _candidateEndless;
    // Resume routing is independent of the flag: old runs remain readable
    // in a candidate build, and candidate runs in an ordinary build. Actual
    // hydration still checks owner, seed, versions, policy and canonical state.
    if (resume &&
        snapshot is Map &&
        snapshot['provider'] is String &&
        ((snapshot['provider'] as String).endsWith('-procedural-v1') ||
            (snapshot['provider'] as String).endsWith(
              '-procedural-v1-varied-v1',
            ) ||
            (snapshot['provider'] as String).endsWith(
              '-procedural-v1-varied-v1-dense-v1',
            ))) {
      final name = snapshot['provider'] as String;
      final c = name.endsWith('-dense-v1')
          ? _denseEndless
          : name.endsWith('-varied-v1')
          ? _candidateEndless
          : _previousCandidateEndless;
      final p = c.endless!;
      if (snapshot['provider'] != p.provider.id ||
          snapshot['configuration'] != p.id ||
          snapshot['seed'] != p.seed ||
          snapshot['version'] != p.version ||
          snapshot['providerVersion'] != p.provider.version) {
        throw ArgumentError('Unknown physical candidate save identity');
      }
      return c;
    }
    return EndlessDevelopment.configuration(
      assistance: EndlessDevelopment.assistance(paidHintLimit: paidHintLimit),
    );
  }
}
