part of 'game_engine.dart';

enum TransformationIssue {
  disabled,
  stationNotFound,
  recipeNotFound,
  areaAccessDenied,
  sourceChanged,
  sourceUnsupported,
  blocked,
  locked,
  inputMismatch,
  partialGroup,
  capacity,
  outputFull,
  insufficientRights,
  moveLimit,
  commitRejected,
  integrity,
}

final class TransformCargo extends GameCommand {
  TransformCargo({
    required super.sessionId,
    required int super.expectedVersion,
    required this.stationId,
    required this.recipeId,
    required Map<EntityId, CargoAddress> sources,
    this.areaId,
  }) : sources = Map.unmodifiable(sources);
  final EntityId stationId, recipeId;
  final EntityId? areaId;

  /// Ordered input slots; all owner addresses are revalidated at commit.
  final Map<EntityId, CargoAddress> sources;
}

final class TransformationPlan {
  TransformationPlan({
    this.issue,
    this.recipe,
    this.station,
    Iterable<CargoLocation> inputs = const [],
    this.areaId,
  }) : inputs = List.unmodifiable(inputs);
  final TransformationIssue? issue;
  final TransformationRecipe? recipe;
  final TransformationStation? station;
  final EntityId? areaId;
  final List<CargoLocation> inputs;
  bool get isValid => issue == null;
}

final class TransformationChoice {
  TransformationChoice({
    required this.stationId,
    required this.recipeId,
    required Map<EntityId, CargoAddress> sources,
    required this.areaId,
  }) : sources = Map.unmodifiable(sources);
  final EntityId stationId, recipeId;
  final EntityId? areaId;
  final Map<EntityId, CargoAddress> sources;
}

final class TransformationOptions {
  TransformationOptions(
    Iterable<TransformationChoice> choices, {
    this.isIncomplete = false,
    Iterable<TransformationIssue> issues = const [],
  }) : choices = List.unmodifiable(choices),
       issues = Set.unmodifiable(issues);
  final List<TransformationChoice> choices;
  final bool isIncomplete;

  /// Actual preflight failures for matching candidates, without cargo identities.
  final Set<TransformationIssue> issues;
}

final class TransformationResult {
  const TransformationResult(this.state, this.record);
  final CargoTransferState state;
  final CargoTransformationRecord record;
}

CargoTransferState _withTransformation(
  CargoTransferState transfer,
  TransformationConfiguration? configuration,
  CargoMatchingEngine matching,
) {
  if (transfer.transformation != null)
    throw ArgumentError('Cannot inject transformation history at startup');
  if (configuration?.enabled != true) return transfer;
  if (transfer.cargoIds.any((id) => id.value.startsWith('ct/')))
    throw ArgumentError('Reserved transformation ID namespace');
  final areas = transfer.consequence?.configuration;
  for (final station in configuration!.stations) {
    if (areas?.enabled == true
        ? station.areaIds.isEmpty ||
              station.areaIds.any((id) => areas!.area(id) == null)
        : station.areaIds.isNotEmpty)
      throw ArgumentError('Invalid station area access');
  }
  final sizes = <CargoContainer>[...transfer.allCargo];
  for (final recipe in configuration.recipes) {
    for (var i = 0; i < recipe.outputs.length; i++) {
      final spec = recipe.outputs[i];
      final cargo = CargoContainer(
        id: EntityId('recipe-check-${recipe.id.value}-$i'),
        size: spec.size,
        properties: spec.properties,
      );
      if (matching.validateCargoIdentities(cargo).isNotEmpty)
        throw ArgumentError('Invalid recipe output identities');
      sizes.add(cargo);
    }
  }
  requireConsistentSizes(sizes);
  final knownSizes = {for (final cargo in sizes) cargo.size.id: cargo.size}
      .values
      .toList();
  for (final recipe in configuration.recipes) {
    for (final condition in recipe.inputConditionIds) {
      _validateRecipeCondition(matching, condition, knownSizes);
    }
  }
  return CargoTransferState(
    yard: transfer.yard,
    fleet: transfer.fleet,
    storage: transfer.storage,
    consequence: transfer.consequence,
    remainingRetrievals: transfer.remainingRetrievals,
    transformation: TransformationState(
      lineage: CargoLineage.initial(transfer.allCargo),
      remainingRights: {
        for (final station in configuration.stations)
          station.id: station.rights,
      },
    ),
  );
}

