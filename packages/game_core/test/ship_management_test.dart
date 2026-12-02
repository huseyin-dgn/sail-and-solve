import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

EntityId id(String value) => EntityId(value);
CargoContainer cargo(
  String name, {
  int units = 1,
  num weight = 1,
  String? sizeId,
}) => CargoContainer(
  id: id(name),
  size: CargoSize(
    id: id(sizeId ?? 'size-$units-$weight'),
    capacityUnits: units,
    weight: weight,
  ),
  properties: CargoProperties(wordId: id('private-word')),
  sourceWagonId: id('source'),
);
Ship ship(
  String name, {
  int units = 3,
  int? target,
  num weight = 10,
  Iterable<CargoContainer> loaded = const [],
  Iterable<EntityId> conditions = const [],
}) => Ship(
  id: id(name),
  capacity: ShipCapacity(
    totalUnits: units,
    targetUnits: target,
    maxWeight: weight,
  ),
  loadedCargo: loaded,
  departureConditionIds: conditions,
);
Ship full(String name) => ship(name, units: 1, loaded: [cargo('cargo-$name')]);
ShipFleet fleet({
  Ship? a,
  Ship? b,
  Ship? c,
  Iterable<Ship> waiting = const [],
  Iterable<Ship> departed = const [],
  bool reversed = false,
}) {
  final points = [
    LoadingPoint(id: id('port-a'), ship: a),
    LoadingPoint(id: id('port-b'), ship: b),
    LoadingPoint(id: id('port-c'), ship: c),
  ];
  return ShipFleet(
    loadingPoints: reversed ? points.reversed : points,
    queue: ShipQueue(ships: waiting),
    departedShips: departed,
  );
}

CargoMatchingDecision accept(Ship s, CargoContainer c) =>
    CargoMatchingDecision.accepted;
const flow = ShipFlow();
const targets = ShipTargets();

