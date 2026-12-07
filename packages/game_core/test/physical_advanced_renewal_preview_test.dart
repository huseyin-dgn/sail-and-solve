import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_advanced_endless_test.dart' as advanced;
import 'physical_balance_endless_test.dart' as helpers;

EndlessJournal run({bool manual = false, bool holding = true}) =>
    EndlessJournal(
      initialConfiguration: PhysicalAllMechanicsDevelopment.endless(
        manualBalance: manual,
        holding: holding,
      ),
      sessionId: EntityId('advanced-preview'),
    );

// Delay the linked group until red/blue have departed and the converted gold
// is already loaded. This creates two vacant docks with the old gold reserved.
void untilLastGroup(EndlessJournal journal) {
  for (
    var i = 0;
    i < 16 && journal.state.transfer.yard.remainingCargoCount != 3;
    i++
  ) {
    advanced.apply(journal, advanced.next(journal.state));
  }
  // The last transform may have left its output at the station.
  for (
    var i = 0;
    i < 8 && journal.state.transfer.fleet.departedShips.length != 2;
    i++
  ) {
    advanced.apply(journal, advanced.next(journal.state));
  }
  for (
    var i = 0;
    i < 4 && journal.state.transfer.transformation!.outputs.isNotEmpty;
    i++
  ) {
    advanced.apply(journal, advanced.next(journal.state));
  }
  expect(journal.state.transfer.yard.remainingCargoCount, 3);
  expect(journal.state.transfer.fleet.departedShips.length, 2);
  final group = journal.state.configuration.linkedCargo!.groups.single;
  final commands = enumerateLegalActions(
    journal.state,
    assistance: false,
    rewinds: false,
  ).commands.whereType<TransferCargoGroup>();
  final cmd =
      journal
          .state
          .transfer
          .fleet
          .activeShips
          .single
          .balance!
          .configuration
          .manualPlacement
      ? commands.firstWhere((c) {
          final regions = c.transfer.balanceRegions;
          final ship = journal.state.transfer.fleet.activeShips.single;
          final preview = const GameQueries().previewBalance(
            journal.state,
            c.transfer.assignments,
            areaId: c.transfer.areaId,
            groupId: group.id,
            balanceRegions: regions,
          );
          return preview[ship.id]?.isBalanced == true &&
              regions[group.memberIds.first] != CargoRegion.frontRight;
        })
      : commands.single;
  advanced.apply(journal, cmd);
  expect(journal.state.futureMoves.pending, hasLength(1));
}