/// Authoring-only satisfiability check through the existing matcher. Positive
/// feature tests can all hold together. Size/weight/units come from authored
/// CargoSize definitions; no new matching semantics or gameplay solver exists.
void _validateRecipeCondition(
  CargoMatchingEngine matching,
  EntityId condition,
  List<CargoSize> sizes,
) {
  final catalog = matching.catalog;
  if (!catalog.conditions.containsKey(condition))
    throw ArgumentError('Unknown recipe condition');
  var checked = 0;
  for (final size in sizes) {
    for (final color in <EntityId?>[...catalog.colorIds, null]) {
      for (final category in <EntityId?>[...catalog.categoryIds, null]) {
        for (final concept in <EntityId?>[...catalog.conceptIds, null]) {
          if (++checked > 10000)
            throw ArgumentError(
              'Recipe condition exceeds supported authoring validation budget',
            );
          final candidate = CargoContainer(
            id: EntityId('recipe-condition-check'),
            size: size,
            properties: CargoProperties(
              colorId: color,
              categoryId: category,
              wordId: concept,
              featureIds: catalog.featureIds,
            ),
          );
          if (matching.evaluateCondition(condition, candidate).status ==
              CargoMatchStatus.matched)
            return;
        }
      }
    }
  }
  throw ArgumentError(
    'Recipe condition is contradictory or has no authored size/weight realization',
  );
}

extension TransformationEngine on GameEngine {
  TransformationPlan prepareTransformation(
    GameState state,
    TransformCargo command,
  ) {
    TransformationPlan no(TransformationIssue issue) =>
        TransformationPlan(issue: issue);
    final config = state.configuration.transformation;
    if (config?.enabled != true) return no(TransformationIssue.disabled);
    final station = config!.stationById(command.stationId);
    if (station == null || !station.enabled)
      return no(TransformationIssue.stationNotFound);
    final recipe = config.recipeById(command.recipeId);
    if (recipe == null || !station.recipeIds.contains(recipe.id))
      return no(TransformationIssue.recipeNotFound);
    if (recipe.consumeMove && state.moveLimitReached)
      return no(TransformationIssue.moveLimit);
    if ((state.transfer.transformation!.remainingRights[station.id] ?? 0) <
        recipe.rightCost)
      return no(TransformationIssue.insufficientRights);
    final consequence = state.configuration.consequence;
    if (consequence?.enabled == true &&
        (!station.areaIds.contains(command.areaId) || command.areaId == null)) {
      return no(TransformationIssue.areaAccessDenied);
    }
    if (consequence?.enabled != true && command.areaId != null)
      return no(TransformationIssue.areaAccessDenied);
    if (command.sources.length != recipe.inputConditionIds.length)
      return no(TransformationIssue.inputMismatch);
    final inputs = <CargoLocation>[];
    final transfers = state.configuration.transfersFor(state);
    for (final entry in command.sources.entries) {
      final source = state.transfer.locate(entry.key);
      if (source == null || source.address != entry.value)
        return no(TransformationIssue.sourceChanged);
      if (source.kind == CargoLocationKind.storage &&
          transfers.storageLockedFor(source.address.ownerId))
        return no(TransformationIssue.locked);
      if (state.futureMoves.isLocked(entry.key))
        return no(TransformationIssue.locked);
      if (!source.isActive || !source.isAccessible)
        return no(TransformationIssue.blocked);
      final kind = switch (source.kind) {
        CargoLocationKind.activeWagon => TransformationSource.activeWagon,
        CargoLocationKind.storage => TransformationSource.storage,
        CargoLocationKind.transferPoint => TransformationSource.transferPoint,
        CargoLocationKind.stationOutput => TransformationSource.stationOutput,
        _ => null,
      };
      if (!recipe.sources.contains(kind) ||
          (kind == TransformationSource.stationOutput &&
              source.address.ownerId != station.id))
        return no(TransformationIssue.sourceUnsupported);
      if (consequence?.enabled == true &&
          !transfers
              .sourceAreas(state.transfer, source)
              .any((a) => a.id == command.areaId)) {
        return no(TransformationIssue.areaAccessDenied);
      }
      if (state.configuration.matching
              .evaluateCondition(
                recipe.inputConditionIds[inputs.length],
                source.cargo,
              )
              .status !=
          CargoMatchStatus.matched) {
        return no(TransformationIssue.inputMismatch);
      }
      final group = state.configuration.linkedCargo?.groupFor(entry.key);
      if (group != null &&
          (recipe.groupPolicy !=
                  TransformationGroupPolicy.completeGroupsToIndependent ||
              !command.sources.keys.toSet().containsAll(group.memberIds)))
        return no(TransformationIssue.partialGroup);
      if (group == null &&
          state.configuration.groupStatus(source.cargo) !=
              CargoGroupStatus.independent)
        return no(TransformationIssue.partialGroup);
      inputs.add(source);
    }
    final units = inputs.fold<int>(0, (n, s) => n + s.cargo.capacityUnits);
    if (units > station.capacityUnits || units > recipe.requiredCapacity)
      return no(TransformationIssue.capacity);
    final bay = state.transfer.transformation!.outputs
        .where(
          (e) =>
              e.stationId == station.id &&
              !command.sources.containsKey(e.cargo.id),
        )
        .fold<int>(0, (n, e) => n + e.cargo.capacityUnits);
    if (bay + recipe.outputs.fold<int>(0, (n, o) => n + o.size.capacityUnits) >
        station.outputCapacityUnits)
      return no(TransformationIssue.outputFull);
    return TransformationPlan(
      recipe: recipe,
      station: station,
      inputs: inputs,
      areaId: command.areaId,
    );
  }

