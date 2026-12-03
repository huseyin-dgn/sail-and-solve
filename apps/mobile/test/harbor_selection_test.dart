import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_drag_controller.dart';
import 'package:mobile/application/harbor_selection_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/cargo_balance_level.dart';
import 'package:mobile/development/consequence_level.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/future_move_level.dart';
import 'package:mobile/development/linked_cargo_level.dart';
import 'package:mobile/development/transformation_level.dart';

EntityId id(String s) => EntityId(s);
EntityId cid(int w, int i) =>
    DenseArenaExamples.cargoId(ArenaExample.medium, w, i);

GameConfiguration global(GameConfiguration c) {
  final old = c.initialTransfer;
  return GameConfiguration(
    id: id('global-${c.id.value}'),
    mode: c.mode,
    initialTransfer: CargoTransferState(
      yard: TrainYard(
        trains: old.yard.trains,
        blockers: [ArenaBlocker(cargoId: cid(1, 1), blockerId: cid(0, 0))],
      ),
      fleet: old.fleet,
      storage: old.storage,
      remainingRetrievals: old.remainingRetrievals,
      consequence: old.consequence,
    ),
    matchingCatalog: c.matching.catalog,
    futureMove: c.futureMove,
    linkedCargo: c.linkedCargo,
    transformation: c.transformation,
    groups: c.groups,
    departureConditions: c.departureConditions,
    undoLimit: c.undoLimit,
    checkpointPolicy: c.checkpointPolicy,
    moveLimit: c.moveLimit,
  );
}

