import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_advanced_endless_test.dart' as advanced;
import 'physical_advanced_live_renewal_test.dart' as live;
import 'physical_balance_endless_test.dart' as helpers;

EndlessJournal run({
  bool manual = false,
  bool early = true,
  bool holding = true,
}) => EndlessJournal(
  initialConfiguration: PhysicalAllMechanicsDevelopment.endless(
    mysteryCargo: true,
    liveRenewal: true,
    earlyRenewal: early,
    manualBalance: manual,
    holding: holding,
    checkpointInterval: 128,
  ),
  sessionId: EntityId('advanced-mystery'),
);

Set<EntityId> markers(GameState s) => s
    .transfer
    .yard
    .physicalIndex!
    .geometry
    .placements
    .values
    .where((p) => p.isMystery)
    .map((p) => p.cargoId)
    .toSet();

Object clone(Object value) => jsonDecode(jsonEncode(value)) as Object;

void main() {
  test('certified advanced Journey authoring is isolated from ordinary v1', () {
    for (final holding in [false, true]) {
      final old = PhysicalAllMechanicsDevelopment.journey(holding: holding);
      final wave = PhysicalAllMechanicsDevelopment.journey(
        holding: holding,
        manualBalance: true,
        mysteryCargo: true,
      );
      final c = wave.configuration;
      expect(c.id, isNot(old.configuration.id));
      final state = physicalEndlessProofState(c);
      final yard = state.transfer.yard;
      final id = advanced.initial('red-a');
      expect(markers(state), {id});
      expect(yard.isColorMasked(id), isTrue);
      expect(yard.isFullyOccluded(id), isTrue);
      expect(yard.physicalLayoutData!['policyVersion'], 2);
      expect(
        old
            .configuration
            .initialTransfer
            .yard
            .physicalLayoutData!['policyVersion'],
        1,
      );
      expect(wave.physicalCertificate!.verify(state), isTrue);
      // The internal permit is not reproduced by an external constructor.
      expect(
        () => GameConfiguration(
          id: c.id,
          mode: GameMode.journey,
          initialTransfer: CargoTransferState(
            yard: c.initialTransfer.yard,
            fleet: c.initialTransfer.fleet,
            storage: c.initialTransfer.storage,
            remainingRetrievals: 0,
            consequence: c.initialTransfer.consequence,
          ),
          matchingCatalog: c.matching.catalog,
          arenaProfile: c.arenaProfile,
          transformation: c.transformation,
          futureMove: c.futureMove,
          linkedCargo: c.linkedCargo,
          groups: c.groups,
          advancedMysteryPermit: Object(),
        ),
        throwsArgumentError,
      );
      expect(
        const GameQueries()
            .selectCargo(state, id, areaId: advanced.stable('area-a'))
            .targets,
        isEmpty,
      );
      expect(
        const GameQueries()
            .areaTransfers(state, id, areaId: advanced.stable('area-a'))
            .targets,
        isEmpty,
      );
      expect(
        const GameQueries()
            .transformations(state, areaId: advanced.stable('area-a'))
            .choices
            .any((choice) => choice.sources.containsKey(id)),
        isFalse,
      );
      var s = state;
      var revealed = false;
      for (final step in wave.physicalCertificate!.steps) {
        final command = decodeGameCommand(
          Map<String, Object?>.from(step['command'] as Map),
          s,
        );
        final result = const GameEngine().execute(s, command);
        expect(result.isApplied, isTrue);
        s = result.state;
        if (s.transfer.locate(id)?.kind == CargoLocationKind.activeWagon &&
            !s.transfer.yard.isColorMasked(id)) {
          revealed = true;
        }
      }
      expect(revealed, isTrue);
      expect(s.status, GameSessionStatus.won);
    }
  });

  test('legacy and settled mystery save identities remain separate', () {
    final legacy = PhysicalAllMechanicsDevelopment.endless(
      liveRenewal: true,
      earlyRenewal: true,
    );
    final next = run().initialConfiguration;
    final settled = PhysicalAllMechanicsDevelopment.endless(mysteryCargo: true);
    expect(next.id, isNot(legacy.id));
    expect(next.endless!.provider.id, isNot(legacy.endless!.provider.id));
    expect(next.endless!.provider.id, isNot(settled.endless!.provider.id));
    expect(
      () =>
          PhysicalAdvancedEndlessDevelopment.configuration(mysteryCargo: true),
      throwsArgumentError,
    );
    final journal = EndlessJournal(
      initialConfiguration: settled,
      sessionId: EntityId('mystery-settled'),
    );
    journal.compact();
    expect(journal.lastCompactionError, isNull);
    final restored = helpers.restore(journal, clone(journal.snapshot('owner')));
    expect(markers(restored.state), markers(journal.state));
    expect(
      restored.state.transfer.yard.isColorMasked(advanced.initial('red-a')),
      isTrue,
    );
  });

  for (final manual in [false, true]) {
    test(
      'repeated early mystery renewal preserves markers and checkpoint manual=$manual',
      () {
        var journal = run(manual: manual);
        const planner = PhysicalAdvancedRenewalPlanner();
        final targetWaves = manual ? 4 : 6;
        var admissions = 0;
        var checkedReplay = false;
        var checkedTamper = false;
        for (
          var pass = 0;
          pass < 20 && journal.state.runtime.archive.waves < targetWaves;
          pass++
        ) {
          final before = journal.state;
          final fingerprint = canonicalGameState(before);
          final proposal = planner.certifyRetained(before);
          expect(
            proposal,
            isNotNull,
            reason: 'sequence ${before.runtime.sequence}',
          );
          final (initial, certificate) = proposal!;
          expect(certificate.verify(initial), isTrue);
          expect(journal.state, same(before));
          expect(canonicalGameState(journal.state), fingerprint);
          final sequence = before.runtime.sequence;
          for (final step in certificate.steps) {
            final result = advanced.apply(
              journal,
              live.rebase(step['command'] as Map, journal.state),
            );
            expect(
              result.events.any(
                (e) => e.kind == GameEventKind.futureMoveFailed,
              ),
              isFalse,
            );
            final s = journal.state;
            expect(s.runtime.waveRoots.length, lessThanOrEqualTo(2));
            expect(s.transfer.fleet.loadingPoints, hasLength(3));
            expect(s.transfer.fleet.queue.ships.length, lessThanOrEqualTo(3));
            expect(markers(s).length, s.runtime.waveRoots.length);
            for (final roots in s.runtime.waveRoots) {
              expect(markers(s).intersection(roots), hasLength(1));
            }
            if (s.runtime.sequence != sequence) break;
          }
          final s = journal.state;
          expect(s.runtime.sequence, greaterThan(sequence));
          if (s.runtime.waveRoots.length == 2) {
            admissions++;
            final fresh = markers(s)
                .intersection(s.runtime.waveRoots.last)
                .single;
            expect(s.transfer.yard.isColorMasked(fresh), isTrue);
            expect(s.transfer.yard.isFullyOccluded(fresh), isTrue);
            if (!checkedReplay) {
              final replay = helpers.restore(
                journal,
                clone(journal.snapshot('owner')),
              );
              expect(
                replay.state.transfer.yard.physicalLayoutData,
                s.transfer.yard.physicalLayoutData,
              );
              checkedReplay = true;
            }
          }
          journal.compact();
          expect(journal.lastCompactionError, isNull);
          final snapshot = journal.snapshot('owner');
          expect(snapshot['schema'], 2);
          if (!checkedTamper && s.runtime.waveRoots.length == 2) {
            // Move the marker to an unrelated root, keeping a valid v2 codec.
            // A shape-only check would accept it. The authored provider must not.
            final bad = clone(snapshot) as Map;
            final layout = bad['checkpoint']['state']['physicalLayout'] as Map;
            final placements = layout['placements'] as List;
            final original =
                placements.firstWhere((x) => (x as List).length == 9) as List;
            final wrong =
                placements.firstWhere((x) => (x as List).length == 8) as List;
            original.removeLast();
            wrong.add(true);
            expect(
              () => EndlessJournal.restore(
                bad,
                configuration: journal.initialConfiguration,
                owner: 'owner',
                resumedSessionId: EntityId('bad-marker'),
              ),
              throwsA(isA<EndlessSnapshotException>()),
            );
            checkedTamper = true;
          }
          final restored = helpers.restore(
            journal,
            clone(snapshot),
            resumedSessionId: 'mystery-resumed-$pass',
          );
          expect(
            restored.state.transfer.yard.physicalLayoutData,
            s.transfer.yard.physicalLayoutData,
          );
          expect(restored.state.runtime.archive.waves, s.runtime.archive.waves);
          expect(
            restored.state.transfer.transformation!.lineage.archivedRecords,
            s.runtime.archive.waves * 3,
          );
          expect(
            restored.state.futureMoves.nextSequence,
            s.futureMoves.nextSequence,
          );
          journal = restored;
        }
        expect(
          journal.state.runtime.archive.waves,
          greaterThanOrEqualTo(targetWaves),
        );
        expect(admissions, greaterThanOrEqualTo(2));
        expect(checkedReplay && checkedTamper, isTrue);
        expect(
          journal.state.runtime.archive.goals,
          journal.state.runtime.archive.waves * 8,
        );
        expect(
          journal.state.runtime.archive.ships,
          journal.state.runtime.archive.waves * 3,
        );
      },
    );
  }
}
