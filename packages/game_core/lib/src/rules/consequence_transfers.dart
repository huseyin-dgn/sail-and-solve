part of 'cargo_transfers.dart';

final class CargoAreaTransferTarget {
  const CargoAreaTransferTarget({
    required this.pointId,
    required this.targetAreaId,
    this.shipId,
  });
  final EntityId pointId, targetAreaId;
  final EntityId? shipId;
  CargoDestination get destination => CargoDestination.areaTransfer(
    pointId: pointId,
    targetAreaId: targetAreaId,
    directShipId: shipId,
  );
}

final class CargoAreaTransferOptions {
  CargoAreaTransferOptions(
    Iterable<CargoAreaTransferTarget> targets, {
    this.isIncomplete = false,
  }) : targets = List.unmodifiable(targets);
  final List<CargoAreaTransferTarget> targets;
  final bool isIncomplete;
}

extension ConsequenceTransfers on CargoTransfers {
  List<CargoArea> sourceAreas(CargoTransferState state, CargoLocation source) {
    final config = state.consequence?.configuration;
    if (config?.enabled != true) return const [];
    return List.unmodifiable(
      config!.areas.where(
        (area) => source.areaId != null
            ? area.id == source.areaId
            : source.kind == CargoLocationKind.storage
            ? area.storageId == source.address.ownerId
            : source.kind == CargoLocationKind.activeShip &&
                  area.loadingPointIds.contains(source.pointId),
      ),
    );
  }

  CargoArea? _areaFor(
    CargoTransferState state,
    CargoLocation source,
    EntityId? requested,
  ) {
    final candidates = sourceAreas(state, source);
    return requested == null
        ? (candidates.length == 1 ? candidates.single : null)
        : candidates.where((area) => area.id == requested).firstOrNull;
  }

  CargoTransferIssue? _areaIssue(
    CargoTransferState state,
    CargoLocation source,
    EntityId? requested,
  ) {
    if (state.consequence?.configuration.enabled != true) return null;
    final candidates = sourceAreas(state, source);
    if (requested == null && candidates.length > 1)
      return CargoTransferIssue.areaRequired;
    if (_areaFor(state, source, requested) == null)
      return CargoTransferIssue.areaSourceMismatch;
    return null;
  }

  TemporaryStorage _areaStorage(CargoTransferState state, CargoArea? area) =>
      area == null ? state.storage : state.storageById(area.storageId)!;

  bool _pointMayStore(CargoTransferState state, CargoLocation source) =>
      source.kind == CargoLocationKind.transferPoint &&
      state.consequence!.configuration
              .point(source.address.ownerId)!
              .releaseTargets ==
          TransferReleaseTargets.shipOrStorage;

  ConsequenceActionCost? costFor(
    CargoTransferState state,
    CargoTransferCommand command,
  ) {
    if (command.destination.kind == CargoDestinationKind.areaTransfer) {
      return state.consequence?.configuration
          .point(command.destination.ownerId!)
          ?.cost;
    }
    if (command.source.kind == CargoLocationKind.transferPoint) {
      return state.consequence?.configuration
          .point(command.source.ownerId)
          ?.releaseCost;
    }
    return const ConsequenceActionCost(consumeMove: true, advanceTurn: true);
  }

