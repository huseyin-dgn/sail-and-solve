import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_advanced_endless_test.dart' as advanced;

void main() {
  test(
    'checkpoint interns original and transformed cargo in ship manifests',
    () {
      final r = advanced.run();
      advanced.apply(r, advanced.cross(r.state));
      advanced.apply(r, advanced.split(r.state));
      final outputs = r.state.transfer.transformation!.outputs
          .map((output) => output.cargo.id)
          .toList();
      final ids = [advanced.initial('cross-blue'), ...outputs];
      expect(ids, hasLength(3));
      for (var i = 0; i < ids.length; i++) {
        final s = r.state;
        advanced.apply(
          r,
          TransferCargo(
            sessionId: s.sessionId,
            expectedVersion: s.version,
            transfer: CargoTransferCommand(
              cargoId: ids[i],
              source: s.transfer.locate(ids[i])!.address,
              destination: CargoDestination.ship(advanced.initial('ship-blue')),
              areaId: advanced.stable('area-b'),
            ),
          ),
        );
        r.compact();
        final raw = jsonDecode(jsonEncode(r.snapshot('owner')));
        expect(raw['schema'], 2);
        final restored = EndlessJournal.restore(
          raw,
          configuration: r.initialConfiguration,
          owner: 'owner',
          resumedSessionId: EntityId('identity-restored'),
        );
        final t = restored.state.transfer;
        final lineage = t.transformation!.lineage;
        final kind = i == ids.length - 1
            ? CargoLocationKind.departedShip
            : CargoLocationKind.activeShip;
        for (final id in ids.take(i + 1)) {
          final location = t.locate(id)!;
          expect(location.kind, kind);
          expect(identical(location.cargo, lineage.cargoById[id]), isTrue);
        }
        expect(restored.state.runtime.sequence, 0);
        expect(t.cargoIds, lineage.liveIds);
        expect(r.lastCompactionError, isNull);
      }
    },
  );
}
