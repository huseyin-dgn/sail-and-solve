part of 'cargo_transfers.dart';

enum LinkedCargoIssue {
  disabled,
  groupNotFound,
  sourceChanged,
  blocked,
  locked,
  invalidRules,
  policyRequired,
  matchingIncomplete,
  noDistribution,
  targetSelectionRequired,
  invalidDistribution,
  pendingLimit,
  globalIntegrity,
  moveLimitReached,
  cargoBalanceUnsupported,
}

enum LinkedCargoDecision {
  automatic,
  choice,
  unavailable,
  blocked,
  pending,
  incomplete,
  noTarget,
}

final class LinkedCargoDistribution {
  LinkedCargoDistribution(Map<EntityId, EntityId> assignments)
    : assignments = Map.unmodifiable(assignments);
  final Map<EntityId, EntityId> assignments;
  bool sameAs(Map<EntityId, EntityId> other) =>
      assignments.length == other.length &&
      assignments.entries.every((entry) => other[entry.key] == entry.value);
}

final class LinkedCargoTransferCommand {
  LinkedCargoTransferCommand({
    required this.groupId,
    required Map<EntityId, CargoAddress> sources,
    required Map<EntityId, EntityId> assignments,
    Map<EntityId, CargoRegion> balanceRegions = const {},
    this.areaId,
  }) : sources = Map.unmodifiable(sources),
       assignments = Map.unmodifiable(assignments),
       balanceRegions = Map.unmodifiable(balanceRegions);
  final Map<EntityId, CargoRegion> balanceRegions;
  final EntityId groupId;
  final EntityId? areaId;
  final Map<EntityId, CargoAddress> sources;
  final Map<EntityId, EntityId> assignments;
}

final class LinkedCargoOptions {
  LinkedCargoOptions({
    required this.decision,
    this.group,
    this.issue,
    Map<EntityId, CargoAddress> sources = const {},
    Iterable<LinkedCargoDistribution> distributions = const [],
    Iterable<EntityId> blockedMemberIds = const [],
    this.areaId,
    this.delayTurns = 0,
  }) : sources = Map.unmodifiable(sources),
       distributions = List.unmodifiable(distributions),
       blockedMemberIds = List.unmodifiable(blockedMemberIds);
  final LinkedCargoDecision decision;
  final LinkedCargoGroup? group;
  final LinkedCargoIssue? issue;
  final Map<EntityId, CargoAddress> sources;
  final List<LinkedCargoDistribution> distributions;
  final List<EntityId> blockedMemberIds;
  final EntityId? areaId;
  final int delayTurns;
  bool get canMove =>
      decision == LinkedCargoDecision.automatic ||
      decision == LinkedCargoDecision.choice;
}

