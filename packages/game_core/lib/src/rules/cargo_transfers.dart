import '../entities/cargo_balance.dart';
import '../entities/cargo_container.dart';
import '../entities/cargo_transfer_state.dart';
import '../entities/consequence.dart';
import '../entities/entity_id.dart';
import '../entities/future_move.dart';
import '../entities/linked_cargo.dart';
import '../entities/ship_fleet.dart';
import '../entities/temporary_storage.dart';
import '../entities/train_yard.dart';
import 'cargo_acceptance.dart';
import 'cargo_accessibility.dart';
import 'ship_flow.dart';
import 'ship_targets.dart';
import 'storage_flow.dart';
import 'train_flow.dart';

part 'consequence_transfers.dart';
part 'linked_cargo_transfers.dart';

enum CargoGroupStatus { independent, linked, unknown }

/// Must use authoritative group data, be pure and deterministic. Null/unknown
/// never proves independence. Group movement uses the separate atomic command.
typedef CargoGroupCheck = CargoGroupStatus Function(CargoContainer cargo);

enum CargoDestinationKind { ship, storage, wagon, areaTransfer, transformation }

final class CargoDestination {
  const CargoDestination.transformation(EntityId id)
    : ownerId = id,
      kind = CargoDestinationKind.transformation,
      targetAreaId = null,
      directShipId = null;
  const CargoDestination.ship([this.ownerId])
    : kind = CargoDestinationKind.ship,
      targetAreaId = null,
      directShipId = null;
  const CargoDestination.storage(EntityId id)
    : ownerId = id,
      kind = CargoDestinationKind.storage,
      targetAreaId = null,
      directShipId = null;
  const CargoDestination.wagon(EntityId id)
    : ownerId = id,
      kind = CargoDestinationKind.wagon,
      targetAreaId = null,
      directShipId = null;
  const CargoDestination.areaTransfer({
    required EntityId pointId,
    required EntityId targetAreaId,
    this.directShipId,
  }) : targetAreaId = targetAreaId,
       ownerId = pointId,
       kind = CargoDestinationKind.areaTransfer;
  final EntityId? targetAreaId, directShipId;
  final CargoDestinationKind kind;
  final EntityId? ownerId;
}

final class CargoTransferCommand {
  const CargoTransferCommand({
    required this.cargoId,
    required this.source,
    required this.destination,
    this.confirmStorage = false,
    this.areaId,
    this.balanceRegion,
  });
  final CargoRegion? balanceRegion;
  final EntityId? areaId;
  final EntityId cargoId;
  final CargoAddress source;
  final CargoDestination destination;

  /// Explicit normal wagon-to-storage choice; querying is never confirmation.
  final bool confirmStorage;
}

enum CargoTransferIssue {
  cargoNotFound,
  sourceChanged,
  sourceInactive,
  sourceBlocked,
  cargoShipped,
  unsupportedRoute,
  targetNotFound,
  targetInactive,
  targetInvalid,
  targetSelectionRequired,
  acceptanceIncomplete,
  noShipTarget,
  storageFull,
  storageNotTop,
  storageConfirmationRequired,
  shipTargetAvailable,
  noRetrievalRights,
  groupNotEvaluated,
  linkedCargoUnsupported,
  linkedCargoNotRetrievable,
  globalIntegrity,
  storagePending,
  cargoPending,
  pendingLimitReached,
  consequenceDisabled,
  areaRequired,
  areaAccessDenied,
  areaSourceMismatch,
  transferPointInvalid,
  transferDirectionDenied,
  areaPolicyRequired,
  delayedAreaTransferUnsupported,
  cargoBalanceUnsupported,
  cargoBalanceReservationPolicyRequired,
  cargoBalanceVacancyPolicyRequired,
}

enum CargoMoveDecision {
  automaticShip,
  shipChoice,
  storageConfirmation,
  retrieval,
  noOption,
  incomplete,
  invalid,
}

final class CargoMoveOptions {
  const CargoMoveOptions._(
    this.decision, {
    this.location,
    this.targets,
    this.issue,
  });
  final CargoMoveDecision decision;
  final CargoLocation? location;
  final ShipTargetResult? targets;
  final CargoTransferIssue? issue;
}