void main() {
  test(
    'manual all-five is separately identified and certified in both routes',
    () {
      for (final holding in [false, true]) {
        final old = PhysicalAllMechanicsDevelopment.endless(holding: holding);
        final manual = PhysicalAllMechanicsDevelopment.endless(
          holding: holding,
          manualBalance: true,
        );
        expect(manual.id, isNot(old.id));
        expect(manual.endless!.provider.id, isNot(old.endless!.provider.id));
        final wave = PhysicalAllMechanicsDevelopment.journey(
          holding: holding,
          manualBalance: true,
        );
        final proof = wave.physicalCertificate!;
        expect(
          proof.verify(physicalEndlessProofState(wave.configuration)),
          isTrue,
        );
        final gold = wave.configuration.initialTransfer.fleet.activeShips
            .singleWhere((s) => s.balance != null);
        expect(gold.balance!.configuration.manualPlacement, isTrue);
        expect(
          proof.steps.any(
            (s) => (s['command'] as Map)['balanceRegion'] != null,
          ),
          isTrue,
        );
      }
    },
  );

  test('manual non-cycle reservations survive replay and checkpoint', () {
    final journal = run(manual: true);
    untilLastGroup(journal);
    final op = journal.state.futureMoves.pending.single;
    final regions = op.members
        .map((m) => m.balanceReservation!.region)
        .toList();
    expect(regions.first, isNot(CargoRegion.frontRight));
    final replay = helpers.restore(
      journal,
      jsonDecode(jsonEncode(journal.snapshot('owner'))),
    );
    journal.compact();
    expect(journal.lastCompactionError, isNull);
    final checkpoint = helpers.restore(
      journal,
      jsonDecode(jsonEncode(journal.snapshot('owner'))),
    );
    for (final r in [journal, replay, checkpoint]) {
      expect(
        r.state.futureMoves.pending.single.members.map(
          (m) => m.balanceReservation!.region,
        ),
        regions,
      );
      advanced.apply(
        r,
        WaitFutureMove(
          sessionId: r.state.sessionId,
          expectedVersion: r.state.version,
          untilNext: true,
        ),
      );
      // The wave settles and the next one is certified without changing policy.
      expect(r.state.runtime.sequence, 1);
      expect(r.state.runtime.archive.waves, 1);
      expect(
        r.state.transfer.fleet.activeShips
            .singleWhere((s) => s.balance != null)
            .balance!
            .configuration
            .manualPlacement,
        isTrue,
      );
    }
  });

  test(
    'two-wave preflight retains live reservation, lineage and dock order',
    () {
      final journal = run();
      const planner = PhysicalAdvancedRenewalPlanner();
      expect(planner.plan(journal.state), isNull); // initial board not eligible
      untilLastGroup(journal);
      final before = journal.state;
      final fingerprint = canonicalGameState(before);
      final old = before.transfer;
      // This gap introduces blockers on both sides of the reserved old cargo.
      expect(
        planner.plan(before, offsets: const [PhysicalPoint(0, 15)]),
        isNull,
      );
      final plan = planner.plan(before);
      expect(plan, isNotNull);
      final candidate = plan!;
      expect(candidate.offset.y, 9);
      expect(candidate.isCurrent(before), isTrue);
      expect(candidate.verify(), isTrue);
      expect(candidate.rootIds, hasLength(16));
      expect(
        candidate.transfer.yard.physicalIndex!.geometry.placements,
        hasLength(16),
      );
      expect(candidate.transfer.fleet.activeShips, hasLength(3));
      expect(candidate.transfer.fleet.queue.ships, hasLength(1));
      expect(candidate.futureMoves, same(before.futureMoves));
      expect(
        candidate.transfer.transformation!.lineage.records,
        old.transformation!.lineage.records,
      );
      expect(
        candidate.transfer.transformation!.remainingRights.values.single,
        3,
      );
      expect(
        candidate.transfer.transformation!.lineage.initialIds,
        hasLength(16),
      );
      expect(
        candidate.transfer.consequence!.configuration.areas.map(
          (a) => a.trainIds.length,
        ),
        everyElement(2),
      );
      expect(
        planner.plan(before, offsets: const [PhysicalPoint(0, 0)]),
        isNull,
      );
      expect(journal.state, same(before));
      expect(canonicalGameState(journal.state), fingerprint);
      advanced.apply(
        journal,
        WaitFutureMove(
          sessionId: before.sessionId,
          expectedVersion: before.version,
          untilNext: true,
        ),
      );
      expect(candidate.isCurrent(journal.state), isFalse);
    },
  );

  test(
    'preflight retains actual bridge cargo and unshipped station outputs',
    () {
      final journal = run();
      GameCommand choose(bool Function(GameCommand) predicate) =>
          enumerateLegalActions(
            journal.state,
            assistance: false,
            rewinds: false,
          ).commands.firstWhere(predicate);
      advanced.apply(journal, advanced.cross(journal.state));
      for (final name in ['merge', 'convert']) {
        advanced.apply(
          journal,
          choose(
            (c) => c is TransformCargo && c.recipeId == advanced.stable(name),
          ),
        );
        advanced.apply(
          journal,
          choose(
            (c) =>
                c is TransferCargo &&
                c.transfer.source.kind == CargoLocationKind.stationOutput &&
                c.transfer.destination.kind == CargoDestinationKind.ship,
          ),
        );
      }
      advanced.apply(journal, choose((c) => c is TransferCargoGroup));
      advanced.apply(
        journal,
        WaitFutureMove(
          sessionId: journal.state.sessionId,
          expectedVersion: journal.state.version,
          untilNext: true,
        ),
      );
      advanced.apply(journal, advanced.split(journal.state));
      final before = journal.state;
      expect(before.transfer.yard.remainingCargoCount, 0);
      expect(before.transfer.consequence!.cargo, hasLength(1));
      expect(before.transfer.transformation!.outputs, hasLength(2));
      final plan = const PhysicalAdvancedRenewalPlanner().plan(before);
      expect(plan, isNotNull);
      expect(plan!.verify(), isTrue);
      expect(
        plan.transfer.consequence!.cargo,
        before.transfer.consequence!.cargo,
      );
      expect(
        plan.transfer.transformation!.outputs,
        before.transfer.transformation!.outputs,
      );
      expect(
        plan.transfer.transformation!.lineage.records,
        before.transfer.transformation!.lineage.records,
      );
      expect(journal.state, same(before));
    },
  );
}
