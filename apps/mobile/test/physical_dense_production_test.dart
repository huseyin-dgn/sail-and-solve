import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/development/physical_production_campaign.dart';

void main() {
  test(
    'compiled Journey appends four dense levels and preserves prefix ordering',
    () {
      final campaign = PhysicalProductionCampaign.catalog;
      expect(campaign.version, 3);
      expect(campaign.levels, hasLength(28));
      final entries = PhysicalProductionCampaign.extension.skip(20).toList();
      expect(entries, hasLength(4));
      expect(entries.map((e) => e.recipe.wagonFlow).toSet(), {1, 2});
      expect(entries.map((e) => e.recipe.layoutVariant).toSet(), {1, 2});
      for (var i = 0; i < entries.length; i++) {
        final entry = entries[i];
        final level = campaign.levels[24 + i];
        expect(level.id, entry.configuration.id);
        expect(level.unlockAfter, campaign.levels[23 + i].id);
        expect(level.solutionVerified, isTrue);
        final arena = PhysicalContentRouting.journeyLevel(
          level.id,
          candidateEnabled: true,
        );
        expect(arena.layout.placements, hasLength(29));
        expect(
          arena.configuration.initialTransfer.yard.trains.expand(
            (t) => t.wagons,
          ),
          hasLength(4),
        );
      }
    },
  );

  test(
    'dense Endless is separately selectable and restores independent of flag',
    () {
      final old = PhysicalContentRouting.endless(
        paidHintLimit: 0,
        candidateEnabled: true,
        denseEnabled: false,
      );
      final dense = PhysicalContentRouting.endless(
        paidHintLimit: 0,
        candidateEnabled: true,
        denseEnabled: true,
      );
      expect(dense.endless!.id, isNot(old.endless!.id));
      expect(dense.initialCargoIds, hasLength(12));
      for (final config in [old, dense]) {
        final journal = EndlessJournal(
          initialConfiguration: config,
          sessionId: EntityId('dense-route-${config.endless!.id}'),
        );
        final snapshot = journal.snapshot('owner');
        final routed = PhysicalContentRouting.endless(
          paidHintLimit: 0,
          candidateEnabled: false,
          denseEnabled: false,
          resume: true,
          snapshot: snapshot,
        );
        expect(routed.endless!.id, config.endless!.id);
        expect(
          EndlessJournal.restore(
            snapshot,
            configuration: routed,
            owner: 'owner',
            resumedSessionId: EntityId('dense-route-resumed'),
          ).state.status,
          GameSessionStatus.paused,
        );
      }
    },
  );
}