final class CargoTransferResult {
  CargoTransferResult._(
    this.state, {
    this.issue,
    this.linkedIssue,
    this.groupId,
    Iterable<CargoLocation> groupSources = const [],
    Iterable<CargoLocation> groupDestinations = const [],
    this.options,
    this.acceptance,
    this.before,
    this.after,
    this.trainFlow,
    this.shipFlow,
    this.emptiedWagonId,
    this.retrievalsSpent = 0,
    Iterable<CargoSource> newlyAccessible = const [],
  }) : newlyAccessible = List.unmodifiable(newlyAccessible),
       groupSources = List.unmodifiable(groupSources),
       groupDestinations = List.unmodifiable(groupDestinations);
  final EntityId? groupId;
  final LinkedCargoIssue? linkedIssue;
  final List<CargoLocation> groupSources, groupDestinations;
  List<EntityId> get movedCargoIds => !isExecuted
      ? const []
      : groupId == null
      ? [cargoId!]
      : groupSources.map((s) => s.cargo.id).toList(growable: false);
  final CargoTransferState state;
  final CargoTransferIssue? issue;
  final CargoMoveOptions? options;
  final CargoAcceptanceResult? acceptance;
  final CargoLocation? before;

  /// Actual committed location, including departed manifest after auto-departure.
  final CargoLocation? after;
  final TrainFlowResult? trainFlow;
  final ShipFlowResult? shipFlow;
  final EntityId? emptiedWagonId;
  final int retrievalsSpent;
  final List<CargoSource> newlyAccessible;
  bool get isExecuted => issue == null && before != null && after != null;
  EntityId? get cargoId => isExecuted ? before!.cargo.id : null;
  bool get preventsUndo => shipFlow?.preventsUndo ?? false;
}

/// Validated source/target proposal; does not move cargo or run any flow.
final class CargoTransferPlan {
  const CargoTransferPlan._(
    this.source,
    this.shipId,
    this.rejection, {
    this.areaId,
    this.storage,
    this.point,
    this.targetAreaId,
  });
  final EntityId? areaId, targetAreaId;
  final TemporaryStorage? storage;
  final AreaTransferPoint? point;
  final CargoLocation? source;
  final EntityId? shipId;
  final CargoTransferResult? rejection;
  bool get isValid => rejection == null;
}

/// Publishes one combined state only after both owners and their flows validate.
/// Policies must be pure/deterministic, as in the GC-04 admission contract.
final class CargoTransfers {
  const CargoTransfers({
    this.matching,
    this.groups,
    this.departureConditions,
    this.linked,
    this.futureConfiguration,
    this.futureState,
    this.deferShipDepartures = false,
    this.completingBalanceReservations = const {},
  });
  final Map<EntityId, CargoBalanceReservation> completingBalanceReservations;
  final LinkedCargoConfiguration? linked;
  final FutureMoveConfiguration? futureConfiguration;
  final FutureMoveState? futureState;
  final bool deferShipDepartures;
  Map<EntityId, ShipReservation> get reservations =>
      futureState?.reservations ?? const {};
  bool storageLockedFor(EntityId storageId) =>
      futureState?.pending.any(
        (operation) =>
            operation.source.kind == CargoLocationKind.storage &&
            operation.source.ownerId == storageId,
      ) ??
      false;
  final CargoMatchingCheck? matching;
  final CargoGroupCheck? groups;
  final ShipDepartureCheck? departureConditions;

  bool _unsupportedBalance(CargoTransferState state) =>
      state.hasCargoBalance &&
      ((futureConfiguration?.enabled == true ||
              futureState?.pending.isNotEmpty == true) &&
          futureConfiguration?.balanceReservationOrder == null);