  /// Bounded immediate-choice search only. Exhaustion is incomplete, never deadlock.
  TransformationOptions transformationOptions(
    GameState state, {
    EntityId? areaId,
    EntityId? stationId,
    EntityId? recipeId,
    Set<EntityId> selectedIds = const {},
    bool visibleOnly = false,
  }) {
    final config = state.configuration.transformation;
    if (config?.enabled != true) return TransformationOptions(const []);
    var budget = config!.candidateBudget;
    final choices = <TransformationChoice>[];
    final issues = <TransformationIssue>{};
    final seen = <String>{};
    final pool = state.transfer.allCargo.toList()
      ..sort((a, b) => a.id.value.compareTo(b.id.value));
    for (final station in config.stations.where(
      (s) => stationId == null || s.id == stationId,
    )) {
      final areas = state.configuration.consequence?.enabled == true
          ? station.areaIds
                .where((a) => areaId == null || a == areaId)
                .cast<EntityId?>()
                .toList()
          : <EntityId?>[null];
      if (areas.isEmpty) issues.add(TransformationIssue.areaAccessDenied);
      for (final area in areas) {
        for (final recipe in config.recipes.where(
          (r) =>
              station.recipeIds.contains(r.id) &&
              (recipeId == null || r.id == recipeId) &&
              (!visibleOnly || r.visibility == MatchVisibility.visible),
        )) {
          if (!station.enabled) {
            issues.add(TransformationIssue.stationNotFound);
            continue;
          }
          if ((state.transfer.transformation!.remainingRights[station.id] ??
                  0) <
              recipe.rightCost) {
            issues.add(TransformationIssue.insufficientRights);
            continue;
          }
          if (recipe.consumeMove && state.moveLimitReached) {
            issues.add(TransformationIssue.moveLimit);
            continue;
          }
          final stack = <List<CargoContainer>>[[]];
          while (stack.isNotEmpty) {
            if (budget-- <= 0)
              return TransformationOptions(
                choices,
                isIncomplete: true,
                issues: issues,
              );
            final selected = stack.removeLast();
            if (selected.length == recipe.inputConditionIds.length) {
              final ids = selected.map((c) => c.id).toSet();
              if (!ids.containsAll(selectedIds)) continue;
              final keyIds = ids.map((id) => id.value).toList()..sort();
              final key =
                  '${station.id}/${recipe.id}/$area/${keyIds.join('|')}';
              if (!seen.add(key)) continue;
              final sources = {
                for (final c in selected)
                  c.id: state.transfer.locate(c.id)!.address,
              };
              final command = TransformCargo(
                sessionId: state.sessionId,
                expectedVersion: state.version,
                stationId: station.id,
                recipeId: recipe.id,
                sources: sources,
                areaId: area,
              );
              final plan = prepareTransformation(state, command);
              if (plan.isValid)
                choices.add(
                  TransformationChoice(
                    stationId: station.id,
                    recipeId: recipe.id,
                    sources: sources,
                    areaId: area,
                  ),
                );
              else
                issues.add(plan.issue!);
              continue;
            }
            for (final cargo in pool.reversed) {
              if (selected.any((c) => c.id == cargo.id) ||
                  state.configuration.matching
                          .evaluateCondition(
                            recipe.inputConditionIds[selected.length],
                            cargo,
                          )
                          .status !=
                      CargoMatchStatus.matched)
                continue;
              final source = state.transfer.locate(cargo.id)!;
              final kind = switch (source.kind) {
                CargoLocationKind.activeWagon =>
                  TransformationSource.activeWagon,
                CargoLocationKind.storage => TransformationSource.storage,
                CargoLocationKind.transferPoint =>
                  TransformationSource.transferPoint,
                CargoLocationKind.stationOutput =>
                  TransformationSource.stationOutput,
                _ => null,
              };
              if (!recipe.sources.contains(kind) ||
                  (kind == TransformationSource.stationOutput &&
                      source.address.ownerId != station.id)) {
                issues.add(TransformationIssue.sourceUnsupported);
                continue;
              }
              if (!source.isActive || !source.isAccessible) {
                issues.add(TransformationIssue.blocked);
                continue;
              }
              if (state.futureMoves.isLocked(cargo.id)) {
                issues.add(TransformationIssue.locked);
                continue;
              }
              stack.add([...selected, cargo]);
            }
          }
        }
      }
    }
    if (choices.isEmpty && issues.isEmpty)
      issues.add(TransformationIssue.inputMismatch);
    return TransformationOptions(choices, issues: issues);
  }

