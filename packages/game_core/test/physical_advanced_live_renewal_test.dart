import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_advanced_endless_test.dart' as advanced;
import 'physical_advanced_renewal_preview_test.dart' as preview;
import 'physical_balance_endless_test.dart' as helpers;

EndlessJournal live({bool manual = false}) => EndlessJournal(
  initialConfiguration: PhysicalAllMechanicsDevelopment.endless(
    manualBalance: manual,
    liveRenewal: true,
  ),
  sessionId: EntityId('advanced-live'),
);

// Commands from the isolated witness use its version and session. A resumed
// run may also have different transformation output IDs (version component).
// Preserve the transformation receipt sequence and output index when rebasing.
GameCommand rebase(Map raw, GameState state) {
  final data = Map<String, Object?>.from(raw);
  data['session'] = state.sessionId.value;
  data['version'] = state.version;
  final cargo = data['cargo'];
  if (cargo is String &&
      cargo.startsWith('ct/') &&
      state.transfer.locate(EntityId(cargo)) == null) {
    final suffix = cargo.split('/').skip(2).join('/');
    data['cargo'] = state.transfer.allCargo
        .singleWhere(
          (x) =>
              x.id.value.startsWith('ct/') &&
              x.id.value.split('/').skip(2).join('/') == suffix,
        )
        .id
        .value;
  }
  return decodeGameCommand(data, state);
}

(EndlessJournal, PhysicalAdvancedRenewalPlan) admitted({bool manual = false}) {
  final control = preview.run(manual: manual);
  preview.untilLastGroup(control);
  final proposed = const PhysicalAdvancedRenewalPlanner().plan(control.state);
  expect(proposed, isNotNull);
  final plan = proposed!;
  final journal = live(manual: manual);
  replayHistory(control, journal);
  expect(journal.state.runtime.sequence, 1);
  expect(journal.state.runtime.waveRoots, hasLength(2));
  expect(journal.state.configuration.initialCargoIds, hasLength(16));
  expect(journal.state.futureMoves.pending, hasLength(1));
  expect(
    journal.state.transfer.yard.physicalLayoutData,
    plan.transfer.yard.physicalLayoutData,
  );
  expect(journal.state.transfer.fleet.activeShips, hasLength(3));
  expect(journal.state.transfer.fleet.queue.ships, hasLength(1));
  expect(
    journal.state.transfer.transformation!.lineage.initialIds,
    hasLength(16),
  );
  expect(
    journal.state.transfer.transformation!.remainingRights.values.single,
    3,
  );
  expect(
    journal.state.futureMoves.pending.single.members.map(
      (m) => m.balanceReservation!.region,
    ),
    control.state.futureMoves.pending.single.members.map(
      (m) => m.balanceReservation!.region,
    ),
  );
  return (journal, plan);
}

void replayHistory(EndlessJournal source, EndlessJournal target) {
  final history = source.snapshot('owner')['commands'] as List;
  for (final entry in history) {
    final raw = entry['command'] as Map;
    if (raw['kind'] == 'start') continue;
    advanced.apply(target, rebase(raw, target.state));
  }
}