  /// Stable ship-local positions, then ordinal cargo ID for group members.
  /// Manual choices are required only on manual ships. A completing operation
  /// uses its original immutable reservation, never a new player choice.
  bool validBalanceChoices(
    CargoTransferState state,
    Map<EntityId, EntityId> targets,
    Map<EntityId, CargoRegion> regions,
  ) {
    if (!targets.keys.toSet().containsAll(regions.keys)) return false;
    for (final entry in targets.entries) {
      final balance = state.fleet.shipById(entry.value)?.balance;
      final selected = regions[entry.key];
      final reserved = completingBalanceReservations[entry.key];
      if (balance?.configuration.manualPlacement == true) {
        if (selected == null && reserved == null) return false;
        if (reserved != null && selected != null && selected != reserved.region)
          return false;
      } else if (selected != null) {
        return false;
      }
    }
    return true;
  }

  Map<EntityId, CargoBalanceReservation> allocateBalance(
    CargoTransferState state,
    Map<EntityId, EntityId> targets, {
    Map<EntityId, CargoRegion> regions = const {},
  }) {
    if (!validBalanceChoices(state, targets, regions)) {
      throw ArgumentError('Invalid manual balance choice');
    }
    final next = <EntityId, int>{};
    final result = <EntityId, CargoBalanceReservation>{};
    final ids = targets.keys.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    for (final id in ids) {
      final ship = state.fleet.shipById(targets[id]!)!;
      final balance = ship.balance;
      if (balance == null) continue;
      final reserved = completingBalanceReservations[id];
      final position =
          reserved?.sequence ??
          next[ship.id] ??
          futureState?.nextBalanceSequence(ship) ??
          balance.nextSequence;
      result[id] =
          reserved ??
          CargoBalanceReservation(
            position,
            balance.configuration.manualPlacement
                ? regions[id]!
                : balance.configuration.loadingOrder[position %
                      balance.configuration.loadingOrder.length],
          );
      next[ship.id] = position + 1;
    }
    return Map.unmodifiable(result);
  }

  CargoTransferIssue? _sourceIssue(CargoLocation? location) {
    if (location == null) return CargoTransferIssue.cargoNotFound;
    if (futureState?.isLocked(location.cargo.id) ?? false)
      return CargoTransferIssue.cargoPending;
    if (location.isShipped) return CargoTransferIssue.cargoShipped;
    if (!location.isActive) return CargoTransferIssue.sourceInactive;
    if (!location.isAccessible)
      return location.kind == CargoLocationKind.storage
          ? CargoTransferIssue.storageNotTop
          : CargoTransferIssue.sourceBlocked;
    return null;
  }

