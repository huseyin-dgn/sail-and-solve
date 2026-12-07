import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import 'harbor_drag_controller.dart';
import 'harbor_session.dart';

/// Ephemeral scene interaction. No snapshots, reservations or game counters.
final class HarborSelectionController extends ChangeNotifier {
  HarborSelectionController(this.session, this.drag) {
    session.addListener(_changed);
    drag.addListener(_dragChanged);
  }
  final HarborSession session;
  final HarborDragController drag;
  HarborSelection? _selection;
  HarborSelection? get selection => _selection;

  /// Auto-send only if there is exactly one ordinary ship route and no other
  /// explicit action. The existing send path revalidates the session/version.
  CargoDestination? get automaticDestination {
    final s = _selection;
    if (s == null ||
        !session.isCurrent(s) ||
        s.linkedGroup != null ||
        s.options.areaTargets.isNotEmpty ||
        drag.canTransformCargo(s.cargoId) ||
        s.options.targets.length != 1)
      return null;
    if (s.options.targets.single.manualBalance) return null;
    final target = CargoDestination.ship(s.options.targets.single.shipId);
    return accepts(target) ? target : null;
  }

  final Set<EntityId> _inputs = {};
  Set<EntityId> get transformationInputs => Set.unmodifiable(_inputs);
  EntityId? _transferPoint;
  EntityId? get transferPoint => _transferPoint;
  final Map<EntityId, EntityId> _assignments = {};
  Map<EntityId, EntityId> get assignments => Map.unmodifiable(_assignments);
  EntityId? get member {
    final s = _selection;
    if (s == null) return null;
    return [
      s.cargoId,
      ...?s.linkedGroup?.group?.memberIds,
    ].where((id) => !_assignments.containsKey(id)).firstOrNull;
  }

  bool contains(EntityId id) =>
      _inputs.contains(id) ||
      _selection?.cargoId == id ||
      (_selection?.linkedGroup?.group?.memberIds.contains(id) ?? false);

  bool select(EntityId id) {
    if (!session.canInteract || drag.engaged) return false;
    if (_selection?.cargoId == id) {
      clear();
      return true;
    }
    if (_inputs.remove(id)) {
      notifyListeners();
      return true;
    }
    final location = session.state.transfer.locate(id);
    final s = session.select(id);
    if (s == null ||
        location?.isAccessible != true ||
        session.view.futureMove.isLocked(id) ||
        (s.linkedGroup != null &&
            !s.linkedGroup!.canMove &&
            !drag.canTransformCargo(id)))
      return false;
    if (_selection != null &&
        _inputs.isNotEmpty &&
        drag.canTransformCargo(id) &&
        drag.transformationOptions.choices.any(
          (c) => c.sources.keys.toSet().containsAll({..._inputs, id}),
        )) {
      _inputs.add(id);
      notifyListeners();
      return true;
    }
    final options = s.options;
    if (s.linkedGroup == null &&
        !drag.canTransformCargo(id) &&
        options.targets.isEmpty &&
        options.areaTargets.isEmpty &&
        (options.decision == CargoMoveDecision.invalid ||
            options.decision == CargoMoveDecision.incomplete))
      return false;
    _selection = s;
    _inputs.clear();
    if (drag.canTransformCargo(id)) _inputs.add(id);
    _transferPoint = null;
    _assignments.clear();
    notifyListeners();
    return true;
  }

  List<LinkedCargoDistribution> get _distributions {
    final s = _selection;
    if (s?.linkedGroup?.group == null || !session.isCurrent(s!))
      return const [];
    return s.linkedGroup!.distributions
        .where(
          (d) => _assignments.entries.every(
            (e) => d.assignments[e.key] == e.value,
          ),
        )
        .toList(growable: false);
  }

  List<CargoAreaTransferTarget> transferTargets(EntityId point) {
    final s = _selection;
    if (s == null || !session.isCurrent(s)) return const [];
    return HarborSession.queries
        .selectCargo(session.state, s.cargoId, areaId: s.areaId)
        .areaTargets
        .where((t) => t.pointId == point)
        .toList();
  }