void main() {
  test(
    'Exactly three arbitrary fixed points, unique points and global ship IDs',
    () {
      final points = [
        for (final name in ['z', '10', '2']) LoadingPoint(id: id(name)),
      ];
      final state = ShipFleet(loadingPoints: points);
      expect(state.loadingPoints.map((p) => p.id.value), ['10', '2', 'z']);
      expect(state.activeShips, isEmpty);
      for (final count in [0, 1, 2, 4]) {
        expect(
          () => ShipFleet(
            loadingPoints: [
              for (var i = 0; i < count; i++) LoadingPoint(id: id('p$i')),
            ],
          ),
          throwsArgumentError,
        );
      }
      expect(
        () => ShipFleet(loadingPoints: [points[0], points[0], points[1]]),
        throwsArgumentError,
      );
      final repeated = ship('same');
      expect(() => fleet(a: repeated, b: repeated), throwsArgumentError);
      expect(
        () => fleet(a: repeated, waiting: [repeated]),
        throwsArgumentError,
      );
      expect(
        () => fleet(a: repeated, departed: [repeated]),
        throwsArgumentError,
      );
      expect(
        () => fleet(waiting: [repeated], departed: [repeated]),
        throwsArgumentError,
      );
      expect(() => ShipQueue(ships: [repeated, repeated]), throwsArgumentError);
    },
  );

  test('FIFO activation, lifecycle membership and invalid transitions preserve state', () {
    final first = full('first');
    final second = ship('second');
    final original = fleet(waiting: [first, second]);
    expect(original.statusOf(first.id), ShipLifecycle.queued);
    expect(
      flow.tryLoad(original, first.id, cargo('new'), matching: accept).issue,
      ShipFlowIssue.shipNotActive,
    );
    expect(
      flow.departShip(original, first.id).issue,
      ShipFlowIssue.shipNotActive,
    );
    expect(
      identical(flow.activateNext(original, id('missing')).fleet, original),
      isTrue,
    );
    final activated = flow.activateNext(original, id('port-a'));
    expect(activated.fleet.statusOf(first.id), ShipLifecycle.active);
    expect(activated.fleet.queue.ships, [second]);
    expect(activated.arrivals.single.ship, same(first));
    final occupied = flow.activateNext(activated.fleet, id('port-a'));
    expect(occupied.issue, ShipFlowIssue.pointOccupied);
    expect(occupied.fleet, same(activated.fleet));
    final departed = flow.departShip(activated.fleet, first.id);
    expect(departed.fleet.statusOf(first.id), ShipLifecycle.departed);
    expect(departed.fleet.statusOf(second.id), ShipLifecycle.active);
    expect(
      flow.departShip(departed.fleet, first.id).fleet,
      same(departed.fleet),
    );
    expect(
      flow
          .tryLoad(departed.fleet, first.id, cargo('later'), matching: accept)
          .issue,
      ShipFlowIssue.shipNotActive,
    );
    expect(flow.enqueue(departed.fleet, [first]).fleet, same(departed.fleet));
    expect(original.queue.ships, [first, second]);
    expect(original.activeShips, isEmpty);
    expect(original.statusOf(id('missing')), isNull);
  });

  test(
    'Vacancies consume only available authored ships in fixed point order',
    () {
      final existing = ship('existing');
      final next = ship('next');
      final original = fleet(b: existing, waiting: [next], reversed: true);
      final filled = flow.fillVacancies(original);
      expect(filled.fleet.pointById(id('port-a'))!.ship, same(next));
      expect(filled.fleet.pointById(id('port-b'))!.ship, same(existing));
      expect(filled.fleet.pointById(id('port-c'))!.ship, isNull);
      expect(filled.fleet.activeShips.length, 2);
      final empty = flow.activateNext(filled.fleet, id('port-c'));
      expect(empty.issue, ShipFlowIssue.queueEmpty);
      expect(empty.fleet, same(filled.fleet));
      expect(flow.fillVacancies(filled.fleet).fleet, same(filled.fleet));
    },
  );

  test(
    'Data-driven target validates bounds and defaults compatibly to total',
    () {
      expect(ship('default').capacity.targetUnits, 3);
      for (final target in [-1, 0, 4]) {
        expect(() => ship('invalid', target: target), throwsArgumentError);
      }
      final atTarget = ship(
        'target',
        target: 2,
        loaded: [cargo('two', units: 2)],
      );
      expect(atTarget.capacityTargetReached, isTrue);
      expect(atTarget.remainingCapacity, 1);
      expect(flow.readiness(fleet(a: atTarget), atTarget.id).isReady, isTrue);
    },
  );

  test('Target overshoot remains an unresolved policy, never >= departure', () {
    final original = ship(
      'partial',
      units: 6,
      target: 3,
      loaded: [cargo('two', units: 2)],
    );
    final extra = cargo('more', units: 2);
    expect(
      const CargoAcceptanceValidator()
          .evaluateCapacity(original, extra)
          .isAccepted,
      isTrue,
    );
    final result = const CargoLoading().tryLoad(
      original,
      extra,
      matching: accept,
    );
    expect(result.ship, same(original));
    expect(result.acceptance.decision, CargoAcceptanceDecision.requiresPolicy);
    expect(
      targets.evaluate(fleet(a: original), extra, matching: accept).decision,
      ShipTargetDecision.incomplete,
    );
    final over = ship(
      'over',
      units: 6,
      target: 3,
      loaded: [cargo('four', units: 4)],
    );
    final state = fleet(a: over);
    expect(over.capacityTargetReached, isFalse);
    expect(
      flow.readiness(state, over.id).issue,
      ShipReadinessIssue.targetOvershootUndetermined,
    );
    expect(flow.departShip(state, over.id).fleet, same(state));
  });

  test('Physical candidates require explicit full matching even with empty rule IDs', () {
    final state = fleet(a: ship('a'), b: ship('b'));
    final selected = cargo('selected');
    final result = targets.evaluate(state, selected);
    expect(result.decision, ShipTargetDecision.incomplete);
    expect(result.capacityCandidates.length, 2);
    expect(result.validTargets, isEmpty);
    expect(result.automaticTarget, isNull);
    final failed = flow.tryLoad(state, id('a'), selected);
    expect(failed.issue, ShipFlowIssue.acceptanceIncomplete);
    expect(failed.fleet, same(state));
    // Existing local structural-only API remains available, without fleet proof.
    expect(
      const CargoLoading()
          .tryLoad(state.activeShips.first, selected)
          .acceptance
          .isAccepted,
      isTrue,
    );
  });

  test('One fully checked target is automatic; multiple require player in point order', () {
    final state = fleet(
      a: ship('z'),
      b: ship('a'),
      c: ship('m'),
      reversed: true,
    );
    final selected = cargo('selected');
    final multiple = targets.evaluate(state, selected, matching: accept);
    expect(multiple.decision, ShipTargetDecision.playerChoice);
    expect(multiple.validTargets.map((c) => c.ship.id.value), ['z', 'a', 'm']);
    expect(multiple.automaticTarget, isNull);
    final single = targets.evaluate(
      state,
      selected,
      matching: (s, c) => s.id == id('a')
          ? CargoMatchingDecision.accepted
          : CargoMatchingDecision.rejected,
    );
    expect(single.decision, ShipTargetDecision.automatic);
    expect(single.automaticTarget!.ship.id, id('a'));
    expect(single.automaticTarget!.point.id, id('port-b'));
    final none = targets.evaluate(
      state,
      selected,
      matching: (s, c) => CargoMatchingDecision.rejected,
    );
    expect(none.decision, ShipTargetDecision.noTarget);
    expect(none.capacityCandidates.length, 3);
    expect(none.validTargets, isEmpty);
    expect(
      targets.evaluate(fleet(), selected).decision,
      ShipTargetDecision.noTarget,
    );
  });

  test('A deferred alternative prevents premature automatic or no-target decisions', () {
    final state = fleet(a: ship('a'), b: ship('b'));
    for (final other in [
      CargoMatchingDecision.accepted,
      CargoMatchingDecision.rejected,
    ]) {
      final result = targets.evaluate(
        state,
        cargo('selected'),
        matching: (s, c) =>
            s.id == id('a') ? other : CargoMatchingDecision.deferred,
      );
      expect(result.decision, ShipTargetDecision.incomplete);
      expect(result.automaticTarget, isNull);
    }
  });

  test('Capacity and weight rejection are independent, equality at weight is allowed', () {
    final roomy = ship(
      'roomy',
      units: 6,
      weight: 20,
      loaded: [cargo('loaded', units: 4, weight: 16)],
    );
    final state = fleet(a: roomy);
    final tooHeavy = targets.evaluate(
      state,
      cargo('heavy', units: 2, weight: 5),
      matching: accept,
    );
    expect(tooHeavy.decision, ShipTargetDecision.noTarget);
    expect(tooHeavy.candidates.single.capacity.issues, [
      CargoAcceptanceIssue.weightLimit,
    ]);
    final fits = flow.tryLoad(
      state,
      roomy.id,
      cargo('fits', units: 2, weight: 4),
      matching: accept,
    );
    expect(fits.isSuccess, isTrue);
    expect(fits.fleet.activeShips.single.remainingWeight, 0);
    expect(fits.fleet.activeShips.single.remainingCapacity, 0);
    expect(roomy.usedCapacity, 4);
    final noRoom = targets.evaluate(
      fits.fleet,
      cargo('extra'),
      matching: accept,
    );
    expect(
      noRoom.candidates.single.capacity.issues,
      contains(CargoAcceptanceIssue.insufficientCapacity),
    );
  });

  test('Selected targets are rechecked against full, replaced and unknown current ships', () {
    final original = fleet(
      a: ship('a', units: 1),
      waiting: [ship('replacement')],
    );
    final selected = cargo('selected');
    expect(
      targets.evaluate(original, selected, matching: accept).decision,
      ShipTargetDecision.automatic,
    );
    final loaded = flow
        .tryLoad(original, id('a'), cargo('other'), matching: accept)
        .fleet;
    final staleFull = flow.tryLoad(loaded, id('a'), selected, matching: accept);
    expect(staleFull.issue, ShipFlowIssue.acceptanceRejected);
    expect(staleFull.fleet, same(loaded));
    final replaced = flow.departReady(loaded).fleet;
    expect(
      flow.tryLoad(replaced, id('a'), selected, matching: accept).issue,
      ShipFlowIssue.shipNotActive,
    );
    expect(
      flow.tryLoad(replaced, id('missing'), selected, matching: accept).issue,
      ShipFlowIssue.shipNotFound,
    );
    expect(
      targets
          .evaluateSelected(replaced, id('a'), selected, matching: accept)
          .isAccepted,
      isFalse,
    );
    final rejected = flow.tryLoad(
      original,
      id('a'),
      selected,
      matching: (s, c) => CargoMatchingDecision.rejected,
    );
    expect(rejected.fleet, same(original));
    expect(rejected.acceptance!.issues, [
      CargoAcceptanceIssue.matchingRejected,
    ]);
  });

  test('Local fleet loading preserves source identity, other points, queue and departure configuration', () {
    final destination = ship('a', conditions: [id('future-balance')]);
    final other = ship('b');
    final state = fleet(a: destination, b: other, waiting: [ship('queued')]);
    final selected = cargo('selected');
    final update = flow.tryLoad(
      state,
      destination.id,
      selected,
      matching: accept,
    );
    expect(update.fleet.shipById(destination.id)!.loadedCargo, [
      same(selected),
    ]);
    expect(
      update.fleet.shipById(destination.id)!.departureConditionIds,
      destination.departureConditionIds,
    );
    expect(selected.sourceWagonId, id('source'));
    expect(update.fleet.shipById(other.id), same(other));
    expect(update.fleet.queue, same(state.queue));
    expect(state.shipById(destination.id)!.loadedCargo, isEmpty);
    expect(update.preventsUndo, isFalse);
  });

  test('Readiness requires nonempty target, not merely maximum weight', () {
    final empty = ship('empty');
    final heavy = ship(
      'heavy',
      weight: 2,
      loaded: [cargo('heavy-cargo', weight: 2)],
    );
    final state = fleet(a: empty, b: heavy, waiting: [ship('queued')]);
    expect(flow.readiness(state, empty.id).issue, ShipReadinessIssue.emptyShip);
    expect(
      flow.readiness(state, heavy.id).issue,
      ShipReadinessIssue.targetNotReached,
    );
    expect(
      flow.readiness(state, id('missing')).issue,
      ShipReadinessIssue.shipNotFound,
    );
    final failed = flow.departShip(state, heavy.id);
    expect(failed.issue, ShipFlowIssue.shipNotReady);
    expect(failed.fleet, same(state));
    expect(failed.departures, isEmpty);
    expect(failed.arrivals, isEmpty);
    expect(failed.preventsUndo, isFalse);
  });

  test('Configured extra departure rules defer without a checker and never fake balance', () {
    final readyCapacity = ship(
      'a',
      units: 1,
      loaded: [cargo('a-cargo')],
      conditions: [id('cargo-balance')],
    );
    final state = fleet(a: readyCapacity, waiting: [ship('next')]);
    expect(
      flow.readiness(state, readyCapacity.id).readiness,
      ShipReadiness.incomplete,
    );
    expect(
      flow.departShip(state, readyCapacity.id).issue,
      ShipFlowIssue.departureIncomplete,
    );
    for (final decision in [
      ShipConditionDecision.rejected,
      ShipConditionDecision.deferred,
    ]) {
      final failed = flow.departShip(
        state,
        readyCapacity.id,
        conditions: (s) => decision,
      );
      expect(failed.fleet, same(state));
      expect(failed.departures, isEmpty);
    }
    expect(
      flow
          .departShip(
            state,
            readyCapacity.id,
            conditions: (s) => ShipConditionDecision.satisfied,
          )
          .departures
          .length,
      1,
    );
  });

  test('Preview is a non-consuming redacted first-three projection for all queue lengths', () {
    for (var count = 0; count <= 5; count++) {
      final input = [for (var i = 0; i < count; i++) ship('s$i')];
      final queue = ShipQueue(ships: input);
      final preview = queue.preview;
      expect(preview.map((p) => p.id), input.take(3).map((s) => s.id));
      expect(preview, everyElement(isA<ShipPreview>()));
      if (preview.isNotEmpty) {
        expect(preview.first.totalUnits, 3);
        expect(preview.first.targetUnits, 3);
        expect(preview.first.maxWeight, 10);
      }
      expect(() => preview.clear(), throwsUnsupportedError);
      expect(queue.ships, input);
      final take = queue.takeNext();
      expect(take.ship, count == 0 ? isNull : same(input.first));
      expect(take.remaining.ships, input.skip(1));
      expect(queue.ships, input);
    }
  });

  test('Departure preserves manifest and point identity; replacement receives no outgoing load', () {
    final outgoing = full('outgoing');
    final incoming = ship('incoming');
    final original = fleet(a: outgoing, waiting: [incoming, ship('later')]);
    final result = flow.departShip(original, outgoing.id);
    final record = result.departures.single;
    expect(record.pointId, id('port-a'));
    expect(record.ship, same(outgoing));
    expect(record.ship.loadedCargo.single.sourceWagonId, id('source'));
    expect(record.replacement, same(incoming));
    expect(result.fleet.pointById(record.pointId)!.ship, same(incoming));
    expect(incoming.loadedCargo, isEmpty);
    expect(result.fleet.departedShips, [outgoing]);
    expect(result.fleet.queue.ships.single.id, id('later'));
    expect(result.preventsUndo, isTrue);
    expect(original.departedShips, isEmpty);
    expect(original.queue.ships.first, same(incoming));
  });

  test(
    'Two departures use fixed points and FIFO independently of input order',
    () {
      for (final reversed in [false, true]) {
        final staying = ship('stay');
        final initial = fleet(
          a: full('a'),
          b: staying,
          c: full('c'),
          waiting: [ship('d'), ship('e'), ship('f')],
          reversed: reversed,
        );
        final result = flow.departReady(initial);
        expect(result.departures.map((d) => d.pointId.value), [
          'port-a',
          'port-c',
        ]);
        expect(result.arrivals.map((a) => a.ship.id.value), ['d', 'e']);
        expect(result.fleet.pointById(id('port-b'))!.ship, same(staying));
        expect(result.fleet.queue.ships.single.id, id('f'));
      }
    },
  );

  test('Three departures tolerate insufficient queue and do not recurse into full arrivals', () {
    final initial = fleet(
      a: full('a'),
      b: full('b'),
      c: full('c'),
      waiting: [full('incoming')],
      reversed: true,
    );
    final checked = <EntityId>[];
    final result = flow.departReady(
      initial,
      conditions: (s) {
        checked.add(s.id);
        return ShipConditionDecision.satisfied;
      },
    );
    expect(checked, [id('a'), id('b'), id('c')]);
    expect(result.departures.length, 3);
    expect(result.fleet.departedShips.map((s) => s.id.value), ['a', 'b', 'c']);
    expect(result.fleet.activeShips.single.id, id('incoming'));
    expect(result.fleet.pointById(id('port-b'))!.ship, isNull);
    expect(result.fleet.pointById(id('port-c'))!.ship, isNull);
    expect(result.queueExhausted, isTrue);
    final drained = flow.departReady(result.fleet);
    expect(drained.fleet.activeShips, isEmpty);
    expect(drained.fleet.loadingPoints.length, 3);
    expect(drained.fleet.departedShips.length, 4);
    expect(flow.departReady(drained.fleet).fleet, same(drained.fleet));
  });

  test(
    'Empty queue permits active ships, empty points and all-departed state',
    () {
      final state = fleet(a: full('a'), b: ship('staying'));
      final update = flow.departReady(state);
      expect(update.fleet.pointById(id('port-a'))!.ship, isNull);
      expect(update.fleet.activeShips.single.id, id('staying'));
      expect(update.queueExhausted, isTrue);
      expect(update.isSuccess, isTrue);
      expect(update.arrivals, isEmpty);
    },
  );

  test('External producers append valid definitions without reordering or activating', () {
    final original = fleet(
      a: ship('active'),
      waiting: [ship('first')],
      departed: [ship('gone')],
    );
    final result = flow.enqueue(original, [ship('second'), ship('third')]);
    expect(result.fleet.queue.ships.map((s) => s.id.value), [
      'first',
      'second',
      'third',
    ]);
    expect(result.arrivals, isEmpty);
    expect(result.fleet.activeShips, original.activeShips);
    for (final duplicate in ['active', 'first', 'gone']) {
      final failure = flow.enqueue(original, [ship(duplicate)]);
      expect(failure.issue, ShipFlowIssue.invalidData);
      expect(failure.fleet, same(original));
      expect(failure.arrivals, isEmpty);
      expect(failure.departures, isEmpty);
    }
  });

  test('Cargo IDs and size definitions remain consistent across every lifecycle partition', () {
    final load = cargo('shared', sizeId: 'size');
    final active = ship('active', loaded: [load]);
    expect(
      () => fleet(
        a: active,
        waiting: [
          ship('other', loaded: [load]),
        ],
      ),
      throwsArgumentError,
    );
    final conflict = cargo('different', units: 2, sizeId: 'size');
    expect(
      () => fleet(
        a: active,
        departed: [
          ship('other', loaded: [conflict]),
        ],
      ),
      throwsArgumentError,
    );
    final state = fleet(a: ship('empty'), departed: [active]);
    expect(
      targets.evaluate(state, load, matching: accept).decision,
      ShipTargetDecision.invalidData,
    );
    expect(
      targets.evaluate(state, conflict, matching: accept).decision,
      ShipTargetDecision.invalidData,
    );
    expect(
      flow.tryLoad(state, id('empty'), conflict, matching: accept).fleet,
      same(state),
    );
    expect(
      flow
          .tryLoad(state, id('empty'), load, matching: accept)
          .acceptance!
          .issues,
      [CargoAcceptanceIssue.duplicateCargoId],
    );
    expect(
      flow.enqueue(state, [
        ship('new', loaded: [conflict]),
      ]).fleet,
      same(state),
    );
  });

  test(
    'All snapshots, inputs and operation collections are defensively immutable',
    () {
      final loaded = [cargo('loaded')];
      final conditions = [id('future-condition')];
      final outgoing = ship(
        'a',
        units: 1,
        loaded: loaded,
        conditions: conditions,
      );
      final waiting = [ship('next')];
      final points = [
        LoadingPoint(id: id('port-a'), ship: outgoing),
        LoadingPoint(id: id('port-b')),
        LoadingPoint(id: id('port-c')),
      ];
      final departed = <Ship>[];
      final state = ShipFleet(
        loadingPoints: points,
        queue: ShipQueue(ships: waiting),
        departedShips: departed,
      );
      loaded.clear();
      conditions.clear();
      waiting.clear();
      points.clear();
      departed.add(ship('external'));
      expect(state.loadingPoints.length, 3);
      expect(state.queue.ships.length, 1);
      expect(state.departedShips, isEmpty);
      expect(outgoing.loadedCargo.length, 1);
      expect(outgoing.departureConditionIds.length, 1);
      final result = flow.departReady(
        state,
        conditions: (s) => ShipConditionDecision.satisfied,
      );
      final selection = targets.evaluate(
        fleet(a: ship('target')),
        cargo('new'),
        matching: accept,
      );
      for (final collection in <List<dynamic>>[
        state.loadingPoints,
        state.activeShips,
        state.knownShips,
        state.queue.ships,
        state.departedShips,
        outgoing.loadedCargo,
        outgoing.departureConditionIds,
        result.departures,
        result.arrivals,
        result.readiness,
        result.fleet.departedShips,
        selection.candidates,
        selection.validTargets,
        selection.capacityCandidates,
      ]) {
        expect(() => collection.clear(), throwsUnsupportedError);
      }
    },
  );
}