void main() {
  test('live preset is opt-in and independently versioned', () {
    final old = PhysicalAllMechanicsDevelopment.endless();
    final next = live().initialConfiguration;
    expect(next.endless!.provider.id, isNot(old.endless!.provider.id));
    expect(next.id, isNot(old.id));
    expect(next.endless!.activeCargoLimit, 16);
    expect(old.endless!.activeCargoLimit, 8);
    expect(next.endless!.queueLimit, 3);
  });

  for (final manual in [false, true]) {
    test(
      'live admission, replay, checkpoint and settled archive manual=$manual',
      () {
        final (journal, plan) = admitted(manual: manual);
        final replay = helpers.restore(
          journal,
          jsonDecode(jsonEncode(journal.snapshot('owner'))),
        );
        journal.compact();
        expect(journal.lastCompactionError, isNull);
        final snapshot = jsonDecode(jsonEncode(journal.snapshot('owner')));
        expect(snapshot['schema'], 2);
        final checkpoint = helpers.restore(journal, snapshot);
        for (final r in [journal, replay, checkpoint]) {
          expect(r.state.runtime.waveRoots, hasLength(2));
          expect(
            r.state.futureMoves.pending.single.members.map(
              (m) => m.balanceReservation!.region,
            ),
            plan.futureMoves.pending.single.members.map(
              (m) => m.balanceReservation!.region,
            ),
          );
          for (final step in plan.certificate.steps) {
            advanced.apply(r, rebase(step['command'] as Map, r.state));
            expect(r.state.runtime.waveRoots.length, lessThanOrEqualTo(2));
          }
          expect(r.state.runtime.sequence, 2);
          expect(r.state.runtime.archive.waves, 2);
          expect(r.state.runtime.archive.goals, 16);
          expect(r.state.runtime.archive.shipped, 16);
          expect(r.state.transfer.transformation!.lineage.archivedRecords, 6);
          expect(r.state.futureMoves.nextSequence, 2);
          expect(r.state.futureMoves.operations, isEmpty);
          expect(r.state.runtime.waveRoots, hasLength(1));
          expect(
            r.state.transfer.yard.physicalIndex!.geometry.placements,
            hasLength(8),
          );
          expect(r.state.transfer.fleet.activeShips, hasLength(3));
          expect(
            r.state.transfer.transformation!.remainingRights.values.single,
            3,
          );
          r.compact();
          expect(r.lastCompactionError, isNull);
        }
      },
    );
  }

  test('live admission preserves held bridge cargo and station outputs', () {
    final control = preview.run();
    GameCommand choose(bool Function(GameCommand) predicate) =>
        enumerateLegalActions(
          control.state,
          assistance: false,
          rewinds: false,
        ).commands.firstWhere(predicate);
    advanced.apply(control, advanced.cross(control.state));
    for (final name in ['merge', 'convert']) {
      advanced.apply(
        control,
        choose(
          (c) => c is TransformCargo && c.recipeId == advanced.stable(name),
        ),
      );
      advanced.apply(
        control,
        choose(
          (c) =>
              c is TransferCargo &&
              c.transfer.source.kind == CargoLocationKind.stationOutput &&
              c.transfer.destination.kind == CargoDestinationKind.ship,
        ),
      );
    }
    advanced.apply(control, choose((c) => c is TransferCargoGroup));
    advanced.apply(
      control,
      WaitFutureMove(
        sessionId: control.state.sessionId,
        expectedVersion: control.state.version,
        untilNext: true,
      ),
    );
    advanced.apply(control, advanced.split(control.state));
    final journal = live();
    replayHistory(control, journal);
    expect(journal.state.runtime.waveRoots, hasLength(2));
    final t = journal.state.transfer;
    expect(t.consequence!.cargo, hasLength(1));
    expect(t.transformation!.outputs, hasLength(2));
    expect(t.transformation!.lineage.records, hasLength(3));
    expect(t.yard.remainingCargoCount, 8);
    journal.compact();
    final restored = helpers.restore(
      journal,
      jsonDecode(jsonEncode(journal.snapshot('owner'))),
    );
    expect(
      restored.state.transfer.consequence!.cargo.map((x) => x.cargo.id),
      t.consequence!.cargo.map((x) => x.cargo.id),
    );
    expect(
      restored.state.transfer.transformation!.outputs.map((x) => x.cargo.id),
      t.transformation!.outputs.map((x) => x.cargo.id),
    );
  });

  test('live checkpoint rejects invented rights, delays and root order', () {
    final (journal, _) = admitted();
    journal.compact();
    for (final mode in ['rights', 'delays', 'roots']) {
      final raw = jsonDecode(jsonEncode(journal.snapshot('owner')));
      final checkpoint = raw['checkpoint'];
      if (mode == 'rights') {
        final rights = checkpoint['state']['transformation']['rights'] as Map;
        rights[rights.keys.single] = 99;
      } else if (mode == 'delays') {
        final delays = checkpoint['policy']['future']['delays'] as Map;
        delays[delays.keys.first] = 1;
      } else {
        final roots = checkpoint['state']['endless']['waveRoots'] as List;
        checkpoint['state']['endless']['waveRoots'] = roots.reversed.toList();
      }
      expect(
        () => EndlessJournal.restore(
          raw,
          configuration: journal.initialConfiguration,
          owner: 'owner',
          resumedSessionId: EntityId('bad'),
        ),
        throwsA(isA<EndlessSnapshotException>()),
      );
    }
  });
}