  CargoMoveOptions options(
    CargoTransferState state,
    EntityId cargoId, {
    EntityId? areaId,
    EntityId? shipAreaId,
  }) {
    final location = state.locate(cargoId);
    if (_unsupportedBalance(state))
      return CargoMoveOptions._(
        CargoMoveDecision.incomplete,
        location: location,
        issue: CargoTransferIssue.cargoBalanceReservationPolicyRequired,
      );
    final sourceIssue = _sourceIssue(location);
    if (sourceIssue != null)
      return CargoMoveOptions._(
        CargoMoveDecision.invalid,
        location: location,
        issue: sourceIssue,
      );
    final selected = location!;
    final areaIssue = _areaIssue(state, selected, areaId);
    if (areaIssue != null)
      return CargoMoveOptions._(
        areaIssue == CargoTransferIssue.areaRequired
            ? CargoMoveDecision.incomplete
            : CargoMoveDecision.invalid,
        location: selected,
        issue: areaIssue,
      );
    final area = _areaFor(state, selected, areaId);
    final storage = _areaStorage(state, area);
    final storageLocked = storageLockedFor(storage.id);
    if (selected.kind == CargoLocationKind.transferPoint &&
        (futureConfiguration?.delayFor(cargoId) ?? 0) > 0) {
      final cost = state.consequence!.configuration
          .point(selected.address.ownerId)!
          .releaseCost;
      if (cost == null || !cost.consumeMove || !cost.advanceTurn) {
        return CargoMoveOptions._(
          CargoMoveDecision.incomplete,
          location: selected,
          issue: CargoTransferIssue.areaPolicyRequired,
        );
      }
    }

    final group = linked?.groupFor(selected.cargo.id) != null
        ? CargoGroupStatus.linked
        : groups?.call(selected.cargo) ?? CargoGroupStatus.unknown;
    if (group == CargoGroupStatus.unknown)
      return CargoMoveOptions._(
        CargoMoveDecision.incomplete,
        location: selected,
        issue: CargoTransferIssue.groupNotEvaluated,
      );
    if (group == CargoGroupStatus.linked)
      return CargoMoveOptions._(
        CargoMoveDecision.invalid,
        location: selected,
        issue: selected.kind == CargoLocationKind.activeShip
            ? CargoTransferIssue.linkedCargoNotRetrievable
            : CargoTransferIssue.linkedCargoUnsupported,
      );
    if (selected.kind == CargoLocationKind.activeShip) {
      if (state.fleet.shipById(selected.address.ownerId)?.balance != null &&
          state.fleet
                  .shipById(selected.address.ownerId)!
                  .balance!
                  .configuration
                  .vacancyPolicy ==
              null) {
        return CargoMoveOptions._(
          CargoMoveDecision.incomplete,
          location: selected,
          issue: CargoTransferIssue.cargoBalanceVacancyPolicyRequired,
        );
      }
      final issue = storageLocked
          ? CargoTransferIssue.storagePending
          : state.remainingRetrievals == 0
          ? CargoTransferIssue.noRetrievalRights
          : !storage.canAccept(selected.cargo)
          ? CargoTransferIssue.storageFull
          : null;
      return CargoMoveOptions._(
        issue == null
            ? CargoMoveDecision.retrieval
            : CargoMoveDecision.noOption,
        location: selected,
        issue: issue,
      );
    }
    final targets = const ShipTargets().evaluate(
      state.fleet,
      selected.cargo,
      matching: matching,
      reservations: reservations,
      allowedPointIds: shipAreaId == null
          ? area?.loadingPointIds
          : state.consequence!.configuration.area(shipAreaId)!.loadingPointIds,
    );
    if ((futureConfiguration?.delayFor(cargoId) ?? 0) > 0 &&
        targets.validTargets.isNotEmpty &&
        (futureState?.pending.length ?? 0) >= futureConfiguration!.maxPending) {
      return CargoMoveOptions._(
        CargoMoveDecision.noOption,
        location: selected,
        targets: targets,
        issue: CargoTransferIssue.pendingLimitReached,
      );
    }
    if (storageLocked &&
        targets.decision == ShipTargetDecision.noTarget &&
        (selected.kind == CargoLocationKind.activeWagon ||
            _pointMayStore(state, selected))) {
      return CargoMoveOptions._(
        CargoMoveDecision.noOption,
        location: selected,
        targets: targets,
        issue: CargoTransferIssue.storagePending,
      );
    }
    final decision = switch (targets.decision) {
      ShipTargetDecision.automatic => CargoMoveDecision.automaticShip,
      ShipTargetDecision.playerChoice => CargoMoveDecision.shipChoice,
      ShipTargetDecision.incomplete => CargoMoveDecision.incomplete,
      ShipTargetDecision.invalidData => CargoMoveDecision.invalid,
      ShipTargetDecision.noTarget =>
        (selected.kind == CargoLocationKind.activeWagon ||
                    _pointMayStore(state, selected)) &&
                storage.canAccept(selected.cargo)
            ? CargoMoveDecision.storageConfirmation
            : CargoMoveDecision.noOption,
    };
    final issue = switch (decision) {
      CargoMoveDecision.incomplete => CargoTransferIssue.acceptanceIncomplete,
      CargoMoveDecision.invalid => CargoTransferIssue.globalIntegrity,
      CargoMoveDecision.noOption =>
        (selected.kind == CargoLocationKind.activeWagon ||
                _pointMayStore(state, selected))
            ? CargoTransferIssue.storageFull
            : CargoTransferIssue.noShipTarget,
      _ => null,
    };
    return CargoMoveOptions._(
      decision,
      location: selected,
      targets: targets,
      issue: issue,
    );
  }

