import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import 'harbor_session.dart';

final class HarborDragTicket {
  const HarborDragTicket._(this.serial, this.selection);
  final int serial;
  final HarborSelection selection;
}

final class PendingHarborDrop {
  const PendingHarborDrop._(
    this.ticket,
    this.destination,
    this.requiresConfirmation, [
    this.groupDistributions = const [],
  ]);
  final HarborDragTicket ticket;
  final CargoDestination destination;
  final bool requiresConfirmation;
  final List<LinkedCargoDistribution> groupDistributions;
}

/// Flutter's drag avatar carries this envelope; its ticket is captured at the
/// actual gesture start, never when the widget was built.
final class HarborDragPayload {
  HarborDragTicket? ticket;
}

/// Gesture state only. GameEngine remains the sole game transition authority.
final class HarborDragController extends ChangeNotifier {
  HarborDragController(this.session) {
    session.addListener(_changed);
  }
  final HarborSession session;
  HarborDragTicket? _active;
  PendingHarborDrop? _pending;
  int _serial = 0;
  bool _disposed = false;
  HarborDragTicket? get active => _active;
  Map<EntityId, GameBalanceView> balancePreviews = const {};
  bool get previewIsReservation =>
      _active != null &&
      ((_active!.selection.linkedGroup?.delayTurns ??
              session.view.futureMove.delayFor(_active!.selection.cargoId)) >
          0);
  LinkedCargoOptions? get selectedGroup =>
      (_active?.selection ?? _pending?.ticket.selection)?.linkedGroup;
  bool get engaged => _active != null || _pending != null;
  bool get canBegin =>
      !_disposed &&
      !engaged &&
      session.canInteract &&
      (!session.state.moveLimitReached ||
          session.configuration.consequence?.enabled == true ||
          session.configuration.linkedCargo?.enabled == true ||
          session.configuration.transformation?.enabled == true);
  (EntityId, int, EntityId?)? _transformationKey;
  TransformationOptions? _transformationOptions;
  TransformationOptions get transformationOptions {
    final key = (
      session.state.sessionId,
      session.state.version,
      session.interactionAreaId,
    );
    if (_transformationKey != key) {
      _transformationKey = key;
      _transformationOptions = HarborSession.queries.transformations(
        session.state,
        areaId: session.interactionAreaId,
      );
    }
    return _transformationOptions!;
  }

  bool canTransformCargo(EntityId cargo) =>
      transformationOptions.choices.any((c) => c.sources.containsKey(cargo));
  HarborDragTicket? begin(EntityId cargo) {
    if (!canBegin) return null;
    final selected = session.select(cargo);
    if (selected == null) return null;
    if (selected.linkedGroup != null) {
      if (!selected.linkedGroup!.canMove && !canTransformCargo(cargo))
        return null;
    } else if (!canTransformCargo(cargo) &&
        selected.options.areaTargets.isEmpty &&
        (selected.options.decision == CargoMoveDecision.invalid ||
            selected.options.decision == CargoMoveDecision.incomplete ||
            selected.options.decision == CargoMoveDecision.noOption))
      return null;
    _active = HarborDragTicket._(++_serial, selected);
    final group = selected.linkedGroup;
    balancePreviews = group == null
        ? Map.unmodifiable({
            for (final target in selected.options.targets)
              ...HarborSession.queries.previewBalance(session.state, {
                cargo: target.shipId,
              }, areaId: selected.areaId),
          })
        : group.distributions.length == 1
        ? HarborSession.queries.previewBalance(
            session.state,
            group.distributions.single.assignments,
            areaId: selected.areaId,
            groupId: group.group!.id,
          )
        : const {};
    notifyListeners();
    return _active;
  }

  bool allows(HarborSelection selection, CargoDestination target) =>
      !_disposed && _legal(selection, target);

