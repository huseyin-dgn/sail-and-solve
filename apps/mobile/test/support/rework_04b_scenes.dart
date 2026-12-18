import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/cargo_balance_level.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/physical_content_routing.dart';

void applyBalance(HarborSession s, GameCommandResult? r) {
  expect(r?.isApplied, isTrue, reason: '${r?.issue}/${r?.transfer?.issue}');
  if (s.transition != null) s.finishAnimation(s.transition!.serial);
}

({DenseArenaLevel level, HarborSession session, EntityId ship, EntityId output})
izmirThree({
  bool beforeLast = false,
  bool balanced = false,
  HarborSession? session,
}) {
  final entry = PhysicalContentRouting.campaign().levels[2];
  final level = PhysicalContentRouting.journeyLevel(entry.id);
  final s =
      session ??
      HarborSession(configuration: level.configuration, autoTick: false);
  final member = s.state.transfer.allCargo
      .firstWhere((c) => c.id.value.endsWith('/linked-0'))
      .id;
  s.setInteractionArea(s.state.transfer.locate(member)!.areaId!);
  final pick = s.select(member)!;
  final group = pick.linkedGroup!;
  final ship = s.view.activeShips.last.id;
  final distribution = group.distributions.firstWhere(
    (d) => d.assignments.values.every((v) => v == ship),
  );
  final ids = group.group!.memberIds;
  applyBalance(
    s,
    s.moveGroup(
      pick,
      distribution,
      balanceRegions: {
        ids[0]: CargoRegion.frontLeft,
        ids[1]: balanced ? CargoRegion.rearRight : CargoRegion.rearLeft,
        ids[2]: CargoRegion.frontRight,
      },
    ),
  );
  final raw = s.state.transfer.allCargo
      .firstWhere((c) => c.id.value.endsWith('/gold'))
      .id;
  s.setInteractionArea(s.state.transfer.locate(raw)!.areaId!);
  final choice = HarborSession.queries
      .transformations(s.state, areaId: s.interactionAreaId)
      .choices
      .singleWhere((c) => c.sources.containsKey(raw));
  applyBalance(
    s,
    s.transform(
      TransformCargo(
        sessionId: s.state.sessionId,
        expectedVersion: s.state.version,
        stationId: choice.stationId,
        recipeId: choice.recipeId,
        sources: choice.sources,
        areaId: choice.areaId,
      ),
    ),
  );
  final output = s.state.transfer.transformation!.outputs.single.cargo.id;
  while (s.view.futureMove.pending.isNotEmpty) {
    applyBalance(s, s.waitFutureMove(untilNext: true));
  }
  if (!beforeLast)
    applyBalance(
      s,
      s.move(
        s.select(output)!,
        CargoDestination.ship(ship),
        balanceRegion: balanced ? CargoRegion.rearLeft : CargoRegion.rearRight,
      ),
    );
  return (level: level, session: s, ship: ship, output: output);
}

({DenseArenaLevel level, HarborSession session, EntityId ship, EntityId heavy})
legalRecovery() {
  final level = CargoBalanceDevelopmentLevel.build(manualPlacement: true);
  final s = HarborSession(configuration: level.configuration, autoTick: false);
  final ship = EntityId('red-a');
  for (final pair in [(0, 0), (1, 0), (0, 3), (1, 3)]) {
    final id = DenseArenaExamples.cargoId(
      ArenaExample.medium,
      pair.$1,
      pair.$2,
    );
    applyBalance(
      s,
      s.move(
        s.select(id)!,
        CargoDestination.ship(ship),
        balanceRegion: CargoRegion.frontLeft,
      ),
    );
  }
  return (
    level: level,
    session: s,
    ship: ship,
    heavy: DenseArenaExamples.cargoId(ArenaExample.medium, 1, 0),
  );
}