extension LinkedCargoTransfers on CargoTransfers {
  LinkedCargoOptions groupOptions(
    CargoTransferState state,
    EntityId groupId, {
    EntityId? areaId,
  }) {
    final group = linked?.group(groupId);
    LinkedCargoOptions no(
      LinkedCargoDecision decision,
      LinkedCargoIssue issue, {
      Iterable<EntityId> blocked = const [],
    }) => LinkedCargoOptions(
      decision: decision,
      group: group,
      issue: issue,
      blockedMemberIds: blocked,
    );
    if (_unsupportedBalance(state))
      return no(
        LinkedCargoDecision.incomplete,
        LinkedCargoIssue.cargoBalanceUnsupported,
      );
    if (linked?.enabled != true)
      return no(LinkedCargoDecision.unavailable, LinkedCargoIssue.disabled);
    if (group == null)
      return no(
        LinkedCargoDecision.unavailable,
        LinkedCargoIssue.groupNotFound,
      );
    final locations = group.memberIds.map(state.locate).toList();
    if (locations.any(
      (source) =>
          source == null ||
          source.kind != CargoLocationKind.activeWagon ||
          source.address.ownerId != group.initialWagonId,
    ))
      return no(
        LinkedCargoDecision.unavailable,
        LinkedCargoIssue.sourceChanged,
      );
    if (group.memberIds.any((id) => futureState?.isLocked(id) ?? false))
      return no(LinkedCargoDecision.pending, LinkedCargoIssue.locked);
    final blocked = locations
        .where((source) => !source!.isAccessible)
        .map((s) => s!.cargo.id)
        .toList();
    if (blocked.isNotEmpty)
      return no(
        LinkedCargoDecision.blocked,
        LinkedCargoIssue.blocked,
        blocked: blocked,
      );
    if (locations.any(
      (s) =>
          s!.cargo.properties.colorId != group.rules.colorId ||
          s.cargo.properties.categoryId != group.rules.categoryId,
    ))
      return no(LinkedCargoDecision.incomplete, LinkedCargoIssue.invalidRules);
    if (linked!.cost == null)
      return no(
        LinkedCargoDecision.incomplete,
        LinkedCargoIssue.policyRequired,
      );
    final source = locations.first!;
    if (_areaIssue(state, source, areaId) != null)
      return no(
        LinkedCargoDecision.unavailable,
        LinkedCargoIssue.sourceChanged,
      );
    final area = _areaFor(state, source, areaId);
    final delay = linked!.delayFor(group, futureConfiguration);
    if (delay > 0 &&
        (futureState?.pending.length ?? 0) >= futureConfiguration!.maxPending) {
      return no(LinkedCargoDecision.unavailable, LinkedCargoIssue.pendingLimit);
    }
    var incomplete = false;
    final candidates = <List<ShipTargetCandidate>>[];
    for (final location in locations) {
      final targets = const ShipTargets().evaluate(
        state.fleet,
        location!.cargo,
        matching: matching,
        reservations: reservations,
        allowedPointIds: area?.loadingPointIds,
      );
      if (targets.decision == ShipTargetDecision.incomplete ||
          targets.decision == ShipTargetDecision.invalidData)
        incomplete = true;
      candidates.add(targets.validTargets);
    }
    final distributions = <LinkedCargoDistribution>[];
    void visit(
      int index,
      Map<EntityId, EntityId> assigned,
      Map<EntityId, ShipReservation> totals,
    ) {
      if (index == locations.length) {
        distributions.add(LinkedCargoDistribution(assigned));
        return;
      }
      final cargo = locations[index]!.cargo;
      for (final candidate in candidates[index]) {
        final used = totals[candidate.ship.id] ?? const ShipReservation(0, 0);
        final result = const CargoAcceptanceValidator().evaluate(
          candidate.ship,
          cargo,
          matching: matching,
          reservedCapacity: used.capacity,
          reservedWeight: used.weight,
        );
        if (result.decision == CargoAcceptanceDecision.requiresMatching ||
            result.decision == CargoAcceptanceDecision.requiresPolicy)
          incomplete = true;
        if (!result.isAccepted) continue;
        visit(
          index + 1,
          {...assigned, cargo.id: candidate.ship.id},
          {
            ...totals,
            candidate.ship.id: ShipReservation(
              used.capacity + cargo.capacityUnits,
              used.weight + cargo.weight,
            ),
          },
        );
      }
    }

    visit(0, {}, reservations);
    final decision = distributions.isNotEmpty
        ? (distributions.length == 1 && !incomplete
              ? LinkedCargoDecision.automatic
              : LinkedCargoDecision.choice)
        : incomplete
        ? LinkedCargoDecision.incomplete
        : LinkedCargoDecision.noTarget;
    return LinkedCargoOptions(
      decision: decision,
      group: group,
      issue: distributions.isNotEmpty
          ? null
          : incomplete
          ? LinkedCargoIssue.matchingIncomplete
          : LinkedCargoIssue.noDistribution,
      sources: {
        for (final source in locations) source!.cargo.id: source.address,
      },
      distributions: distributions,
      areaId: area?.id,
      delayTurns: delay,
    );
  }