void main() {
  test(
    'profile revocation during a flight permanently rejects old callbacks',
    () {
      final s = HarborSession(
        configuration: DenseArenaExamples.build(ArenaExample.medium)
            .configuration,
      );
      final drag = HarborDragController(s);
      final tap = HarborSelectionController(s, drag);
      addTearDown(() {
        tap.dispose();
        drag.dispose();
        s.dispose();
      });
      tap.select(cid(0, 0));
      tap.send(CargoDestination.ship(id('red-a')));
      final serial = s.transition!.serial;
      expect(s.busy, isTrue);
      s.invalidateOwner();
      final revoked = s.state;
      s.finishAnimation(serial);
      expect(s.resume(), isNull);
      s.restart();
      expect(s.state, same(revoked));
      expect(s.canInteract, isFalse);
      expect(s.select(cid(0, 3)), isNull);
      expect(tap.selection, isNull);
    },
  );
  test('compatible transformation inputs accumulate without owning or consuming cargo', () {
    final s = HarborSession(
      configuration: TransformationDevelopmentLevel.build().configuration,
    );
    final drag = HarborDragController(s);
    final tap = HarborSelectionController(s, drag);
    addTearDown(() {
      tap.dispose();
      drag.dispose();
      s.dispose();
    });
    final before = s.state;
    expect(tap.select(cid(0, 0)), isTrue);
    expect(tap.select(cid(0, 3)), isTrue);
    expect(tap.transformationInputs, {cid(0, 0), cid(0, 3)});
    expect(tap.contains(cid(0, 3)), isTrue);
    expect(s.state, same(before));
    expect(tap.select(cid(0, 3)), isTrue);
    expect(tap.transformationInputs, {cid(0, 0)});
    tap.clear();
    expect(tap.transformationInputs, isEmpty);
  });
  for (final make in [
    FutureMoveDevelopmentLevel.build,
    () => ConsequenceDevelopmentLevel.build(),
    () => LinkedCargoDevelopmentLevel.build(),
    () => CargoBalanceDevelopmentLevel.build(combined: true),
    () => TransformationDevelopmentLevel.build(combined: true),
  ]) {
    final level = make();
    test('global selection integrates ${level.configuration.id}', () {
      final s = HarborSession(configuration: global(level.configuration));
      final drag = HarborDragController(s);
      final tap = HarborSelectionController(s, drag);
      addTearDown(() {
        tap.dispose();
        drag.dispose();
        s.dispose();
      });
      final before = s.state;
      expect(tap.select(cid(0, 0)), isTrue);
      expect(s.state, same(before));
      expect(
        s.state.transfer.locate(cid(1, 1))!.blockingCargoIds,
        contains(cid(0, 0)),
      );
      GameCommandResult? result;
      if (s.configuration.transformation != null) {
        final choice = HarborSession.queries
            .transformations(s.state, areaId: s.interactionAreaId)
            .choices
            .firstWhere((c) => c.sources.containsKey(cid(0, 0)));
        result = s.transform(
          TransformCargo(
            sessionId: s.state.sessionId,
            expectedVersion: s.state.version,
            stationId: choice.stationId,
            recipeId: choice.recipeId,
            sources: choice.sources,
            areaId: s.interactionAreaId,
          ),
        );
      } else if (tap.selection!.linkedGroup != null) {
        final d = tap.selection!.linkedGroup!.distributions.first;
        while (tap.member != null) {
          final target = CargoDestination.ship(d.assignments[tap.member]!);
          expect(tap.accepts(target), isTrue);
          result = tap.send(target);
          if (result != null) break;
          expect(s.state, same(before));
        }
      } else {
        final target = CargoDestination.ship(
          tap.selection!.options.targets.first.shipId,
        );
        expect(tap.accepts(target), isTrue);
        result = tap.send(target);
      }
      expect(
        result?.isApplied,
        isTrue,
        reason: '${result?.issue}/${result?.transformationIssue}',
      );
      expect(tap.selection, isNull);
      s.finishAnimation(s.transition!.serial);
      if (s.state.futureMoves.isLocked(cid(0, 0))) {
        expect(
          s.state.transfer.locate(cid(1, 1))!.blockingCargoIds,
          contains(cid(0, 0)),
        );
        final r = s.waitFutureMove(untilNext: true)!;
        expect(r.isApplied, isTrue);
        s.finishAnimation(s.transition!.serial);
      }
      expect(
        s.state.transfer.locate(cid(1, 1))!.blockingCargoIds,
        isNot(contains(cid(0, 0))),
      );
    });
  }
  test('toggle, change, invalid destination, duplicate callback and stale selection', () {
    final s = HarborSession(
      configuration: DenseArenaExamples.build(ArenaExample.medium)
          .configuration,
    );
    final drag = HarborDragController(s);
    final tap = HarborSelectionController(s, drag);
    addTearDown(() {
      tap.dispose();
      drag.dispose();
      s.dispose();
    });
    final before = s.state;
    expect(tap.select(cid(0, 0)), isTrue);
    expect(tap.select(cid(0, 0)), isTrue);
    expect(tap.selection, isNull);
    expect(tap.select(cid(0, 3)), isTrue);
    expect(tap.select(cid(0, 0)), isTrue);
    expect(tap.send(CargoDestination.ship(id('blue-a'))), isNull);
    expect(s.state, same(before));
    expect(tap.selection!.cargoId, cid(0, 0));
    expect(tap.send(CargoDestination.ship(id('red-a')))!.isApplied, isTrue);
    expect(tap.send(CargoDestination.ship(id('red-a'))), isNull);
    expect(s.state.movesUsed, 1);
    s.finishAnimation(s.transition!.serial);
    expect(tap.select(cid(0, 3)), isTrue);
    s.restart();
    expect(tap.selection, isNull);
    expect(tap.send(CargoDestination.ship(id('red-a'))), isNull);
    expect(s.state.movesUsed, 0);
    tap.select(cid(0, 0));
    s.pause();
    expect(tap.selection, isNull);
    expect(tap.select(cid(0, 0)), isFalse);
    expect(drag.begin(cid(0, 0)), isNull);
    expect(
      s.move(
        s.select(cid(0, 0)) ??
            HarborSelection(
              before.sessionId,
              before.version,
              cid(0, 0),
              before.transfer.locate(cid(0, 0))!.address,
              HarborSession.queries.selectCargo(before, cid(0, 0)),
            ),
        CargoDestination.ship(id('red-a')),
      ),
      isNull,
    );
  });
  test(
    'storage selection waits for target and confirmation, preserving LIFO',
    () {
      final s = HarborSession(
        configuration: DenseArenaExamples.build(ArenaExample.simple)
            .configuration,
      );
      final drag = HarborDragController(s);
      final tap = HarborSelectionController(s, drag);
      addTearDown(() {
        tap.dispose();
        drag.dispose();
        s.dispose();
      });
      final cid = DenseArenaExamples.cargoId(ArenaExample.simple, 0, 0);
      final r = s.move(s.select(cid)!, CargoDestination.ship(id('red-a')))!;
      expect(r.isApplied, isTrue);
      s.finishAnimation(s.transition!.serial);
      final before = s.state;
      expect(tap.select(cid), isTrue);
      expect(s.state, same(before));
      expect(
        tap.send(CargoDestination.storage(s.view.storage.id))!.isApplied,
        isTrue,
      );
      expect(
        s.state.transfer.remainingRetrievals,
        before.transfer.remainingRetrievals - 1,
      );
      s.finishAnimation(s.transition!.serial);
      expect(tap.select(cid), isTrue);
      expect(tap.send(CargoDestination.ship(id('red-b')))!.isApplied, isTrue);
    },
  );
}
