import 'package:flutter/widgets.dart';
import 'package:game_core/game_core.dart';

import '../../development/journey_campaign.dart';
import '../../development/physical_content_routing.dart';
import '../journey/journey_geography.dart';
import 'prototype_l10n.dart';

/// A display-only index. Never builds configurations or changes saved IDs.
abstract final class GameplayLevelTitle {
  static final _levels = <EntityId, JourneyLevel>{
    for (final level in JourneyDevelopmentCampaign.catalog.levels)
      level.id: level,
    for (final level in PhysicalContentRouting.campaign(
      candidateEnabled: true,
    ).levels)
      level.id: level,
  };
  static final _locations = {
    for (final region in journeyRegions)
      for (final location in region.locations) location.id: location,
  };

  static String resolve(
    BuildContext context,
    GameState state, {
    String? fallback,
  }) {
    final title = parts(context, state, fallback: fallback);
    return [title.name, if (title.badge != null) title.badge].join(' · ');
  }

  static ({String name, String? badge}) parts(
    BuildContext context,
    GameState state, {
    String? fallback,
  }) {
    final p = PrototypeL10n(context);
    if (state.mode == GameMode.endless) {
      return (
        name: 'Endless',
        badge: '${p.tr ? 'Aşama' : 'Stage'} ${state.runtime.stage + 1}',
      );
    }
    final level = _levels[state.configuration.id];
    if (level != null) {
      final name =
          _locations[journeyLevelLocations[level.id.value]]?.name.resolve(
            p.tr,
          ) ??
          p.t(level.nameKey);
      return (
        name: name,
        badge: '${p.tr ? 'Bölüm' : 'Level'} ${level.order + 1}',
      );
    }
    // Developer fixtures do not all have a campaign entry. Do not invent an
    // ordinal, or leak their technical identifiers into a player-facing HUD.
    if (fallback != null &&
        !RegExp(
          r'\b(GC[- ]?\d+|PRO[- ]?\d+|development|geliştirme)\b',
          caseSensitive: false,
        ).hasMatch(fallback))
      return (name: fallback, badge: null);
    return (name: p.tr ? 'Liman yükleme' : 'Harbor loading', badge: null);
  }
}