  CargoTransferPlan prepare(
    CargoTransferState state,
    CargoTransferCommand command,
  ) {
    CargoTransferPlan fail(
      CargoTransferIssue issue, {
      CargoMoveOptions? options,
      CargoAcceptanceResult? acceptance,
    }) => CargoTransferPlan._(
      null,
      null,
      CargoTransferResult._(
        state,
        issue: issue,
        options: options,
        acceptance: acceptance,
      ),
    );
    final location = state.locate(command.cargoId);
    final sourceIssue = _sourceIssue(location);
    if (sourceIssue != null)
      return fail(sourceIssue, options: options(state, command.cargoId));
    final source = location!;
    if (source.address != command.source)
      return fail(CargoTransferIssue.sourceChanged);
    final areaIssue = _areaIssue(state, source, command.areaId);
    if (areaIssue != null) return fail(areaIssue);
    final area = _areaFor(state, source, command.areaId);
    final storage = _areaStorage(state, area);
    final destination = command.destination;
    AreaTransferPoint? areaPoint;
    if (destination.kind == CargoDestinationKind.areaTransfer) {
      final issue = _areaTransferIssue(state, source, command);
      if (issue != null) return fail(issue);
      areaPoint = state.consequence!.configuration.point(destination.ownerId!)!;
      if (areaPoint.policy == AreaTransferPolicy.unlimitedHolding) {
        if (command.balanceRegion != null)
          return fail(CargoTransferIssue.targetInvalid);
        return CargoTransferPlan._(
          source,
          null,
          null,
          areaId: area!.id,
          storage: storage,
          point: areaPoint,
          targetAreaId: destination.targetAreaId,
        );
      }
    }
    if (source.kind == CargoLocationKind.transferPoint &&
        costFor(state, command) == null)
      return fail(CargoTransferIssue.areaPolicyRequired);

    final toShip =
        destination.kind == CargoDestinationKind.ship || areaPoint != null;
    final toStorage = destination.kind == CargoDestinationKind.storage;
    final fromWagon = source.kind == CargoLocationKind.activeWagon;
    final fromStorage = source.kind == CargoLocationKind.storage;
    final fromPoint = source.kind == CargoLocationKind.transferPoint;
    final retrieval = source.kind == CargoLocationKind.activeShip && toStorage;
    if (!((fromWagon && (toShip || toStorage)) ||
        (fromStorage && toShip) ||
        (source.kind == CargoLocationKind.stationOutput && toShip) ||
        (fromPoint &&
            (toShip || (toStorage && _pointMayStore(state, source)))) ||
        retrieval))
      return fail(CargoTransferIssue.unsupportedRoute);
    if (toStorage && storageLockedFor(storage.id))
      return fail(CargoTransferIssue.storagePending);
    if (toStorage && destination.ownerId != storage.id)
      return fail(CargoTransferIssue.targetNotFound);
    final requestedShip = areaPoint == null
        ? destination.ownerId
        : destination.directShipId;
    if (toShip && requestedShip != null) {
      final status = state.fleet.statusOf(requestedShip);
      if (status == null) return fail(CargoTransferIssue.targetNotFound);
      if (status != ShipLifecycle.active)
        return fail(CargoTransferIssue.targetInactive);
    }
    // No cached options/token are trusted: all selection is from this snapshot.
    final available = options(
      state,
      command.cargoId,
      areaId: command.areaId,
      shipAreaId: areaPoint == null ? null : destination.targetAreaId,
    );
    if (available.decision == CargoMoveDecision.invalid ||
        available.decision == CargoMoveDecision.incomplete)
      return fail(available.issue!, options: available);
    if (available.issue == CargoTransferIssue.pendingLimitReached)
      return fail(available.issue!, options: available);
    EntityId? shipId;
    if (toShip) {
      final candidates = available.targets!.validTargets;
      shipId = requestedShip;
      if (shipId != null && !candidates.any((c) => c.ship.id == shipId)) {
        final candidate = available.targets!.candidates
            .where((c) => c.ship.id == shipId)
            .firstOrNull;
        return fail(
          CargoTransferIssue.targetInvalid,
          options: available,
          acceptance: candidate?.acceptance,
        );
      }
      if (candidates.isEmpty)
        return fail(CargoTransferIssue.noShipTarget, options: available);
      if (shipId == null && candidates.length > 1)
        return fail(
          CargoTransferIssue.targetSelectionRequired,
          options: available,
        );
      shipId ??= available.targets!.automaticTarget!.ship.id;
      if (!validBalanceChoices(
        state,
        {command.cargoId: shipId},
        {
          if (command.balanceRegion != null)
            command.cargoId: command.balanceRegion!,
        },
      ))
        return fail(CargoTransferIssue.targetInvalid, options: available);
    } else if (!retrieval) {
      if (available.targets!.validTargets.isNotEmpty)
        return fail(CargoTransferIssue.shipTargetAvailable, options: available);
      if (available.decision != CargoMoveDecision.storageConfirmation)
        return fail(
          available.issue ?? CargoTransferIssue.storageFull,
          options: available,
        );
      if (!command.confirmStorage)
        return fail(
          CargoTransferIssue.storageConfirmationRequired,
          options: available,
        );
    } else if (available.decision != CargoMoveDecision.retrieval) {
      return fail(available.issue!, options: available);
    }

    if (!toShip && command.balanceRegion != null)
      return fail(CargoTransferIssue.targetInvalid);
    return CargoTransferPlan._(
      source,
      shipId,
      null,
      areaId: area?.id,
      storage: storage,
      point: areaPoint,
      targetAreaId: destination.targetAreaId,
    );
  }

