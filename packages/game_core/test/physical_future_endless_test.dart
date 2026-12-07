import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'endless_engine_test.dart' as endless;
import 'physical_balance_endless_test.dart' as balance;

const provider = ProceduralFuturePhysicalEndlessProvider();
const balanced = ProceduralFutureBalancedPhysicalEndlessProvider();

EndlessJournal run({bool withBalance = true, int interval = 128}) =>
    EndlessJournal(
      initialConfiguration: PhysicalFutureEndlessDevelopment.configuration(
        balance: withBalance,
        checkpointInterval: interval,
      ),
      sessionId: EntityId('physical-future-run'),
    );

GameCommandResult wait(EndlessJournal r, {bool untilNext = true}) {
  final s = r.state;
  final result = r.execute(
    WaitFutureMove(
      sessionId: s.sessionId,
      expectedVersion: s.version,
      untilNext: untilNext,
    ),
  );
  expect(result.isApplied, isTrue, reason: '${result.issue}');
  return result;
}

GameCommandResult cancel(EndlessJournal r) {
  final s = r.state;
  final result = r.execute(
    CancelFutureMove(
      sessionId: s.sessionId,
      expectedVersion: s.version,
      operationId: s.futureMoves.pending.single.id,
    ),
  );
  expect(result.isApplied, isTrue, reason: '${result.issue}');
  return result;
}

/// One successful direct send, serially settling any delayed load. This is a
/// test driver, not a second game engine. Every wait goes through the journal.
void sendOne(EndlessJournal r) {
  expect(r.state.futureMoves.pending, isEmpty);
  expect(endless.shipOne(r).isApplied, isTrue);
  if (r.state.futureMoves.pending.isNotEmpty) wait(r);
  expect(r.state.futureMoves.pending, isEmpty);
  expect(r.state.runtime.endlessIssue, isNull);
  expect(r.lastCompactionError, isNull);
}

