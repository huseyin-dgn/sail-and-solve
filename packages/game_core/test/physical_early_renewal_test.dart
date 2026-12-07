import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_advanced_endless_test.dart' as advanced;
import 'physical_advanced_live_renewal_test.dart' as live;
import 'physical_advanced_renewal_preview_test.dart' as preview;
import 'physical_balance_endless_test.dart' as helpers;

void main() {
  test(
    'early renewal is a separate opt-in policy; old saves keep their threshold',
    () {
      final old = live.live().initialConfiguration;
      final next = PhysicalAllMechanicsDevelopment.endless(
        liveRenewal: true,
        earlyRenewal: true,
      );
      expect(next.id, isNot(old.id));
      expect(next.endless!.id, isNot(old.endless!.id));
      expect(next.endless!.provider.id, isNot(old.endless!.provider.id));
      expect(
        (next.endless!.provider as PhysicalAdvancedEndlessProvider)
            .partialRefillThreshold,
        5,
      );
      expect(
        (old.endless!.provider as PhysicalAdvancedEndlessProvider)
            .partialRefillThreshold,
        3,
      );
      expect(
        () => PhysicalAllMechanicsDevelopment.endless(earlyRenewal: true),
        throwsArgumentError,
      );
    },
  );

  for (final manual in [false, true]) {
    test(
      'early admission precedes group scheduling and restores correctly manual=$manual',
      () {
        final control = preview.run(manual: manual);
        preview.untilLastGroup(control);
        final journal = EndlessJournal(
          initialConfiguration: PhysicalAllMechanicsDevelopment.endless(
            liveRenewal: true,
            earlyRenewal: true,
            manualBalance: manual,
          ),
          sessionId: EntityId('early-run'),
        );
        final history = control.snapshot('owner')['commands'] as List;
        var admittedBeforeGroup = false;
        for (final entry in history) {
          final raw = entry['command'] as Map;
          if (raw['kind'] == 'start') continue;
          if (journal.state.runtime.sequence == 1) break;
          advanced.apply(journal, live.rebase(raw, journal.state));
          if (journal.state.runtime.sequence == 1) {
            admittedBeforeGroup = journal.state.futureMoves.operations.isEmpty;
          }
        }
        // This authored path must renew before the old group is issued, not
        // merely fall back to the late renewal that the previous profile used.
        expect(journal.state.runtime.sequence, 1);
        expect(journal.state.runtime.waveRoots, hasLength(2));
        expect(journal.state.transfer.fleet.activeShips, hasLength(3));
        expect(
          journal.state.transfer.fleet.queue.ships.length,
          lessThanOrEqualTo(3),
        );
        expect(admittedBeforeGroup, isTrue);
        expect(
          journal.state.transfer.yard.remainingCargoCount,
          lessThanOrEqualTo(13),
        );
        final replay = helpers.restore(
          journal,
          jsonDecode(jsonEncode(journal.snapshot('owner'))),
        );
        expect(
          replay.state.transfer.yard.physicalLayoutData,
          journal.state.transfer.yard.physicalLayoutData,
        );
        journal.compact();
        final compacted = helpers.restore(
          journal,
          jsonDecode(jsonEncode(journal.snapshot('owner'))),
        );
        expect(
          compacted.state.transfer.yard.physicalLayoutData,
          journal.state.transfer.yard.physicalLayoutData,
        );
        expect(compacted.state.runtime.sequence, 1);
      },
    );
  }
}