  CargoTransferResult execute(
    CargoTransferState state,
    CargoTransferCommand command,
  ) {
    final plan = prepare(state, command);
    if (plan.rejection != null) return plan.rejection!;
    CargoTransferResult fail(
      CargoTransferIssue issue, {
      CargoAcceptanceResult? acceptance,
    }) => CargoTransferResult._(state, issue: issue, acceptance: acceptance);
    final source = plan.source!;
    final shipId = plan.shipId;
    final toShip = plan.shipId != null;
    final fromWagon = source.kind == CargoLocationKind.activeWagon;
    final fromStorage = source.kind == CargoLocationKind.storage;
    var yard = state.yard;
    var fleet = state.fleet;
    var storage = plan.storage ?? state.storage;
    var consequence = state.consequence;
    var transformation = state.transformation;
    var rights = state.remainingRetrievals;
    TrainFlowResult? trainFlow;
    ShipFlowResult? shipFlow;
    EntityId? emptiedWagon;
    // All changes below are private proposals until the final integrity check.
    if (fromWagon) {
      final removal = const CargoRemoval().tryRemove(
        yard,
        trainId: source.trainId!,
        wagonId: source.address.ownerId,
        cargoId: command.cargoId,
      );
      if (!removal.isSuccess) return fail(CargoTransferIssue.sourceChanged);
      if (removal.wagonBecameEmpty) emptiedWagon = source.address.ownerId;
      trainFlow = const TrainFlow().advance(removal.yard, source.trainId!);
      if (trainFlow.issue != null)
        return fail(CargoTransferIssue.globalIntegrity);
      yard = trainFlow.yard;
    } else if (source.kind == CargoLocationKind.stationOutput) {
      transformation = transformation!.withOutputs(
        transformation.outputs.where((e) => e.cargo.id != command.cargoId),
      );
    } else if (fromStorage) {
      final pop = const StorageFlow().pop(storage, command.cargoId);
      if (!pop.isSuccess) return fail(CargoTransferIssue.storageNotTop);
      storage = pop.storage;
    } else if (source.kind == CargoLocationKind.transferPoint) {
      consequence = consequence!.withContents(
        cargo: consequence.cargo.where(
          (entry) => entry.cargo.id != command.cargoId,
        ),
      );
    } else {
      final point = fleet.pointForShip(source.address.ownerId)!;
      final ship = point.ship!.withLoadedCargo(
        point.ship!.loadedCargo.where((c) => c.id != command.cargoId),
      );
      fleet = ShipFleet(
        loadingPoints: fleet.loadingPoints.map(
          (p) => p.id == point.id ? p.withShip(ship) : p,
        ),
        queue: fleet.queue,
        departedShips: fleet.departedShips,
      );
      rights--;
    }
    if (toShip) {
      final load = const ShipFlow().tryLoad(
        fleet,
        shipId!,
        source.cargo,
        matching: matching,
        balanceReservation: allocateBalance(
          state,
          {source.cargo.id: shipId},
          regions: {
            if (command.balanceRegion != null)
              source.cargo.id: command.balanceRegion!,
          },
        )[source.cargo.id],
      );
      if (!load.isSuccess)
        return fail(
          load.issue == ShipFlowIssue.acceptanceIncomplete
              ? CargoTransferIssue.acceptanceIncomplete
              : CargoTransferIssue.targetInvalid,
          acceptance: load.acceptance,
        );
      shipFlow = const ShipFlow().departReady(
        load.fleet,
        conditions: departureConditions,
        heldShipIds: deferShipDepartures
            ? load.fleet.activeShips.map((ship) => ship.id).toSet()
            : reservations.keys.toSet(),
      );
      if (!shipFlow.isSuccess) return fail(CargoTransferIssue.globalIntegrity);
      fleet = shipFlow.fleet;
    } else if (plan.point != null) {
      consequence = consequence!.withContents(
        cargo: [
          ...consequence.cargo,
          TransferPointCargo(
            cargo: source.cargo,
            pointId: plan.point!.id,
            areaId: plan.targetAreaId!,
          ),
        ],
      );
    } else {
      final push = const StorageFlow().push(storage, source.cargo);
      if (!push.isSuccess) return fail(CargoTransferIssue.storageFull);
      storage = push.storage;
    }
    try {
      if (consequence != null && storage.id != state.storage.id) {
        consequence = consequence.withContents(
          additionalStorages: consequence.additionalStorages.map(
            (s) => s.id == storage.id ? storage : s,
          ),
        );
      }
      final next = CargoTransferState(
        yard: yard,
        fleet: fleet,
        storage: storage.id == state.storage.id ? storage : state.storage,
        consequence: consequence,
        transformation: transformation,
        remainingRetrievals: rights,
      );
      final beforeIds = state.cargoIds;
      final afterIds = next.cargoIds;
      if (beforeIds.length != afterIds.length ||
          !beforeIds.containsAll(afterIds))
        return fail(CargoTransferIssue.globalIntegrity);
      return CargoTransferResult._(
        next,
        before: source,
        after: next.locate(command.cargoId),
        trainFlow: trainFlow,
        shipFlow: shipFlow,
        emptiedWagonId: emptiedWagon,
        retrievalsSpent: state.remainingRetrievals - rights,
        newlyAccessible: const CargoAccessibility().newlyAccessibleCargo(
          state.yard,
          next.yard,
        ),
      );
    } on ArgumentError {
      return fail(CargoTransferIssue.globalIntegrity);
    }
  }

  /// GC-10 batches a turn's actual loads before the existing point-ID/FIFO flow.
  /// The final transfer carries the final manifest and the single ship flow.
  CargoTransferResult settleShipDepartures(CargoTransferResult result) {
    final flow = const ShipFlow().departReady(
      result.state.fleet,
      conditions: departureConditions,
      heldShipIds: reservations.keys.toSet(),
    );
    final state = CargoTransferState(
      yard: result.state.yard,
      fleet: flow.fleet,
      storage: result.state.storage,
      consequence: result.state.consequence,
      transformation: result.state.transformation,
      remainingRetrievals: result.state.remainingRetrievals,
    );
    return CargoTransferResult._(
      state,
      before: result.before,
      groupId: result.groupId,
      groupSources: result.groupSources,
      groupDestinations: result.groupSources.map(
        (s) => state.locate(s.cargo.id)!,
      ),
      after: state.locate(result.cargoId!),
      trainFlow: result.trainFlow,
      shipFlow: flow,
      emptiedWagonId: result.emptiedWagonId,
      retrievalsSpent: result.retrievalsSpent,
      newlyAccessible: result.newlyAccessible,
    );
  }
}