void main() {
  test(
    'ordinary and balanced Future batches use real bounded load/wait proofs',
    () {
      for (final p in [provider, balanced]) {
        for (final stage in [0, 1]) {
          final wave = p.waveFor(seed: 17, sequence: 0, stage: stage)!;
          final c = wave.configuration;
          final f = c.futureMove!;
          final proof = wave.physicalCertificate!;
          expect(f.enabled, isTrue);
          expect(f.delays, isNotEmpty);
          expect(f.delays.values.toSet(), {2});
          expect(proof.costs['waits'], f.delays.length);
          expect(
            proof.steps.length,
            c.initialCargoIds.length + f.delays.length,
          );
          expect(proof.verify(physicalEndlessProofState(c)), isTrue);
          final repeat = p.waveFor(seed: 17, sequence: 0, stage: stage)!;
          expect(repeat.physicalCertificate!.toJson(), proof.toJson());
        }
      }
    },
  );

  test(
    'schedule keeps owner and reserves real capacity weight and balance slot',
    () {
      final r = run();
      final id = balance.id('cargo-0-0-1');
      final source = r.state.transfer.locate(id)!.address;
      balance.send(r, 'cargo-0-0-1');
      final s = r.state, op = s.futureMoves.pending.single;
      expect(s.transfer.locate(id)!.address, source);
      expect(s.futureMoves.isLocked(id), isTrue);
      expect(op.completionTurn - s.turn, 2);
      expect(s.futureMoves.reservations[op.shipId]!.capacity, 1);
      expect(s.futureMoves.reservations[op.shipId]!.weight, 1);
      expect(op.balanceReservation!.region, CargoRegion.frontLeft);
      expect(balance.red(r).loadedCargo, isEmpty);
      expect(s.runtime.sequence, 0);
      wait(r, untilNext: false);
      expect(r.state.futureMoves.pending, hasLength(1));
      wait(r);
      expect(r.state.movesUsed, 3);
      expect(r.state.futureMoves.reservations, isEmpty);
      expect(balance.red(r).balance!.assignments[id], CargoRegion.frontLeft);
    },
  );

  test('two pending loads settle without losing the second reservation', () {
    final r = run();
    balance.send(r, 'cargo-0-0-1');
    balance.transfer(
      r,
      'cargo-1-0-1',
      CargoDestination.ship(balance.id('ship-blue')),
    );
    expect(r.state.futureMoves.pending, hasLength(2));
    final second = r.state.futureMoves.pending.last;
    wait(r);
    expect(r.state.futureMoves.pending.single.id, second.id);
    expect(r.state.futureMoves.reservations[second.shipId]!.capacity, 1);
    wait(r);
    expect(r.state.futureMoves.pending, isEmpty);
    expect(r.state.futureMoves.reservations, isEmpty);
  });

  test(
    'cancel consumes one move and a run-scoped right without removing cargo',
    () {
      final r = run();
      balance.send(r, 'cargo-0-0-1');
      final old = r.state, op = old.futureMoves.pending.single;
      cancel(r);
      expect(r.state.movesUsed, old.movesUsed + 1);
      expect(r.state.futureMoves.cancellationsRemaining, 2);
      expect(r.state.transfer.locate(op.cargoId)!.address, op.source);
      expect(r.state.futureMoves.reservations, isEmpty);
      balance.send(r, 'cargo-0-0-1');
      expect(r.state.futureMoves.pending.single.sequence, 1);
      wait(r);
      expect(balance.red(r).loadedCargo, hasLength(1));
      expect(r.state.futureMoves.cancellationsRemaining, 2);
    },
  );

  test(
    'materialized checkpoint preserves a live reservation and its completion',
    () {
      final r = run();
      balance.send(r, 'cargo-0-0-1');
      r.compact();
      final raw = jsonDecode(jsonEncode(r.snapshot('owner')));
      expect(raw['schema'], 2);
      final copy = balance.restore(r, raw);
      expect(
        copy.state.futureMoves.pending.single.id,
        r.state.futureMoves.pending.single.id,
      );
      expect(
        copy.state.futureMoves.pending.single.balanceReservation!.sequence,
        r.state.futureMoves.pending.single.balanceReservation!.sequence,
      );
      expect(copy.state.futureMoves.cancellationsRemaining, 3);
      wait(r);
      wait(copy);
      expect(
        balance.red(copy).balance!.assignments,
        balance.red(r).balance!.assignments,
      );
      expect(copy.state.movesUsed, r.state.movesUsed);
      expect(copy.state.futureMoves.reservations, isEmpty);
    },
  );

  test('tampered delay policy and cancellation budget cannot hydrate', () {
    final r = run();
    balance.send(r, 'cargo-0-0-1');
    r.compact();
    for (final field in ['delay', 'rights']) {
      final raw = jsonDecode(jsonEncode(r.snapshot('owner')));
      if (field == 'delay') {
        raw['checkpoint']['policy']['future']['delays'][balance
                .id('cargo-0-0-1')
                .value] =
            1;
      } else {
        raw['checkpoint']['state']['future']['cancellations'] = 99;
      }
      expect(
        () => EndlessJournal.restore(
          raw,
          configuration: r.initialConfiguration,
          owner: 'owner',
          resumedSessionId: EntityId('bad'),
        ),
        throwsA(isA<EndlessSnapshotException>()),
      );
    }
  });

  test('partial renewal can proceed with completed receipts but not active reservations', () {
    final r = run();
    // Same canonical balanced order as D4A, with explicit delayed completion.
    for (var i = 0; i < 8; i++) {
      sendOne(r);
    }
    expect(r.state.transfer.yard.remainingCargoCount, 4);
    expect(r.state.runtime.sequence, 0);
    expect(endless.shipOne(r).isApplied, isTrue);
    expect(r.state.futureMoves.pending, hasLength(1));
    expect(r.state.runtime.sequence, 0);
    wait(r);
    expect(r.state.runtime.sequence, 1);
    expect(r.state.runtime.waveRoots, hasLength(2));
    expect(r.state.transfer.yard.remainingCargoCount, 15);
    expect(r.state.futureMoves.operations, isNotEmpty);
    expect(r.state.futureMoves.pending, isEmpty);
    expect(r.state.transfer.fleet.queue.ships, hasLength(1));
  });

  test('long balanced Future run archives receipts and preserves balance', () {
    final r = run(interval: 7);
    for (var i = 0; i < 40; i++) {
      sendOne(r);
      final s = r.state;
      expect(s.runtime.waveRoots.length, lessThanOrEqualTo(2));
      expect(
        s.transfer.yard.physicalIndex!.geometry.placements.length,
        lessThanOrEqualTo(48),
      );
      expect(s.futureMoves.cancellationsRemaining, 3);
      expect(
        s.futureMoves.operations.every(
          (op) => s.configuration.initialCargoIds.contains(op.cargoId),
        ),
        isTrue,
      );
      expect(
        s.transfer.fleet.departedShips.every((sh) => sh.balance!.isBalanced),
        isTrue,
      );
      final loaded = s.transfer.fleet.activeShips.fold<int>(
        0,
        (n, sh) => n + sh.loadedCargo.length,
      );
      expect(EndlessStatistics(s).physicalShipped + loaded, i + 1);
    }
    expect(r.state.runtime.stage, 1);
    expect(r.state.runtime.archive.waves, greaterThan(0));
    r.compact();
    final copy = balance.restore(
      r,
      jsonDecode(jsonEncode(r.snapshot('owner'))),
    );
    for (var i = 0; i < 8; i++) {
      sendOne(r);
      sendOne(copy);
    }
    expect(
      copy.state.transfer.yard.physicalLayoutData,
      r.state.transfer.yard.physicalLayoutData,
    );
    expect(
      copy.state.runtime.archive.toJson(),
      r.state.runtime.archive.toJson(),
    );
    expect(
      copy.state.futureMoves.nextSequence,
      r.state.futureMoves.nextSequence,
    );
    expect(copy.state.futureMoves.cancellationsRemaining, 3);
  });

  test(
    'normal Future preset keeps a separate save identity and runs real waves',
    () {
      final r = run(withBalance: false, interval: 5);
      expect(r.state.configuration.endless!.provider.id, isNot(balanced.id));
      expect(r.state.transfer.hasCargoBalance, isFalse);
      // Locate a delayed load through real command execution, not by changing
      // the fixture or restoring the cancellation budget.
      for (var i = 0; i < 6 && r.state.futureMoves.pending.isEmpty; i++) {
        expect(endless.shipOne(r).isApplied, isTrue);
      }
      expect(r.state.futureMoves.pending, hasLength(1));
      cancel(r);
      for (var i = 0; i < 24; i++) {
        sendOne(r);
        expect(r.state.futureMoves.cancellationsRemaining, 2);
      }
      expect(r.state.runtime.sequence, greaterThan(0));
      expect(r.state.futureMoves.nextSequence, greaterThan(0));
      expect(r.state.runtime.archive.waves, greaterThan(0));
    },
  );
}