  CargoTransferIssue? _areaTransferIssue(
    CargoTransferState state,
    CargoLocation source,
    CargoTransferCommand command,
  ) {
    final config = state.consequence?.configuration;
    if (config?.enabled != true) return CargoTransferIssue.consequenceDisabled;
    final point = config!.point(command.destination.ownerId!);
    if (point == null) return CargoTransferIssue.transferPointInvalid;
    final area = _areaFor(state, source, command.areaId);
    final target = config.area(command.destination.targetAreaId!);
    if (area == null || target == null)
      return CargoTransferIssue.areaSourceMismatch;
    if (!area.transferPointIds.contains(point.id) ||
        !point.allows(area.id, target.id)) {
      return CargoTransferIssue.transferDirectionDenied;
    }
    if (source.kind != CargoLocationKind.activeWagon &&
        source.kind != CargoLocationKind.storage &&
        source.kind != CargoLocationKind.transferPoint)
      return CargoTransferIssue.unsupportedRoute;
    final group = linked?.groupFor(source.cargo.id) != null
        ? CargoGroupStatus.linked
        : groups?.call(source.cargo) ?? CargoGroupStatus.unknown;
    if (group != CargoGroupStatus.independent)
      return group == CargoGroupStatus.unknown
          ? CargoTransferIssue.groupNotEvaluated
          : CargoTransferIssue.linkedCargoUnsupported;
    if (point.cost == null) return CargoTransferIssue.areaPolicyRequired;
    if (point.policy == AreaTransferPolicy.direct) {
      if (point.directTarget == null ||
          command.destination.directShipId == null)
        return CargoTransferIssue.areaPolicyRequired;
      if ((futureConfiguration?.delayFor(source.cargo.id) ?? 0) > 0)
        return CargoTransferIssue.delayedAreaTransferUnsupported;
    } else {
      if (command.destination.directShipId != null)
        return CargoTransferIssue.unsupportedRoute;
      if (point.releaseOrder == null ||
          point.releaseCost == null ||
          point.releaseTargets == null) {
        return CargoTransferIssue.areaPolicyRequired;
      }
    }
    return null;
  }

  /// Read-only proposals validated by the same preflight as actual commands.
  CargoAreaTransferOptions areaOptions(
    CargoTransferState state,
    EntityId cargoId, {
    EntityId? areaId,
  }) {
    final source = state.locate(cargoId);
    final config = state.consequence?.configuration;
    if (source == null ||
        config?.enabled != true ||
        _sourceIssue(source) != null) {
      return CargoAreaTransferOptions(const []);
    }
    final area = _areaFor(state, source, areaId);
    if (area == null)
      return CargoAreaTransferOptions(const [], isIncomplete: true);
    final targets = <CargoAreaTransferTarget>[];
    var incomplete = false;
    for (final point in config!.transferPoints) {
      for (final target in config.areas.where(
        (a) => point.allows(area.id, a.id),
      )) {
        final ships = point.policy == AreaTransferPolicy.direct
            ? state.fleet.loadingPoints
                  .where(
                    (p) =>
                        target.loadingPointIds.contains(p.id) && p.ship != null,
                  )
                  .map((p) => p.ship!.id)
                  .toList()
            : <EntityId?>[null];
        if (point.cost == null ||
            (point.policy == AreaTransferPolicy.direct
                ? point.directTarget == null
                : point.releaseOrder == null ||
                      point.releaseCost == null ||
                      point.releaseTargets == null))
          incomplete = true;
        for (final ship in ships) {
          final proposal = CargoAreaTransferTarget(
            pointId: point.id,
            targetAreaId: target.id,
            shipId: ship,
          );
          final plan = prepare(
            state,
            CargoTransferCommand(
              cargoId: cargoId,
              source: source.address,
              destination: proposal.destination,
              areaId: area.id,
              balanceRegion:
                  ship != null &&
                      state.fleet
                              .shipById(ship)
                              ?.balance
                              ?.configuration
                              .manualPlacement ==
                          true
                  ? CargoRegion.values.first
                  : null,
            ),
          );
          if (plan.isValid) targets.add(proposal);
          if (plan.rejection?.issue == CargoTransferIssue.areaPolicyRequired ||
              plan.rejection?.issue ==
                  CargoTransferIssue.acceptanceIncomplete ||
              plan.rejection?.issue == CargoTransferIssue.groupNotEvaluated ||
              plan.rejection?.issue ==
                  CargoTransferIssue.delayedAreaTransferUnsupported)
            incomplete = true;
        }
      }
    }
    return CargoAreaTransferOptions(targets, isIncomplete: incomplete);
  }
}