  bool _legal(HarborSelection selection, CargoDestination target) {
    if (!session.isCurrent(selection)) return false;
    if (target.kind == CargoDestinationKind.transformation) {
      return transformationOptions.choices.any(
        (c) =>
            c.stationId == target.ownerId &&
            c.sources.containsKey(selection.cargoId),
      );
    }
    if (selection.linkedGroup != null) {
      final group = HarborSession.queries.linkedGroup(
        session.state,
        selection.linkedGroup!.group!.id,
        areaId: selection.areaId,
      );
      return target.kind == CargoDestinationKind.ship &&
          group.canMove &&
          group.distributions.any(
            (distribution) =>
                distribution.assignments[selection.cargoId] == target.ownerId,
          );
    }
    final options = HarborSession.queries.selectCargo(
      session.state,
      selection.cargoId,
      areaId: selection.areaId,
    );
    return switch (target.kind) {
      CargoDestinationKind.ship => options.targets.any(
        (t) => t.shipId == target.ownerId,
      ),
      CargoDestinationKind.storage =>
        target.ownerId == session.view.storage.id &&
            (options.decision == CargoMoveDecision.storageConfirmation ||
                options.decision == CargoMoveDecision.retrieval),
      CargoDestinationKind.areaTransfer => options.areaTargets.any(
        (t) =>
            t.pointId == target.ownerId &&
            t.targetAreaId == target.targetAreaId &&
            t.shipId == target.directShipId,
      ),
      CargoDestinationKind.wagon ||
      CargoDestinationKind.transformation => false,
    };
  }

  bool accepts(HarborDragTicket? ticket, CargoDestination target) =>
      !_disposed &&
      ticket != null &&
      identical(_active, ticket) &&
      _legal(ticket.selection, target);
  PendingHarborDrop? prepare(HarborDragTicket ticket, CargoDestination target) {
    if (!accepts(ticket, target)) return null;
    _active = null;
    balancePreviews = const {};
    final group = ticket.selection.linkedGroup == null
        ? null
        : HarborSession.queries.linkedGroup(
            session.state,
            ticket.selection.linkedGroup!.group!.id,
            areaId: ticket.selection.areaId,
          );
    _pending = PendingHarborDrop._(
      ticket,
      target,
      target.kind == CargoDestinationKind.storage &&
          ticket.selection.options.decision ==
              CargoMoveDecision.storageConfirmation,
      group?.distributions
              .where(
                (d) =>
                    d.assignments[ticket.selection.cargoId] == target.ownerId,
              )
              .toList(growable: false) ??
          const [],
    );
    notifyListeners();
    return _pending;
  }

  GameCommandResult? commit(
    PendingHarborDrop drop, {
    bool confirmed = false,
    LinkedCargoDistribution? distribution,
    CargoRegion? balanceRegion,
    Map<EntityId, CargoRegion> balanceRegions = const {},
  }) {
    if (_disposed || !identical(_pending, drop)) return null;
    _pending = null;
    if ((drop.requiresConfirmation && !confirmed) ||
        !_legal(drop.ticket.selection, drop.destination)) {
      notifyListeners();
      return null;
    }
    if (drop.ticket.selection.linkedGroup != null) {
      final selected =
          distribution ??
          (drop.groupDistributions.length == 1
              ? drop.groupDistributions.single
              : null);
      if (selected == null ||
          !drop.groupDistributions.any((d) => d.sameAs(selected.assignments))) {
        notifyListeners();
        return null;
      }
      return session.moveGroup(
        drop.ticket.selection,
        selected,
        balanceRegions: balanceRegions,
      );
    }
    return session.move(
      drop.ticket.selection,
      drop.destination,
      confirmStorage: confirmed,
      balanceRegion: balanceRegion,
    );
  }

  void cancel(HarborDragTicket? ticket) {
    if (_disposed || ticket == null || !identical(_active, ticket)) return;
    _active = null;
    balancePreviews = const {};
    notifyListeners();
  }

  void cancelAll() {
    if (_disposed || !engaged) return;
    _active = null;
    balancePreviews = const {};
    _pending = null;
    notifyListeners();
  }

  void _changed() {
    final selection = _active?.selection ?? _pending?.ticket.selection;
    if (selection != null && !session.isCurrent(selection)) cancelAll();
  }

  @override
  void dispose() {
    _disposed = true;
    session.removeListener(_changed);
    _active = null;
    balancePreviews = const {};
    _pending = null;
    super.dispose();
  }
}
