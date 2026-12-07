import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_arena_test.dart' as fixture;

EntityId id(String name) => EntityId('physical-mystery-flow-v2/$name');

GameCommandResult send(GameState state, String name, String ship) {
  final cargo = id(name);
  final result = const GameEngine().execute(
    state,
    TransferCargo(
      sessionId: state.sessionId,
      expectedVersion: state.version,
      transfer: CargoTransferCommand(
        cargoId: cargo,
        source: state.transfer.locate(cargo)!.address,
        destination: CargoDestination.ship(id(ship)),
      ),
    ),
  );
  expect(
    result.isApplied,
    isTrue,
    reason: '${result.issue}/${result.transfer?.issue}',
  );
  return result;
}

void main() {
  test('exact full coverage combines only live next-layer intersections', () {
    final base = fixture.box('base', 10, 10, 20, 10);
    final left = fixture.box('left', 10, 10, 10, 10, layer: 1);
    final right = fixture.box('right', 20, 10, 10, 10, layer: 1);
    final top = fixture.box('top', 10, 10, 10, 10, layer: 2);
    final g = fixture.validate([base, left, right, top]);
    expect(
      g.fullyCovered(base.cargoId, [left.cargoId, right.cargoId, top.cargoId]),
      isTrue,
    );
    expect(g.fullyCovered(base.cargoId, [left.cargoId, top.cargoId]), isFalse);
    expect(g.fullyCovered(base.cargoId, []), isFalse);
    final diagonal = fixture.diagonal('diagonal');
    final upper = fixture.diagonal('upper', layer: 1);
    final rotated = fixture.validate([diagonal, upper]);
    expect(rotated.fullyCovered(diagonal.cargoId, [upper.cargoId]), isTrue);
  });

  test('mystery is versioned geometry, with strict codec and unchanged v1', () {
    final c = PhysicalFlowMysteryDevelopment.journey().configuration;
    final yard = c.initialTransfer.yard;
    final raw = jsonDecode(jsonEncode(yard.physicalLayoutData)) as Map;
    expect(raw['policyVersion'], 2);
    final decoded = const PhysicalLayoutCodec().restoreYard(
      raw,
      trustedTrains: yard.trains,
    );
    expect(decoded.physicalLayoutData, yard.physicalLayoutData);
    expect(decoded.isColorMasked(id('cargo-0-0')), isTrue);
    expect(decoded.isFullyOccluded(id('cargo-0-0')), isTrue);
    final old = PhysicalAllMechanicsDevelopment.journey()
        .configuration
        .initialTransfer
        .yard;
    expect(old.physicalLayoutData!['policyVersion'], 1);
    expect(
      (old.physicalLayoutData!['placements'] as List).every(
        (x) => (x as List).length == 8,
      ),
      isTrue,
    );
    final downgraded = {...raw, 'policyVersion': 1};
    expect(
      () => const PhysicalLayoutCodec().decode(downgraded),
      throwsFormatException,
    );
    final altered = jsonDecode(jsonEncode(raw)) as Map;
    final marker = (altered['placements'] as List).firstWhere(
      (x) => (x as List).length == 9,
    ) as List;
    marker[8] = false;
    expect(
      () => const PhysicalLayoutCodec().decode(altered),
      throwsFormatException,
    );
  });

  test('hidden cargo cannot be moved or target-highlighted before all clear; FIFO and wagon activation', () {
    final wave = PhysicalFlowMysteryDevelopment.journey();
    var state = PhysicalFlowMysteryDevelopment.proofState(wave.configuration);
    expect(wave.physicalCertificate!.verify(state), isTrue);
    final mystery = id('cargo-0-0');
    expect(state.transfer.yard.isFullyOccluded(mystery), isTrue);
    expect(state.transfer.yard.isColorMasked(mystery), isTrue);
    expect(state.transfer.fleet.queue.ships.map((s) => s.id), [
      id('ship-1-red'),
      id('ship-1-blue'),
      id('ship-1-gold'),
    ]);
    expect(state.transfer.yard.activeCargoCount, 3);
    expect(
      state.transfer.locate(id('cargo-1-0'))!.kind,
      CargoLocationKind.notArrivedWagon,
    );
    final before = state;
    final denied = const GameEngine().execute(
      state,
      TransferCargo(
        sessionId: state.sessionId,
        expectedVersion: state.version,
        transfer: CargoTransferCommand(
          cargoId: mystery,
          source: state.transfer.locate(mystery)!.address,
          destination: CargoDestination.ship(id('ship-0-red')),
        ),
      ),
    );
    expect(denied.isApplied, isFalse);
    expect(denied.state, same(before));
    final first = send(state, 'cargo-0-1', 'ship-0-blue');
    state = first.state;
    expect(
      first.events
          .where((e) => e.kind == GameEventKind.shipArrived)
          .map((e) => e.subjectId),
      [id('ship-1-red')],
    );
    expect(state.transfer.fleet.activeShips, hasLength(3));
    expect(state.transfer.yard.isFullyOccluded(mystery), isFalse);
    expect(
      state.transfer.yard.physicalAccessFor(mystery)!.isAccessible,
      isTrue,
    );
    expect(state.transfer.yard.isColorMasked(mystery), isTrue);
    expect(state.transfer.locate(mystery)!.isAccessible, isFalse);
    expect(const GameQueries().selectCargo(state, mystery).targets, isEmpty);
    expect(
      enumerateLegalActions(state).commands
          .whereType<TransferCargo>()
          .any((c) => c.transfer.cargoId == mystery),
      isFalse,
    );
    final second = send(state, 'cargo-0-2', 'ship-0-gold');
    state = second.state;
    expect(
      second.events
          .where((e) => e.kind == GameEventKind.shipArrived)
          .map((e) => e.subjectId),
      [id('ship-1-blue')],
    );
    expect(
      second.events.any(
        (e) => e.kind == GameEventKind.cargoOpened && e.subjectId == mystery,
      ),
      isTrue,
    );
    expect(state.transfer.yard.isColorMasked(mystery), isFalse);
    expect(state.transfer.locate(mystery)!.isAccessible, isTrue);
    final third = send(state, 'cargo-0-0', 'ship-0-red');
    state = third.state;
    expect(
      third.events
          .where((e) => e.kind == GameEventKind.shipArrived)
          .map((e) => e.subjectId),
      [id('ship-1-gold')],
    );
    expect(
      third.events.any(
        (e) =>
            e.kind == GameEventKind.wagonActivated &&
            e.subjectId == id('wagon-1'),
      ),
      isTrue,
    );
    expect(state.transfer.fleet.activeShips, hasLength(3));
    expect(state.transfer.fleet.queue.isEmpty, isTrue);
    expect(state.transfer.yard.activeCargoCount, 3);
    expect(state.transfer.yard.isColorMasked(id('cargo-1-0')), isTrue);
    state = send(state, 'cargo-1-1', 'ship-1-blue').state;
    state = send(state, 'cargo-1-2', 'ship-1-gold').state;
    state = send(state, 'cargo-1-0', 'ship-1-red').state;
    expect(state.status, GameSessionStatus.won);
    expect(state.transfer.fleet.departedShips, hasLength(6));
    expect(state.transfer.yard.remainingCargoCount, 0);
  });
}
