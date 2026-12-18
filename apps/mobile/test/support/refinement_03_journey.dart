import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/physical_content_routing.dart';

/// Production Journey 2, replayed only through public session commands.
({DenseArenaLevel level, HarborSession session, List<String> commands})
journeyTwo({
  bool strand = true,
  bool beforeSplit = false,
  int crossings = 2,
  HarborSession? session,
}) {
  final entry = PhysicalContentRouting.campaign().levels[1];
  final level = PhysicalContentRouting.journeyLevel(entry.id);
  final s =
      session ??
      HarborSession(configuration: level.configuration, autoTick: false);
  final log = <String>[];
  void apply(GameCommandResult? result, String description) {
    if (result?.isApplied != true)
      throw StateError(
        '$description: ${result?.issue}/${result?.transfer?.issue}',
      );
    log.add(description);
    if (s.transition != null) s.finishAnimation(s.transition!.serial);
  }

  void focus(EntityId cargo) {
    final source = s.state.transfer.locate(cargo)!;
    final areas = s.configuration
        .transfersFor(s.state)
        .sourceAreas(s.state.transfer, source);
    s.setInteractionArea(areas.first.id);
  }

  void load(EntityId cargo) {
    focus(cargo);
    final selection = s.select(cargo)!;
    apply(
      s.move(
        selection,
        CargoDestination.ship(selection.options.targets.first.shipId),
      ),
      'load ${cargo.value}',
    );
  }

  void transform(String kind) {
    final choice = const GameEngine()
        .transformationOptions(s.state)
        .choices
        .firstWhere((c) => c.recipeId.value.endsWith('/$kind'));
    s.setInteractionArea(choice.areaId!);
    apply(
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
      'transform $kind',
    );
    for (final output in s.state.transfer.transformation!.outputs.toList())
      load(output.cargo.id);
  }

  void cross(String name) {
    final id = EntityId('endless/17/initial/$name');
    focus(id);
    final selected = s.select(id)!;
    final route = selected.options.areaTargets.single;
    apply(s.move(selected, route.destination), 'cross $name');
    s.setInteractionArea(route.targetAreaId);
  }

  transform('convert');
  for (final name in [
    'red-cover-1',
    'blue-cover-2-0',
    'blue-cover-2-1',
    'blue-cover-1-0',
  ]) {
    load(
      s.state.transfer.allCargo
          .firstWhere((c) => c.id.value.endsWith('/$name'))
          .id,
    );
  }
  if (beforeSplit) {
    s.setInteractionArea(s.configuration.consequence!.areas.last.id);
    return (level: level, session: s, commands: log);
  }
  transform('split');
  cross('cross-blue');
  load(EntityId('endless/17/initial/cross-blue'));
  if (strand) {
    for (final name in ['red-a', 'red-b'].take(crossings)) {
      cross(name);
    }
  } else {
    transform('merge');
  }
  return (level: level, session: s, commands: log);
}