  LinkedCargoIssue? groupCommandIssue(
    CargoTransferState state,
    LinkedCargoTransferCommand command,
  ) {
    final options = groupOptions(
      state,
      command.groupId,
      areaId: command.areaId,
    );
    if (!options.canMove) return options.issue;
    if (command.sources.length != options.sources.length ||
        !options.sources.entries.every(
          (e) => command.sources[e.key] == e.value,
        ))
      return LinkedCargoIssue.sourceChanged;
    if (!options.distributions.any((d) => d.sameAs(command.assignments)) ||
        !validBalanceChoices(
          state,
          command.assignments,
          command.balanceRegions,
        ))
      return LinkedCargoIssue.invalidDistribution;
    return null;
  }

  CargoTransferResult executeGroup(
    CargoTransferState state,
    LinkedCargoTransferCommand command,
  ) {
    CargoTransferResult fail(LinkedCargoIssue issue) => CargoTransferResult._(
      state,
      issue: CargoTransferIssue.linkedCargoUnsupported,
      linkedIssue: issue,
    );
    final issue = groupCommandIssue(state, command);
    if (issue != null) return fail(issue);
    final group = linked!.group(command.groupId)!;
    final sources = group.memberIds.map((id) => state.locate(id)!).toList();
    final balanceAllocations = allocateBalance(
      state,
      command.assignments,
      regions: command.balanceRegions,
    );
    var yard = state.yard, fleet = state.fleet;
    try {
      for (final source in sources) {
        final removal = const CargoRemoval().tryRemove(
          yard,
          trainId: source.trainId!,
          wagonId: source.address.ownerId,
          cargoId: source.cargo.id,
        );
        if (!removal.isSuccess) return fail(LinkedCargoIssue.sourceChanged);
        yard = removal.yard;
      }
      // No automatic wagon or ship flow is run until every member is removed
      // and loaded into private proposals. A late rejection publishes nothing.
      for (final source in sources) {
        final load = const ShipFlow().tryLoad(
          fleet,
          command.assignments[source.cargo.id]!,
          source.cargo,
          matching: matching,
          balanceReservation: balanceAllocations[source.cargo.id],
        );
        if (!load.isSuccess) return fail(LinkedCargoIssue.invalidDistribution);
        fleet = load.fleet;
      }
      final trains = const TrainFlow().advance(yard, sources.first.trainId!);
      if (trains.issue != null) return fail(LinkedCargoIssue.globalIntegrity);
      final ships = const ShipFlow().departReady(
        fleet,
        conditions: departureConditions,
        heldShipIds: deferShipDepartures
            ? fleet.activeShips.map((s) => s.id).toSet()
            : reservations.keys.toSet(),
      );
      final next = CargoTransferState(
        yard: trains.yard,
        fleet: ships.fleet,
        storage: state.storage,
        consequence: state.consequence,
        transformation: state.transformation,
        remainingRetrievals: state.remainingRetrievals,
      );
      if (next.cargoIds.length != state.cargoIds.length ||
          !next.cargoIds.containsAll(state.cargoIds))
        return fail(LinkedCargoIssue.globalIntegrity);
      return CargoTransferResult._(
        next,
        before: sources.first,
        after: next.locate(sources.first.cargo.id),
        groupId: group.id,
        groupSources: sources,
        groupDestinations: group.memberIds.map((id) => next.locate(id)!),
        trainFlow: trains,
        shipFlow: ships,
        emptiedWagonId: yard.sourceOf(sources.first.cargo.id)!.wagon.isEmpty
            ? group.initialWagonId
            : null,
        newlyAccessible: const CargoAccessibility().newlyAccessibleCargo(
          state.yard,
          next.yard,
        ),
      );
    } on ArgumentError {
      return fail(LinkedCargoIssue.globalIntegrity);
    }
  }
}
