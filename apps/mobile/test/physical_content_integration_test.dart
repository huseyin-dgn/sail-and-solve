// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/development/arena_layout.dart';
import 'package:mobile/development/physical_development_content.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/physical_cargo_token.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

void main() {
  test('certified physical content retains exact geometry and layer order', () {
    final level = PhysicalDevelopmentContent.journey();
    final geometry =
        level.configuration.initialTransfer.yard.physicalIndex!.geometry;
    expect(level.layout.placements, hasLength(8));
    expect(level.layout.size, geometry.profile.size);
    for (final entry in geometry.placements.entries) {
      final p = level.layout.byId[entry.key]!;
      expect(identical(p.physicalFootprint, entry.value.footprint), isTrue);
      expect(p.layer, entry.value.layer);
    }
    final lower = level.layout.placements.firstWhere(
      (p) => p.cargoId.value.endsWith('/red-a'),
    );
    final upper = level.layout.placements.firstWhere(
      (p) => p.cargoId.value.endsWith('/cross-blue'),
    );
    expect(lower.x, upper.x);
    expect(lower.y, upper.y);
    expect(
      level.layout.backToFront.indexOf(upper),
      greaterThan(level.layout.backToFront.indexOf(lower)),
    );
  });

  testWidgets('diagonal polygon excludes bounding-box corner from taps', (
    tester,
  ) async {
    final id = EntityId('diagonal');
    final p = ArenaPlacement.fromPhysical(
      PhysicalCargoPlacement(
        cargoId: id,
        layer: 0,
        footprint: PhysicalFootprint(
          origin: const PhysicalPoint(40, 10),
          longAxis: const PhysicalPoint(30, 40),
          sideAxis: const PhysicalPoint(-16, 12),
        ),
      ),
    );
    final cargo = CargoContainer(
      id: id,
      size: CargoSize(id: EntityId('small'), capacityUnits: 1, weight: 1),
      properties: CargoProperties(colorId: EntityId('red')),
    );
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: p.width * 4,
              height: p.height * 4,
              child: PhysicalCargoToken(
                cargo: cargo,
                placement: p,
                onTap: () => taps++,
              ),
            ),
          ),
        ),
      ),
    );
    final bounds = tester.getRect(find.byKey(const ValueKey('arena-diagonal')));
    final path = PhysicalCargoClipper(p).getClip(bounds.size);
    expect(path.contains(const Offset(1, 1)), isFalse);
    await tester.tapAt(bounds.topLeft + const Offset(1, 1));
    expect(taps, 0);
    expect(path.contains(bounds.size.center(Offset.zero)), isTrue);
    await tester.tapAt(bounds.center);
    expect(taps, 1);
  });

  test(
    'certified physical Journey completes and persists in its own campaign',
    () async {
      final store = TestStore();
      final owner = await proof.owner(store);
      addTearDown(owner.dispose);
      final campaign = PhysicalDevelopmentContent.journeyCampaign();
      final wave = PhysicalAllMechanicsDevelopment.journey();
      final controller = JourneyController(
        app: owner,
        campaign: campaign,
        levelId: campaign.startLevelId,
        autoTick: false,
      );
      addTearDown(controller.dispose);
      final s = controller.harbor;
      for (final step in wave.physicalCertificate!.steps) {
        final command = decodeGameCommand({
          ...Map<String, Object?>.from(step['command'] as Map),
          'session': s.state.sessionId.value,
          'version': s.state.version,
        }, s.state);
        _applyCommand(s, command);
      }
      expect(s.state.status, GameSessionStatus.won);
      await controller.pendingSave;
      expect(controller.saveStatus, JourneySaveStatus.saved);
      final reopened = await proof.owner(store);
      addTearDown(reopened.dispose);
      expect(campaign.complete(reopened.journeyProgress(campaign)), isTrue);
      expect(reopened.journeyProgress(proof.campaign).records, isEmpty);
    },
  );

  test('physical Endless controller saves and restores pending group with exact layout', () async {
    final store = TestStore();
    final owner = await proof.owner(store);
    addTearDown(owner.dispose);
    final config = PhysicalDevelopmentContent.endless(checkpointInterval: 4);
    final c = EndlessController(
      app: owner,
      configuration: config,
      sessionId: EntityId('physical-run'),
      autoTick: false,
    );
    final s = c.harbor;
    expect(c.level.layout.placements, hasLength(8));
    // Convert and ship the independent gold root first, then reserve the
    // entire linked group. These are real UI/session commands, not fake state.
    final area = s.configuration.consequence!.areas.last.id;
    s.setInteractionArea(area);
    final convert = const GameEngine()
        .transformationOptions(s.state, areaId: area)
        .choices
        .firstWhere((x) => x.recipeId.value.endsWith('/convert'));
    proof.apply(
      s,
      s.transform(
        TransformCargo(
          sessionId: s.state.sessionId,
          expectedVersion: s.state.version,
          stationId: convert.stationId,
          recipeId: convert.recipeId,
          sources: convert.sources,
          areaId: convert.areaId,
        ),
      ),
    );
    final output = s.state.transfer.transformation!.outputs.single.cargo;
    final selected = s.select(output.id)!;
    proof.apply(
      s,
      s.move(
        selected,
        CargoDestination.ship(selected.options.targets.single.shipId),
      ),
    );
    final group = s.configuration.linkedCargo!.groups.single;
    final linked = s.select(group.memberIds.first)!;
    proof.apply(
      s,
      s.moveGroup(linked, linked.linkedGroup!.distributions.single),
    );
    expect(s.state.futureMoves.pending.single.members, hasLength(3));
    expect(
      s.state.futureMoves.pending.single.members.every(
        (m) => m.balanceReservation != null,
      ),
      isTrue,
    );
    expect(c.journal.lastCompactionError, isNull);
    expect(c.journal.snapshot(c.lease.ownerKey)['schema'], 2);
    final oldMoves = s.state.movesUsed;
    final layout = s.state.transfer.yard.physicalLayoutData;
    await c.pauseAndSave();
    expect(c.saveStatus, EndlessSaveStatus.saved);
    c.dispose();
    final reopened = await proof.owner(store);
    addTearDown(reopened.dispose);
    final resumed = EndlessController(
      app: reopened,
      configuration: PhysicalDevelopmentContent.endless(checkpointInterval: 4),
      sessionId: EntityId('physical-resumed'),
      autoTick: false,
      resume: true,
    );
    addTearDown(resumed.dispose);
    expect(resumed.harbor.state.status, GameSessionStatus.paused);
    expect(resumed.harbor.state.movesUsed, oldMoves);
    expect(resumed.harbor.state.transfer.yard.physicalLayoutData, layout);
    expect(resumed.level.layout.placements, hasLength(8));
    expect(
      resumed.harbor.state.futureMoves.pending.single.members,
      hasLength(3),
    );
    proof.apply(resumed.harbor, resumed.harbor.resume());
    proof.apply(resumed.harbor, resumed.harbor.waitFutureMove(untilNext: true));
    expect(resumed.harbor.state.futureMoves.pending, isEmpty);
    expect(
      resumed.harbor.state.transfer.fleet.departedShips.any(
        (ship) => ship.id.value.endsWith('/ship-gold'),
      ),
      isTrue,
    );
  });
}

