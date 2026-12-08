import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_advanced_endless_test.dart' as advanced;
import 'physical_advanced_live_renewal_test.dart' as live;
import 'physical_balance_endless_test.dart' as helpers;

GameConfiguration rolling({bool manual = false}) =>
    PhysicalAllMechanicsDevelopment.endless(
      liveRenewal: true,
      earlyRenewal: true,
      rollingRenewal: true,
      mysteryCargo: true,
      manualBalance: manual,
    );

void main() {
  test('rolling has isolated identity and exact alternating lanes', () {
    final old = PhysicalAllMechanicsDevelopment.endless(
      liveRenewal: true,
      earlyRenewal: true,
      mysteryCargo: true,
    );
    final c = rolling();
    expect(c.id, isNot(old.id));
    expect(c.endless!.provider.id, isNot(old.endless!.provider.id));
    expect(
      () => PhysicalAllMechanicsDevelopment.endless(rollingRenewal: true),
      throwsArgumentError,
    );
    final p = c.endless!.provider as PhysicalAdvancedEndlessProvider;
    for (var sequence = -1; sequence < 3; sequence++) {
      final w = p.waveFor(seed: 17, sequence: sequence)!;
      final state = physicalEndlessProofState(w.configuration);
      expect(w.physicalCertificate!.verify(state), isTrue);
      final placements = state.transfer.yard.physicalIndex!.geometry.placements;
      final red = placements.values.singleWhere(
        (x) => x.cargoId.value.endsWith('/red-a'),
      );
      expect(red.footprint.origin.y, 10 + ((sequence + 1) % 2) * 10);
      expect(red.isMystery, isTrue);
    }
  });

  for (final manual in [false, true]) {
    test(
      'rolling releases a prefix while a later wave is live manual=$manual',
      () {
        var journal = EndlessJournal(
          initialConfiguration: rolling(manual: manual),
          sessionId: EntityId('rolling-$manual'),
        );
        const planner = PhysicalAdvancedRenewalPlanner();
        var prefixArchives = 0, rollingAdmissions = 0;
        var checkedRestore = false;
        var checkedTamper = false;
        for (var pass = 0; pass < 28 && prefixArchives < 2; pass++) {
          final before = journal.state;
          final proposed = planner.certifyRetained(before);
          expect(
            proposed,
            isNotNull,
            reason: 'sequence ${before.runtime.sequence}',
          );
          final (initial, certificate) = proposed!;
          expect(certificate.verify(initial), isTrue);
          expect(journal.state, same(before));
          var boundary = false;
          for (final step in certificate.steps) {
            final previous = journal.state;
            final result = advanced.apply(
              journal,
              live.rebase(step['command'] as Map, previous),
            );
            final s = journal.state;
            expect(s.runtime.waveRoots.length, lessThanOrEqualTo(2));
            expect(s.transfer.fleet.loadingPoints, hasLength(3));
            expect(s.transfer.fleet.queue.ships.length, lessThanOrEqualTo(3));
            expect(
              s.transfer.yard.physicalIndex!.geometry.placements.length,
              s.runtime.waveRoots.length * 8,
            );
            expect(
              result.events.any(
                (e) => e.kind == GameEventKind.futureMoveFailed,
              ),
              isFalse,
            );
            final retired =
                s.runtime.archive.waves - previous.runtime.archive.waves;
            if (retired == 1 && previous.runtime.waveRoots.length == 2) {
              prefixArchives++;
              expect(
                s.configuration.initialCargoIds.containsAll(
                  previous.runtime.waveRoots.last,
                ),
                isTrue,
              );
              expect(
                s.configuration.initialCargoIds.intersection(
                  previous.runtime.waveRoots.first,
                ),
                isEmpty,
              );
              expect(s.transfer.yard.remainingCargoCount, greaterThan(0));
              expect(
                s.transfer.transformation!.lineage.archivedRecords,
                s.runtime.archive.waves * 3,
              );
              expect(s.runtime.archive.ships, s.runtime.archive.waves * 3);
              expect(s.runtime.archive.goals, s.runtime.archive.waves * 8);
              if (!checkedRestore) {
                final replay = helpers.restore(
                  journal,
                  jsonDecode(jsonEncode(journal.snapshot('owner'))),
                  resumedSessionId: 'rolling-replay-$manual',
                );
                expect(
                  replay.state.transfer.yard.physicalLayoutData,
                  s.transfer.yard.physicalLayoutData,
                );
                journal.compact();
                final raw = jsonDecode(jsonEncode(journal.snapshot('owner')));
                final restored = helpers.restore(
                  journal,
                  raw,
                  resumedSessionId: 'rolling-compact-$manual',
                );
                expect(
                  restored.state.transfer.yard.physicalLayoutData,
                  s.transfer.yard.physicalLayoutData,
                );
                expect(
                  restored.state.runtime.archive.waves,
                  s.runtime.archive.waves,
                );
                final bad = jsonDecode(jsonEncode(raw));
                final placements =
                    bad['checkpoint']['state']['physicalLayout']['placements']
                        as List;
                // Translate the entire retained layout by one unit: geometry
                // remains supported but no longer matches authored lanes.
                for (final placement in placements) {
                  placement[3] = (placement[3] as int) + 1;
                }
                expect(
                  () => EndlessJournal.restore(
                    bad,
                    configuration: journal.initialConfiguration,
                    owner: 'owner',
                    resumedSessionId: EntityId('bad-lane'),
                  ),
                  throwsA(isA<EndlessSnapshotException>()),
                );
                checkedTamper = true;
                checkedRestore = true;
                journal = restored;
              }
            }
            if (s.runtime.sequence > previous.runtime.sequence &&
                s.runtime.archive.waves > 0 &&
                s.runtime.waveRoots.length == 2) {
              rollingAdmissions++;
            }
            if (retired != 0 ||
                s.runtime.sequence != previous.runtime.sequence) {
              boundary = true;
              break;
            }
          }
          expect(boundary, isTrue);
        }
        expect(prefixArchives, greaterThanOrEqualTo(2));
        expect(rollingAdmissions, greaterThanOrEqualTo(1));
        expect(checkedRestore && checkedTamper, isTrue);
      },
    );
  }
}