  GameCommandResult _transform(GameState state, TransformCargo command) {
    GameCommandResult no(TransformationIssue issue) => GameCommandResult._(
      state,
      GameCommandStatus.rejected,
      issue: GameCommandIssue.transformationRejected,
      transformationIssue: issue,
    );
    final plan = prepareTransformation(state, command);
    if (!plan.isValid) return no(plan.issue!);
    final recipe = plan.recipe!, station = plan.station!;
    if ((recipe.consumeMove && state.movesUsed + 1 <= state.movesUsed) ||
        (recipe.advanceTurn && state.turn + 1 <= state.turn))
      return GameCommandResult._(
        state,
        GameCommandStatus.rejected,
        issue: GameCommandIssue.counterOverflow,
      );
    var yard = state.transfer.yard;
    var storage = state.transfer.storage;
    var consequence = state.transfer.consequence;
    final previous = state.transfer.transformation!;
    final sequence = previous.lineage.nextSequence;
    final operationId = EntityId('ct/${state.version + 1}/$sequence');
    final outputs = [
      for (var i = 0; i < recipe.outputs.length; i++)
        CargoContainer(
          id: EntityId('${operationId.value}/$i'),
          size: recipe.outputs[i].size,
          properties: recipe.outputs[i].properties,
        ),
    ];
    final consumed = command.sources.keys.toSet();
    try {
      for (final input in plan.inputs) {
        if (input.kind == CargoLocationKind.activeWagon) {
          final removal = const CargoRemoval().tryRemove(
            yard,
            trainId: input.trainId!,
            wagonId: input.address.ownerId,
            cargoId: input.cargo.id,
          );
          if (!removal.isSuccess) return no(TransformationIssue.sourceChanged);
          yard = removal.yard;
        } else if (input.kind == CargoLocationKind.storage) {
          final source = input.address.ownerId == storage.id
              ? storage
              : consequence!.additionalStorages.firstWhere(
                  (s) => s.id == input.address.ownerId,
                );
          final pop = const StorageFlow().pop(source, input.cargo.id);
          if (!pop.isSuccess) return no(TransformationIssue.sourceChanged);
          if (source.id == storage.id) {
            storage = pop.storage;
          } else {
            consequence = consequence!.withContents(
              additionalStorages: consequence.additionalStorages.map(
                (s) => s.id == source.id ? pop.storage : s,
              ),
            );
          }
        } else if (input.kind == CargoLocationKind.transferPoint) {
          consequence = consequence!.withContents(
            cargo: consequence.cargo.where((e) => e.cargo.id != input.cargo.id),
          );
        }
      }
      final flowEvents = <GameEvent>[];
      for (final train
          in plan.inputs.map((s) => s.trainId).whereType<EntityId>().toSet()) {
        final flow = const TrainFlow().advance(yard, train);
        yard = flow.yard;
        flowEvents.addAll([
          for (final id in flow.departedWagonIds)
            GameEvent(GameEventKind.wagonDeparted, subjectId: id),
          for (final id in flow.activatedWagonIds)
            GameEvent(GameEventKind.wagonActivated, subjectId: id),
        ]);
      }
      final record = CargoTransformationRecord(
        id: operationId,
        recipeId: recipe.id,
        recipeVersion: recipe.version,
        sequence: sequence,
        stateVersion: state.version + 1,
        stationId: station.id,
        areaId: command.areaId,
        rightCost: recipe.rightCost,
        inputIds: command.sources.keys,
        outputs: outputs,
        sourceAddresses: plan.inputs.map((s) => s.address),
        retiredGroupIds: plan.inputs
            .map(
              (s) => state.configuration.linkedCargo?.groupFor(s.cargo.id)?.id,
            )
            .whereType<EntityId>(),
      );
      final transformed = TransformationState(
        lineage: previous.lineage.append(record),
        remainingRights: {
          ...previous.remainingRights,
          station.id: previous.remainingRights[station.id]! - recipe.rightCost,
        },
        outputs: [
          ...previous.outputs.where((e) => !consumed.contains(e.cargo.id)),
          for (final cargo in outputs)
            TransformationOutput(
              cargo: cargo,
              stationId: station.id,
              areaId: command.areaId,
            ),
        ],
      );
      final transfer = CargoTransferState(
        yard: yard,
        fleet: state.transfer.fleet,
        storage: storage,
        consequence: consequence,
        remainingRetrievals: state.transfer.remainingRetrievals,
        transformation: transformed,
      );
      if (transformationCommitCheck?.call(transfer) == false)
        return no(TransformationIssue.commitRejected);
      final result = TransformationResult(transfer, record);
      final events = [
        GameEvent(
          GameEventKind.cargoTransformed,
          subjectId: operationId,
          ownerId: station.id,
        ),
        ...flowEvents,
        for (final source in const CargoAccessibility().newlyAccessibleCargo(
          state.transfer.yard,
          yard,
        ))
          GameEvent(
            GameEventKind.cargoOpened,
            subjectId: source.cargoId,
            ownerId: source.wagon.id,
          ),
      ];
      if (state.futureMoves.pending.isNotEmpty) {
        return _futureStep(
          state,
          transfer: transfer,
          consumeMove: recipe.consumeMove,
          advanceTurn: recipe.advanceTurn,
          events: events,
          transformation: result,
        );
      }
      final next = GameState._(
        runtime: state.runtime,
        activeElapsedMilliseconds: state.activeElapsedMilliseconds,
        sessionId: state.sessionId,
        configuration: state.configuration,
        transfer: transfer,
        futureMoves: state.futureMoves,
        status: GameSessionStatus.active,
        turn: state.turn + (recipe.advanceTurn ? 1 : 0),
        movesUsed: state.movesUsed + (recipe.consumeMove ? 1 : 0),
        version: state.version + 1,
        undoRemaining: state.undoRemaining,
        history: UndoHistoryEntry._(
          state,
          command,
          null,
          transformation: result,
          moveCost: recipe.consumeMove ? 1 : 0,
          turnCost: recipe.advanceTurn ? 1 : 0,
        ),
        undoBarrierVersion: state.undoBarrierVersion,
        checkpoint: state.checkpoint,
        checkpointRestoresUsed: state.checkpointRestoresUsed,
        lineage: state._lineage,
        requiresTransferVersion: true,
      );
      return _complete(
        next,
        transformation: result,
        events: [
          ...events,
          if (recipe.consumeMove)
            GameEvent(GameEventKind.moveConsumed, value: next.movesUsed),
          if (recipe.advanceTurn)
            GameEvent(GameEventKind.turnAdvanced, value: next.turn),
        ],
      );
    } on ArgumentError {
      return no(TransformationIssue.integrity);
    }
  }
}