/// Rebind the certified finite actions to the real application session. The
/// UI-facing methods still query current ownership, legal targets and version.
void _applyCommand(HarborSession s, GameCommand command) {
  if (command is TransformCargo) {
    if (command.areaId != null) s.setInteractionArea(command.areaId!);
    proof.apply(s, s.transform(command));
  } else if (command is TransferCargo) {
    final t = command.transfer;
    if (t.areaId != null) s.setInteractionArea(t.areaId!);
    proof.apply(
      s,
      s.move(
        s.select(t.cargoId)!,
        t.destination,
        confirmStorage: t.confirmStorage,
      ),
    );
  } else if (command is TransferCargoGroup) {
    final t = command.transfer;
    if (t.areaId != null) s.setInteractionArea(t.areaId!);
    final group = s.configuration.linkedCargo!.group(t.groupId)!;
    final selected = s.select(group.memberIds.first)!;
    final distribution = selected.linkedGroup!.distributions.singleWhere(
      (d) =>
          d.assignments.length == t.assignments.length &&
          t.assignments.entries.every((e) => d.assignments[e.key] == e.value),
    );
    proof.apply(s, s.moveGroup(selected, distribution));
  } else if (command is WaitFutureMove) {
    proof.apply(s, s.waitFutureMove(untilNext: command.untilNext));
  } else {
    throw StateError('Unsupported development certificate action');
  }
}
