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
    this.requiresConfirmation,
  );
  final HarborDragTicket ticket;
  final CargoDestination destination;
  final bool requiresConfirmation;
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
  bool get engaged => _active != null || _pending != null;
  bool get canBegin =>
      !_disposed &&
      !engaged &&
      session.canInteract &&
      (!session.state.moveLimitReached ||
          session.configuration.consequence?.enabled == true);
  HarborDragTicket? begin(EntityId cargo) {
    if (!canBegin) return null;
    final selected = session.select(cargo);
    if (selected == null ||
        (selected.options.areaTargets.isEmpty &&
            (selected.options.decision == CargoMoveDecision.invalid ||
                selected.options.decision == CargoMoveDecision.incomplete ||
                selected.options.decision == CargoMoveDecision.noOption)))
      return null;
    _active = HarborDragTicket._(++_serial, selected);
    notifyListeners();
    return _active;
  }

  bool _legal(HarborSelection selection, CargoDestination target) {
    if (!session.isCurrent(selection)) return false;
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
      CargoDestinationKind.wagon => false,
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
    _pending = PendingHarborDrop._(
      ticket,
      target,
      target.kind == CargoDestinationKind.storage &&
          ticket.selection.options.decision ==
              CargoMoveDecision.storageConfirmation,
    );
    notifyListeners();
    return _pending;
  }

  GameCommandResult? commit(PendingHarborDrop drop, {bool confirmed = false}) {
    if (_disposed || !identical(_pending, drop)) return null;
    _pending = null;
    if ((drop.requiresConfirmation && !confirmed) ||
        !_legal(drop.ticket.selection, drop.destination)) {
      notifyListeners();
      return null;
    }
    return session.move(
      drop.ticket.selection,
      drop.destination,
      confirmStorage: confirmed,
    );
  }

  void cancel(HarborDragTicket? ticket) {
    if (_disposed || ticket == null || !identical(_active, ticket)) return;
    _active = null;
    notifyListeners();
  }

  void cancelAll() {
    if (_disposed || !engaged) return;
    _active = null;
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
    _pending = null;
    super.dispose();
  }
}