  bool chooseTransferPoint(EntityId point) {
    if (transferTargets(point).isEmpty) return false;
    _transferPoint = point;
    notifyListeners();
    return true;
  }

  CargoDestination? _destination(CargoDestination target) {
    if (_transferPoint == null || target.kind != CargoDestinationKind.ship)
      return target;
    return transferTargets(_transferPoint!)
        .where((t) => t.shipId == target.ownerId)
        .firstOrNull
        ?.destination;
  }

  bool accepts(CargoDestination target) {
    final s = _selection;
    if (s == null || !session.isCurrent(s)) return false;
    if (s.linkedGroup != null && target.kind == CargoDestinationKind.ship) {
      return _distributions.any((d) => d.assignments[member] == target.ownerId);
    }
    final destination = _destination(target);
    return destination != null && drag.allows(s, destination);
  }

  Map<EntityId, GameBalanceView> get balancePreviews {
    final s = _selection;
    if (s == null || !session.isCurrent(s)) return const {};
    if (s.linkedGroup != null)
      return _distributions.length == 1
          ? HarborSession.queries.previewBalance(
              session.state,
              _distributions.single.assignments,
              areaId: s.areaId,
              groupId: s.linkedGroup!.group!.id,
            )
          : const {};
    return {
      for (final t in s.options.targets)
        ...HarborSession.queries.previewBalance(session.state, {
          s.cargoId: t.shipId,
        }, areaId: s.areaId),
    };
  }

  // Return the complete prospective assignment without consuming selection or
  // moves. Intermediate linked-member choices deliberately return an empty map.
  Map<EntityId, EntityId> assignmentsFor(CargoDestination target) {
    final s = _selection;
    if (s == null || !accepts(target)) return const {};
    if (s.linkedGroup != null) {
      final next = member;
      if (next == null || target.kind != CargoDestinationKind.ship)
        return const {};
      final proposed = {..._assignments, next: target.ownerId!};
      return proposed.length == s.linkedGroup!.group!.memberIds.length
          ? proposed
          : const {};
    }
    final destination = _destination(target);
    final ship = destination?.kind == CargoDestinationKind.ship
        ? destination!.ownerId
        : destination?.directShipId;
    return ship == null ? const {} : {s.cargoId: ship};
  }

  CargoDestination? resolvedDestination(CargoDestination target) =>
      _destination(target);

  GameCommandResult? send(
    CargoDestination target, {
    bool confirmed = false,
    Map<EntityId, CargoRegion> balanceRegions = const {},
  }) {
    final s = _selection;
    if (s == null || !accepts(target)) return null;
    if (s.linkedGroup != null) {
      if (target.kind != CargoDestinationKind.ship) return null;
      _assignments[member!] = target.ownerId!;
      if (member != null) {
        notifyListeners();
        return null;
      }
      final distribution = _distributions.firstOrNull;
      if (distribution == null) {
        clear();
        return null;
      }
      clear();
      return session.moveGroup(s, distribution, balanceRegions: balanceRegions);
    }
    if (s.options.decision == CargoMoveDecision.storageConfirmation &&
        target.kind == CargoDestinationKind.storage &&
        !confirmed)
      return null;
    final destination = _destination(target)!;
    clear();
    return session.move(
      s,
      destination,
      confirmStorage: confirmed,
      balanceRegion: balanceRegions[s.cargoId],
    );
  }

  void clear() {
    if (_selection == null) return;
    _selection = null;
    _inputs.clear();
    _transferPoint = null;
    _assignments.clear();
    notifyListeners();
  }

  void _changed() {
    if (_selection != null && !session.isCurrent(_selection!)) clear();
  }

  void _dragChanged() {
    if (drag.engaged) clear();
  }

  @override
  void dispose() {
    session.removeListener(_changed);
    drag.removeListener(_dragChanged);
    _selection = null;
    super.dispose();
  }
}
