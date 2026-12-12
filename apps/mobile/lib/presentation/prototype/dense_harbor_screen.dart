import 'dart:async';
import 'dart:math' as math;

// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/harbor_drag_controller.dart';
import '../../application/harbor_selection_controller.dart';
import '../../application/harbor_session.dart';
import '../../development/cargo_balance_level.dart';
import '../../development/consequence_level.dart';
import '../../development/dense_arena_levels.dart';
import '../../development/future_move_level.dart';
import '../../development/linked_cargo_level.dart';
import '../../development/spatial_arena_levels.dart';
import '../../development/transformation_level.dart';
import '../widgets/harbor_commerce_art.dart';
import '../widgets/harbor_pause_art.dart';
import 'arena_camera_projection.dart';
import 'cargo_balance_widgets.dart';
import 'consequence_widgets.dart';
import 'dense_arena_canvas.dart';
import 'future_move_widgets.dart';
import 'harbor_arena.dart' show cargoColor;
import 'harbor_cargo_draggable.dart';
import 'harbor_game_art.dart';
import 'harbor_scene_style.dart';
import 'legacy_harbor_prototype_screen.dart';
import 'manual_balance_picker.dart';
import 'pro04_arrival.dart';
import 'prototype_l10n.dart';
import 'quayside_environment.dart';
import 'quayside_layout.dart';
import 'transformation_widgets.dart';

class DenseHarborScreen extends StatefulWidget {
  const DenseHarborScreen({
    this.developmentTools = false,
    this.session,
    this.level,
    this.journeyTitle,
    this.onJourneyRestart,
    this.onJourneyExit,
    this.journeyResult,
    this.terminalPresentation,
    this.pauseExtras,
    this.onEndlessEnd,
    this.exitBusy = false,
    this.onPurchaseHint,
    this.purchaseHintLabel,
    super.key,
  });
  final bool developmentTools;
  final HarborSession? session;
  final DenseArenaLevel? level;
  final String? journeyTitle;
  final VoidCallback? onJourneyRestart, onJourneyExit;
  final Widget? journeyResult;
  // Optional full-stage result artwork; other modes retain their existing panel.
  final Widget? terminalPresentation;
  final Widget? pauseExtras;
  final VoidCallback? onEndlessEnd;
  final bool exitBusy;
  final Future<bool> Function()? onPurchaseHint;
  final String? purchaseHintLabel;
  @override
  State<DenseHarborScreen> createState() => _DenseHarborScreenState();
}

class _Flight {
  const _Flight(this.cargo, this.from, this.to);
  final CargoContainer cargo;
  final Offset from, to;
}

class _DenseHarborScreenState extends State<DenseHarborScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late DenseArenaLevel _level;
  late HarborSession _session;
  late HarborDragController _drag;
  late HarborSelectionController _selection;
  late final AnimationController _animation;
  final _camera = TransformationController();
  int _quarterTurns = 0;
  bool _isometric = false;
  bool _preferSideDocks = false;
  ArenaCameraProjection get _projection =>
      ArenaCameraProjection(quarterTurns: _quarterTurns, isometric: _isometric);
  final _root = GlobalKey(), _world = GlobalKey(), _storage = GlobalKey();
  final _docks = <EntityId, GlobalKey>{};
  bool _owns = true;
  bool _showArrival = false;
  bool _pauseDialogOpen = false;
  final _pauseAvailability = ValueNotifier<bool>(false);
  bool _modalOpen = false;
  EntityId? _inspectedCargo;
  int? _inspectedVersion;
  Size _viewport = Size.zero;
  _Flight? _flight;
  List<_Flight> _groupFlights = const [];
  final _feedback = ValueNotifier<String?>(null);
  Timer? _feedbackTimer;
  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _install(
      widget.level ?? DenseArenaExamples.build(ArenaExample.medium),
      widget.session,
    );
    WidgetsBinding.instance.addObserver(this);
  }

  void _install(DenseArenaLevel level, [HarborSession? session]) {
    _clearFeedback();
    _level = level;
    _quarterTurns = 0;
    _isometric = level.layout.placements.any(
      (p) => p.physicalFootprint != null,
    );
    _preferSideDocks = false;
    _owns = session == null;
    _session = session ?? HarborSession(configuration: level.configuration);
    if (_session.configuration.id != level.configuration.id)
      throw ArgumentError('Arena configuration mismatch');
    _showArrival =
        widget.journeyTitle != null && _session.beginPresentationIntro();
    _drag = HarborDragController(_session);
    _selection = HarborSelectionController(_session, _drag);
    _selection.addListener(_changed);
    _drag.addListener(_changed);
    _session.addListener(_changed);
    for (final dock in _session.view.loadingPoints) {
      _docks.putIfAbsent(dock.id, () => GlobalKey());
    }
    _viewport = Size.zero;
    _inspectedCargo = null;
    _inspectedVersion = null;
  }

  @override
  void didUpdateWidget(covariant DenseHarborScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exitBusy != widget.exitBusy) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pauseAvailability.value = widget.exitBusy;
      });
    }
    if (identical(oldWidget.session, widget.session) && widget.level != null)
      _level = widget.level!;
  }

  void _changed() {
    if (!mounted) return;
    if (_inspectedVersion != _session.state.version || !_session.canInteract) {
      _inspectedCargo = null;
      _inspectedVersion = null;
    }
    if (_modalOpen &&
        (_session.state.status == GameSessionStatus.paused ||
            _session.state.isTerminal)) {
      _modalOpen = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == false) {
          Navigator.of(context).pop();
        }
      });
    }
    setState(() {});
  }

  void _finishArrival() {
    if (!mounted || !_showArrival) return;
    setState(() => _showArrival = false);
    _session.finishPresentationIntro();
  }

  void _disposeSession() {
    _selection.removeListener(_changed);
    _selection.dispose();
    _drag.removeListener(_changed);
    _session.removeListener(_changed);
    _session.finishPresentationIntro(notify: false);
    _drag.dispose();
    if (_owns) _session.dispose();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _feedbackTimer?.cancel();
    _feedback.dispose();
    _pauseAvailability.dispose();
    _disposeSession();
    _animation.dispose();
    _camera.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed || !mounted) return;
    _finishArrival();
    _selection.clear();
    _drag.cancelAll();
    _animation.stop();
    _flight = null;
    _groupFlights = const [];
    if (_session.transition case final HarborTransition t)
      _session.finishAnimation(t.serial);
    _session.pause();
  }

  void _clearFeedback() {
    _feedbackTimer?.cancel();
    _feedbackTimer = null;
    _feedback.value = null;
  }

  void _message(String text) {
    if (!mounted) return;
    _feedbackTimer?.cancel();
    _feedback.value = text;
    _feedbackTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) _clearFeedback();
    });
  }

  // Feedback is informational, never a drag target or a pointer barrier.
  // Only this small overlay rebuilds when a message appears or expires.
  Widget _gameplayFeedback() => Positioned(
    top: 6,
    left: 12,
    right: 12,
    child: IgnorePointer(
      child: ValueListenableBuilder<String?>(
        valueListenable: _feedback,
        builder: (context, message, _) {
          if (message == null) return const SizedBox.shrink();
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Semantics(
                liveRegion: true,
                child: Material(
                  color: const Color(0xF2123C57),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Color(0xFFE4BF81)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Text(
                      message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFFFFEBCD)),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  Offset? _center(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize
        ? box.localToGlobal(box.size.center(Offset.zero))
        : null;
  }

  Offset? _cargoPoint(EntityId cargo) {
    final location = _session.state.transfer.locate(cargo);
    if (location?.kind == CargoLocationKind.activeWagon) {
      final p = _level.layout.byId[cargo];
      final box = _world.currentContext?.findRenderObject();
      if (p != null && box is RenderBox)
        return box.localToGlobal(Offset(p.x + p.width / 2, p.y + p.height / 2));
    }
    if (location?.kind == CargoLocationKind.storage) return _center(_storage);
    if (location?.kind == CargoLocationKind.stationOutput)
      return _center(_storage);
    final dock = _session.state.transfer.fleet.pointForShip(
      location?.address.ownerId ?? EntityId('none'),
    );
    return dock == null ? null : _center(_docks[dock.id]!);
  }

  Offset? _targetPoint(CargoDestination target) {
    if (target.kind != CargoDestinationKind.ship) return _center(_storage);
    final point = _session.state.transfer.fleet.pointForShip(target.ownerId!);
    return point == null ? null : _center(_docks[point.id]!);
  }

  Future<void> _animate(
    GameCommandResult? result, {
    CargoContainer? cargo,
    Offset? from,
    Offset? to,
  }) async {
    if (result == null) return;
    final p = PrototypeL10n(context);
    if (!result.isApplied) {
      _message(
        result.issue == GameCommandIssue.staleVersion ||
                result.issue == GameCommandIssue.sessionMismatch
            ? p.t('stale')
            : p.issue(result.transfer?.issue),
      );
      return;
    }
    final owner = _session, transition = owner.transition;
    if (transition == null) return;
    final root = _root.currentContext?.findRenderObject();
    // Flights are derived exclusively from committed transfer receipts. This
    // includes delayed completions and atomic groups, never previews/reservations.
    final groupFlights = <_Flight>[];
    Offset? locationPoint(CargoLocation location) {
      if (location.kind == CargoLocationKind.activeWagon) {
        final p = _level.layout.byId[location.cargo.id];
        final world = _world.currentContext?.findRenderObject();
        if (p != null && world is RenderBox) {
          return world.localToGlobal(
            Offset(p.x + p.width / 2, p.y + p.height / 2),
          );
        }
      }
      if (location.kind == CargoLocationKind.storage ||
          location.kind == CargoLocationKind.stationOutput ||
          location.kind == CargoLocationKind.transferPoint)
        return _center(_storage);
      final dock =
          transition.before.transfer.fleet.pointForShip(
            location.address.ownerId,
          ) ??
          result.state.transfer.fleet.pointForShip(location.address.ownerId);
      if (dock != null) return _center(_docks[dock.id]!);
      for (final t in result.transfers) {
        for (final d in t.shipFlow?.departures ?? <ShipDeparture>[]) {
          if (d.ship.id == location.address.ownerId)
            return _center(_docks[d.pointId]!);
        }
      }
      return null;
    }

    if (root is RenderBox) {
      for (final transfer in result.transfers) {
        final sources = transfer.groupId == null
            ? [if (transfer.isExecuted) transfer.before!]
            : transfer.groupSources;
        for (final source in sources) {
          final destination = transfer.groupId == null
              ? transfer.after!
              : transfer.groupDestinations.firstWhere(
                  (d) => d.cargo.id == source.cargo.id,
                );
          final from = locationPoint(source), to = locationPoint(destination);
          if (from != null && to != null)
            groupFlights.add(
              _Flight(
                source.cargo,
                root.globalToLocal(from),
                root.globalToLocal(to),
              ),
            );
        }
      }
    }
    if (groupFlights.isNotEmpty) setState(() => _groupFlights = groupFlights);
    if (!MediaQuery.disableAnimationsOf(context)) {
      try {
        await _animation.forward(from: 0).orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (mounted && identical(owner, _session)) {
      setState(() {
        _flight = null;
        _groupFlights = const [];
      });
      owner.finishAnimation(transition.serial);
    }
  }

  Future<void> _openTransformation(
    GameStationView station, {
    EntityId? initialCargo,
  }) async {
    if (!_session.canInteract || _pauseDialogOpen || _modalOpen) return;
    final owner = _session;
    final initialInputs = initialCargo == null
        ? _selection.transformationInputs
        : <EntityId>{initialCargo};
    initialCargo ??= _selection.selection?.cargoId;
    _selection.clear();
    _modalOpen = true;
    final command = await showTransformationDialog(
      context,
      owner,
      station,
      initialCargo: initialCargo,
      initialCargoIds: initialInputs,
    );
    _modalOpen = false;
    if (command == null || !mounted || !identical(owner, _session)) return;
    await _animate(owner.transform(command));
  }

  Future<void> _drop(HarborDragPayload payload, CargoDestination target) async {
    if (!_session.canInteract || _modalOpen) return;
    if (target.kind == CargoDestinationKind.transformation) {
      final ticket = payload.ticket;
      if (ticket == null || !_drag.accepts(ticket, target)) return;
      _drag.prepare(ticket, target);
      _drag.cancelAll();
      final station = _session.view.stations.firstWhere(
        (s) => s.id == target.ownerId,
      );
      await _openTransformation(
        station,
        initialCargo: ticket.selection.cargoId,
      );
      return;
    }

    final owner = _drag, ticket = payload.ticket;
    if (ticket == null) return;
    if (ticket.selection.linkedGroup != null) {
      if (!owner.accepts(ticket, target)) return;
      owner.cancelAll();
      if (_selection.select(ticket.selection.cargoId)) await _tapTarget(target);
      return;
    }
    final pending = owner.prepare(ticket, target);
    if (pending == null) return;
    var confirmed = false;
    if (pending.requiresConfirmation) confirmed = await _confirmStorage();
    if (!mounted || !identical(owner, _drag)) return;
    final ship = target.kind == CargoDestinationKind.ship
        ? target.ownerId
        : target.directShipId;
    final regions = await _chooseBalance(
      ticket.selection,
      ship == null ? const {} : {ticket.selection.cargoId: ship},
      target,
    );
    if (!mounted || !identical(owner, _drag)) return;
    if (regions == null) {
      owner.cancelAll();
      return;
    }
    final result = owner.commit(
      pending,
      confirmed: confirmed,
      balanceRegion: regions[ticket.selection.cargoId],
    );
    if (result == null) {
      if (confirmed) _message(PrototypeL10n(context).t('stale'));
      return;
    }
    await _animate(result);
  }

  Future<Map<EntityId, CargoRegion>?> _chooseBalance(
    HarborSelection selection,
    Map<EntityId, EntityId> assignments,
    CargoDestination? destination,
  ) async {
    final owner = _session;
    if (!owner.isCurrent(selection)) return null;
    if (manualBalanceMembers(owner.state, assignments).isEmpty) return const {};
    if (_modalOpen) return null;
    _modalOpen = true;
    try {
      final regions = await chooseManualBalance(
        context,
        state: owner.state,
        selection: selection,
        assignments: assignments,
        destination: destination,
      );
      return mounted && identical(owner, _session) && owner.isCurrent(selection)
          ? regions
          : null;
    } finally {
      if (mounted && identical(owner, _session)) _modalOpen = false;
    }
  }

  Future<bool> _confirmStorage() async {
    if (_modalOpen || !_session.canInteract) return false;
    _modalOpen = true;
    final p = PrototypeL10n(context);
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: harborCream,
            surfaceTintColor: Colors.transparent,
            shape: harborDialogShape,
            scrollable: true,
            title: Text(p.t('storeTitle')),
            content: Text(p.t('storeBody')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(p.t('cancel')),
              ),
              FilledButton(
                key: const ValueKey('confirm-storage'),
                onPressed: () => Navigator.pop(context, true),
                child: Text(p.t('confirm')),
              ),
            ],
          ),
        ) ??
        false;
    _modalOpen = false;
    return confirmed;
  }

  void _clearCargoFocus() {
    _selection.clear();
    if (_inspectedCargo != null && mounted) {
      setState(() {
        _inspectedCargo = null;
        _inspectedVersion = null;
      });
    }
  }

  Future<void> _tapCargo(EntityId id) async {
    if (!_session.canInteract || _modalOpen || _pauseDialogOpen) return;
    final location = _session.state.transfer.locate(id);
    if (location != null &&
        !location.isAccessible &&
        location.blockingCargoIds.isNotEmpty) {
      final wasInspected = _inspectedCargo == id;
      _selection.clear();
      setState(() {
        _inspectedCargo = wasInspected ? null : id;
        _inspectedVersion = wasInspected ? null : _session.state.version;
      });
      if (!wasInspected) {
        final p = PrototypeL10n(context);
        _message(
          p.tr
              ? 'Sarı çerçeveli yükler bu konteyneri engelliyor.'
              : 'The gold-outlined loads block this cargo.',
        );
      }
      return;
    }
    if (_inspectedCargo != null) {
      setState(() {
        _inspectedCargo = null;
        _inspectedVersion = null;
      });
    }
    if (!_selection.select(id)) {
      _message(PrototypeL10n(context).t('blocked'));
      return;
    }
    final automatic = _selection.automaticDestination;
    if (automatic != null) await _tapTarget(automatic);
  }

  Future<void> _tapTarget(CargoDestination target) async {
    if (!_session.canInteract || _modalOpen || _selection.selection == null)
      return;
    final selected = _selection.selection!;
    if (!_selection.accepts(target)) {
      _message(PrototypeL10n(context).t('dragInvalid'));
      return;
    }
    var confirmed = false;
    if (target.kind == CargoDestinationKind.storage &&
        selected.options.decision == CargoMoveDecision.storageConfirmation) {
      confirmed = await _confirmStorage();
      if (!mounted || !identical(_selection.selection, selected) || !confirmed)
        return;
    }
    final owner = _selection;
    final regions = await _chooseBalance(
      selected,
      owner.assignmentsFor(target),
      owner.resolvedDestination(target),
    );
    if (!mounted ||
        !identical(owner, _selection) ||
        !identical(owner.selection, selected) ||
        regions == null)
      return;
    final from = _cargoPoint(selected.cargoId), to = _targetPoint(target);
    final cargo = _session.state.transfer.locate(selected.cargoId)?.cargo;
    await _animate(
      owner.send(target, confirmed: confirmed, balanceRegions: regions),
      cargo: cargo,
      from: from,
      to: to,
    );
  }

  String _shipLabel(GameShipView ship, PrototypeL10n p) {
    final index = _session.view.loadingPoints.indexWhere(
      (d) => d.ship?.id == ship.id,
    );
    final colors = ship.matching.visibleConditions
        .whereType<ColorMatch>()
        .map((c) => p.color(c.colorId))
        .join(', ');
    return '${p.t('ship')} ${String.fromCharCode(65 + index)} - $colors\n${ship.usedCapacity}/${ship.totalCapacity} - ${p.t('weight')} ${ship.totalWeight}/${ship.maxWeight}';
  }

  Future<void> _manifest(GameShipView ship) async {
    if (!_session.canInteract || _drag.engaged || _modalOpen) return;
    _modalOpen = true;
    final p = PrototypeL10n(context), owner = _session;
    final version = owner.state.version;
    final id = await showDialog<EntityId>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: harborCream,
        surfaceTintColor: Colors.transparent,
        shape: harborDialogShape,
        scrollable: true,
        title: Text(_shipLabel(ship, p)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF123C57),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE4BF81)),
              ),
              child: SizedBox(
                height: 105,
                width: double.infinity,
                child: HarborShipArt(
                  cargo: ship.loadedCargo,
                  capacity: ship.totalCapacity,
                  acceptanceColor: ship.matching.visibleConditions
                      .whereType<ColorMatch>()
                      .firstOrNull
                      ?.colorId,
                  topDown: true,
                ),
              ),
            ),
            if (ship.balance != null) ...[
              Text(p.t(ship.balance!.isBalanced ? 'balanced' : 'unbalanced')),
              if (ship.departureBlockedByBalance) Text(p.t('balanceHeld')),
              Text(
                '${p.t('balanceLeftRight')}: ${ship.balance!.left}/${ship.balance!.right} (+/-${ship.balance!.leftRightTolerance})',
              ),
              Text(
                '${p.t('balanceFrontRear')}: ${ship.balance!.front}/${ship.balance!.rear} (+/-${ship.balance!.frontRearTolerance})',
              ),
              if (ship.reservedCapacity > 0)
                Text(
                  '${p.t('futureReserved')}: ${ship.reservedWeight}; ${p.t(ship.projectedBalance!.isBalanced ? 'balanced' : 'unbalanced')}',
                ),
            ],
            Text(p.t('shipRetrievalHint')),
            if (ship.loadedCargo.isEmpty) Text(p.t('shipEmpty')),
            for (final c in ship.loadedCargo)
              OutlinedButton(
                key: ValueKey('dense-retrieve-${c.id.value}'),
                onPressed: () => Navigator.pop(context, c.id),
                child: Text(
                  '${p.color(c.properties.colorId)} ${c.capacityUnits} - ${p.t('retrieve')}',
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(p.t('cancel')),
          ),
        ],
      ),
    );
    _modalOpen = false;
    if (mounted &&
        id != null &&
        identical(owner, _session) &&
        version == owner.state.version)
      await _tapCargo(id);
  }

  Future<void> _picker() async {
    if (!_session.canInteract || _drag.engaged || _modalOpen) return;
    _modalOpen = true;
    final p = PrototypeL10n(context), owner = _session;
    final version = owner.state.version;
    final available = owner.state.transfer.allCargo.where((c) {
      final location = owner.state.transfer.locate(c.id)!;
      return location.isAccessible &&
          (owner.configuration.consequence?.enabled != true ||
              owner.configuration
                  .transfersFor(owner.state)
                  .sourceAreas(owner.state.transfer, location)
                  .any((area) => area.id == owner.interactionAreaId));
    }).toList();
    final id = await showModalBottomSheet<EntityId>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: .7,
          child: ListView(
            children: [
              ListTile(title: Text(p.t('chooseCargo'))),
              for (final c in available)
                ListTile(
                  key: ValueKey('pick-${c.id.value}'),
                  leading: Icon(
                    Icons.inventory_2_rounded,
                    color: cargoColor(c.properties.colorId),
                  ),
                  title: Text(
                    '${p.color(c.properties.colorId)} - ${c.capacityUnits} / ${c.weight}',
                  ),
                  onTap: () => Navigator.pop(context, c.id),
                ),
            ],
          ),
        ),
      ),
    );
    _modalOpen = false;
    if (mounted &&
        id != null &&
        identical(owner, _session) &&
        version == owner.state.version)
      await _tapCargo(id);
  }

  Future<void> _undo() async {
    if (_drag.engaged) return;
    _selection.clear();
    final id = _session.state.history?.result?.cargoId;
    final from = id == null ? null : _cargoPoint(id),
        cargo = id == null ? null : _session.state.transfer.locate(id)?.cargo;
    final r = _session.undo();
    final to = id == null ? null : _cargoPoint(id);
    await _animate(r, cargo: cargo, from: from, to: to);
  }

  bool get _physicalArena =>
      _level.layout.placements.any((p) => p.physicalFootprint != null);
  double get _arenaMaximumScale => _physicalArena ? 8 : 2.5;

  void _frame({bool overview = false}) {
    if (_viewport.isEmpty) return;
    final bounds = consequenceArenaBounds(_session, _level.layout);
    _camera.value = _projection.fit(
      bounds,
      _viewport,
      inset: _physicalArena ? (overview ? 32 : 20) : (overview ? 10 : 4),
      maximumScale: _arenaMaximumScale,
    );
  }

  void _zoom(double factor) {
    if (_viewport.isEmpty) return;
    _camera.value = ArenaCameraProjection.zoom(
      _camera.value,
      _viewport.center(Offset.zero),
      factor,
      maximumScale: _arenaMaximumScale,
    );
  }

  void _changeCamera(String action) {
    if (!_session.canInteract || _drag.engaged || _modalOpen || _session.busy)
      return;
    setState(() {
      switch (action) {
        case 'left':
          _quarterTurns = (_quarterTurns + 3) % 4;
          break;
        case 'right':
          _quarterTurns = (_quarterTurns + 1) % 4;
          break;
        case 'top':
          _isometric = false;
          break;
        case 'iso':
          _isometric = true;
          break;
        case 'side':
          _preferSideDocks = !_preferSideDocks;
          break;
        case 'fit':
          break;
      }
    });
    _frame(overview: action == 'fit');
  }

  void _restart() {
    _clearFeedback();
    _selection.clear();
    _drag.cancelAll();
    _animation.stop();
    _flight = null;
    _groupFlights = const [];
    if (widget.onJourneyRestart != null) {
      widget.onJourneyRestart!();
      return;
    }
    _session.restart();
    if (widget.journeyTitle != null) {
      setState(() => _showArrival = _session.beginPresentationIntro());
    }
    _frame();
  }

  void _replace(ArenaExample example) {
    _animation.stop();
    _flight = null;
    _groupFlights = const [];
    _disposeSession();
    _install(DenseArenaExamples.build(example));
    setState(() {});
  }

  void _menu() {
    _drag.cancelAll();
    if (widget.onJourneyExit != null) {
      widget.onJourneyExit!();
      return;
    }
    Navigator.of(context).pushNamedAndRemoveUntil('/menu', (_) => false);
  }

  // ART-13 is presentation-only. Returning from support routes leaves the
  // session paused until the player explicitly resumes.
  Widget _art13Panel(
    BuildContext actionContext, {
    required VoidCallback? onResume,
    required VoidCallback? onRestart,
    required VoidCallback onExit,
    VoidCallback? onSettings,
    VoidCallback? onHelp,
    VoidCallback? onEnd,
    Key? titleKey,
  }) {
    final p = PrototypeL10n(actionContext);
    final endless = _session.state.mode == GameMode.endless;
    final hasSupport = widget.journeyTitle != null;
    return HarborPauseArt(
      tr: p.tr,
      titleKey: titleKey,
      exitLabel: endless
          ? (p.tr ? 'Kaydet ve çık' : 'Save and exit')
          : (p.tr ? 'Bölümden çık' : 'Leave level'),
      onResume: onResume,
      onRestart: onRestart,
      onExit: onExit,
      busy: widget.exitBusy,
      onEnd: endless ? (onEnd ?? widget.onEndlessEnd) : null,
      onSettings: hasSupport
          ? (onSettings ??
                () => Navigator.pushNamed(actionContext, '/settings'))
          : null,
      onHelp: hasSupport
          ? (onHelp ?? () => Navigator.pushNamed(actionContext, '/help'))
          : null,
      extras: widget.pauseExtras,
    );
  }

  Widget _art13Dialog(
    BuildContext dialogContext,
    HarborSession owner,
  ) => ValueListenableBuilder<bool>(
    valueListenable: _pauseAvailability,
    builder: (context, busy, child) => AlertDialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      contentPadding: EdgeInsets.zero,
      scrollable: true,
      content: _art13Panel(
        dialogContext,
        onResume: owner.outcome.isTerminal
            ? null
            : () {
                if (!widget.exitBusy) Navigator.pop(dialogContext, 'resume');
              },
        onRestart: owner.state.mode == GameMode.journey
            ? () => Navigator.pop(dialogContext, 'restart')
            : null,
        onExit: () => Navigator.pop(dialogContext, 'menu'),
        onEnd: widget.onEndlessEnd == null
            ? null
            : () => Navigator.pop(dialogContext, 'endless-end'),
        onSettings: () => Navigator.pop(dialogContext, 'journey-settings'),
        onHelp: () => Navigator.pop(dialogContext, 'art13-help'),
      ),
    ),
  );

  Future<void> _pause() async {
    if (_session.busy ||
        _pauseDialogOpen ||
        _modalOpen ||
        _session.state.status != GameSessionStatus.active)
      return;
    setState(() => _pauseDialogOpen = true);
    _selection.clear();
    _drag.cancelAll();
    if (_session.state.status == GameSessionStatus.active) _session.pause();
    final p = PrototypeL10n(context), owner = _session;
    final action = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0xA60B2635),
      builder: (context) => !widget.developmentTools
          ? _art13Dialog(context, owner)
          : AlertDialog(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 14,
              ),
              contentPadding: EdgeInsets.zero,
              scrollable: true,
              content: HarborScenePanel(
                title: p.t('paused'),
                illustration: 'anchor_flag',
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      p.t('tapHint'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: harborInk,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 15),
                    if (!owner.outcome.isTerminal)
                      HarborSceneAction(
                        actionKey: const ValueKey('dense-resume'),
                        primary: true,
                        label: p.t('resume'),
                        onPressed: () => Navigator.pop(context, 'resume'),
                      ),
                    if (_session.state.mode == GameMode.journey)
                      HarborSceneAction(
                        actionKey: const ValueKey('dense-restart'),
                        label: p.t('restart'),
                        onPressed: () => Navigator.pop(context, 'restart'),
                      ),
                    HarborSceneAction(
                      actionKey: const ValueKey('dense-menu'),
                      label: _session.state.mode == GameMode.endless
                          ? (p.tr ? 'Kaydet ve çık' : 'Save and exit')
                          : p.t(
                              widget.journeyTitle == null
                                  ? 'menu'
                                  : 'journeyLevels',
                            ),
                      onPressed: () => Navigator.pop(context, 'menu'),
                    ),
                    if (widget.journeyTitle != null &&
                        _session.state.mode == GameMode.journey)
                      HarborSceneAction(
                        icon: Icons.settings_rounded,
                        label: p.t('journeySettings'),
                        onPressed: () =>
                            Navigator.pop(context, 'journey-settings'),
                      ),
                    if (widget.pauseExtras != null) widget.pauseExtras!,
                    if (widget.developmentTools) ...[
                      for (final example in SpatialArenaExample.values)
                        OutlinedButton(
                          key: ValueKey('level-spatial-${example.name}'),
                          onPressed: () =>
                              Navigator.pop(context, 'spatial-${example.name}'),
                          child: Text(p.arenaDifficulty(example.name)),
                        ),
                      OutlinedButton(
                        key: const ValueKey('level-spatial-tactical'),
                        onPressed: () =>
                            Navigator.pop(context, 'spatial-tactical'),
                        child: Text(p.arenaDifficulty('tactical')),
                      ),
                      Text(p.t('changeLevel')),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final combined in [false, true])
                            OutlinedButton(
                              key: ValueKey(
                                combined
                                    ? 'level-transformation-combined'
                                    : 'level-transformation',
                              ),
                              onPressed: () => Navigator.pop(
                                context,
                                combined
                                    ? 'transformation-combined'
                                    : 'transformation',
                              ),
                              child: Text(
                                p.t(
                                  combined
                                      ? 'transformationCombined'
                                      : 'transformationExample',
                                ),
                              ),
                            ),
                          for (final combined in [false, true])
                            OutlinedButton(
                              key: ValueKey(
                                combined
                                    ? 'level-balance-combined'
                                    : 'level-balance',
                              ),
                              onPressed: () => Navigator.pop(
                                context,
                                combined ? 'balance-combined' : 'balance',
                              ),
                              child: Text(
                                p.t(
                                  combined
                                      ? 'balanceCombined'
                                      : 'balanceExample',
                                ),
                              ),
                            ),
                          for (final combined in [false, true])
                            OutlinedButton(
                              key: ValueKey(
                                combined
                                    ? 'level-manual-balance-combined'
                                    : 'level-manual-balance',
                              ),
                              onPressed: () => Navigator.pop(
                                context,
                                combined
                                    ? 'manual-balance-combined'
                                    : 'manual-balance',
                              ),
                              child: Text(
                                combined
                                    ? (p.tr
                                          ? 'Manuel denge + mekanikler'
                                          : 'Manual balance + mechanics')
                                    : (p.tr
                                          ? 'Manuel yük dengesi'
                                          : 'Manual cargo balance'),
                              ),
                            ),
                          OutlinedButton(
                            key: const ValueKey('level-linked'),
                            onPressed: () => Navigator.pop(context, 'linked'),
                            child: Text(p.t('linkedExample')),
                          ),
                          OutlinedButton(
                            key: const ValueKey('level-consequence'),
                            onPressed: () =>
                                Navigator.pop(context, 'consequence'),
                            child: Text(p.t('consequenceExample')),
                          ),
                          OutlinedButton(
                            key: const ValueKey('level-future'),
                            onPressed: () => Navigator.pop(context, 'future'),
                            child: Text(p.t('futureExample')),
                          ),
                          for (final example in ArenaExample.values)
                            OutlinedButton(
                              key: ValueKey('level-${example.name}'),
                              onPressed: () =>
                                  Navigator.pop(context, example.name),
                              child: Text(p.t(example.name)),
                            ),
                        ],
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, 'classic'),
                        child: Text(p.t('classic')),
                      ),
                    ],
                    if (widget.developmentTools)
                      Text(
                        '${p.t('queue')}: ${owner.view.nextShips.map((s) => s.targetUnits).join(' / ')}',
                      ),
                  ],
                ),
              ),
            ),
    );
    if (!mounted || !identical(owner, _session)) return;
    setState(() => _pauseDialogOpen = false);
    if (action == 'journey-settings' || action == 'art13-help') {
      await Navigator.pushNamed(
        context,
        action == 'journey-settings' ? '/settings' : '/help',
      );
      return;
    }
    if (action == 'endless-end') {
      widget.onEndlessEnd?.call();
      return;
    }
    if (action == 'menu') {
      _menu();
      return;
    }
    if (action == 'restart') {
      _restart();
      return;
    }
    if (action == 'classic') {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => const LegacyHarborPrototypeScreen(),
        ),
      );
      return;
    }
    if (action != null && action.startsWith('spatial-')) {
      _animation.stop();
      _flight = null;
      _groupFlights = const [];
      _disposeSession();
      _install(
        action == 'spatial-tactical'
            ? SpatialArenaExamples.tactical()
            : SpatialArenaExamples.build(
                SpatialArenaExample.values.firstWhere(
                  (e) => action == 'spatial-${e.name}',
                ),
              ),
      );
      setState(() {});
      return;
    }
    if (action == 'transformation' || action == 'transformation-combined') {
      _animation.stop();
      _flight = null;
      _groupFlights = const [];
      _disposeSession();
      _install(
        TransformationDevelopmentLevel.build(
          combined: action == 'transformation-combined',
        ),
      );
      setState(() {});
      return;
    }
    if (action == 'balance' ||
        action == 'balance-combined' ||
        action == 'manual-balance' ||
        action == 'manual-balance-combined') {
      _animation.stop();
      _flight = null;
      _groupFlights = const [];
      _disposeSession();
      _install(
        CargoBalanceDevelopmentLevel.build(
          combined:
              action == 'balance-combined' ||
              action == 'manual-balance-combined',
          manualPlacement:
              action == 'manual-balance' || action == 'manual-balance-combined',
        ),
      );
      setState(() {});
      return;
    }
    if (action == 'linked') {
      _animation.stop();
      _flight = null;
      _groupFlights = const [];
      _disposeSession();
      _install(LinkedCargoDevelopmentLevel.build());
      setState(() {});
      return;
    }
    if (action == 'consequence') {
      _animation.stop();
      _flight = null;
      _groupFlights = const [];
      _disposeSession();
      _install(ConsequenceDevelopmentLevel.build());
      setState(() {});
      return;
    }
    if (action == 'future') {
      _animation.stop();
      _flight = null;
      _groupFlights = const [];
      _disposeSession();
      _install(FutureMoveDevelopmentLevel.build());
      setState(() {});
      return;
    }
    final example = ArenaExample.values
        .where((e) => e.name == action)
        .firstOrNull;
    if (example != null) {
      _replace(example);
      return;
    }
    _session.resume();
  }

  String _timeLabel(int milliseconds) {
    final seconds = (milliseconds / 1000).ceil();
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _useAssistance(AssistanceKind kind) async {
    final result = _session.useAssistance(kind);
    await _animate(result);
    if (!mounted || result?.isApplied != true) return;
    final hint = _session.state.runtime.hint;
    if (kind == AssistanceKind.hint &&
        hint?.isCurrent(_session.state) == true) {
      if (hint!.cargoId != null) _selection.select(hint.cargoId!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context),
        view = _session.view,
        report = _session.outcome;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final screenSize = MediaQuery.sizeOf(context);
    final canSideDocks = screenSize.width >= 600 && screenSize.height >= 500;
    final sideDocks = canSideDocks && _preferSideDocks;
    final narrowYard =
        _session.configuration.arenaProfile?.narrow ??
        (_level.example == ArenaExample.hard &&
            _level.layout.size.width / _level.layout.size.height < .70);
    final profile = _session.configuration.arenaProfile;
    final presentedSession = _session.state.sessionId;
    final routeCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    final challenge = profile == null
        ? (p.tr ? 'Yükleme başlıyor' : 'Loading begins')
        : '${p.arenaDifficulty(profile.difficultyKey)}${narrowYard ? (p.tr ? ' · Dar alan' : ' · Narrow yard') : ''}';
    return PopScope(
      canPop: !_session.busy,
      child: Scaffold(
        backgroundColor: harborInk,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1680),
            child: SizedBox(
              width: double.infinity,
              child: SafeArea(
                child: Stack(
                  key: _root,
                  children: [
                    if (!_physicalArena) ...[
                      const Positioned.fill(child: HarborWater()),
                      Positioned.fill(
                        child: QuaysideEnvironment(sideDocks: sideDocks),
                      ),
                    ] else
                      const Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFF103A50), Color(0xFF082B40)],
                            ),
                          ),
                        ),
                      ),
                    QuaysideLayout(
                      sideDocks: sideDocks,
                      queue: _approvedQueue(p),
                      wagonStrip: _approvedWagonStrip(p),
                      mechanics: QuaysideMechanics(
                        title: p.tr ? 'Aktif Mekanikler' : 'Active Mechanics',
                        labels: [
                          if (view.futureMove.enabled)
                            (
                              'Future Move',
                              Icons.hourglass_bottom,
                              const Color(0xFF9658BA),
                            ),
                          if (view.consequence.enabled)
                            ('Consequence', Icons.hub, const Color(0xFFDE893E)),
                          if (_session.configuration.linkedCargo?.enabled ==
                              true)
                            (
                              'Linked Cargo',
                              Icons.link,
                              const Color(0xFF388ABF),
                            ),
                          if (_session.state.transfer.hasCargoBalance)
                            (
                              'Cargo Balance',
                              Icons.balance,
                              const Color(0xFF5B9C64),
                            ),
                          if (_session.configuration.transformation?.enabled ==
                              true)
                            (
                              p.t('transformationExample'),
                              Icons.inventory_2_outlined,
                              const Color(0xFFCE567A),
                            ),
                        ],
                      ),
                      actions: Column(
                        children: [
                          QuaysideControl(
                            label: p.t('undo'),
                            icon: Icons.undo_rounded,
                            count: '${view.undoRemaining}',
                            onPressed:
                                _session.canInteract &&
                                    view.canUndo &&
                                    !_drag.engaged
                                ? _undo
                                : null,
                          ),
                          for (final v in const AssistanceQueries().snapshot(
                            _session.state,
                            areaId: _session.interactionAreaId,
                          ))
                            if (v.kind != AssistanceKind.undo &&
                                v.kind != AssistanceKind.checkpoint)
                              QuaysideControl(
                                label: p.assistance(v.kind),
                                icon: switch (v.kind) {
                                  AssistanceKind.hint =>
                                    Icons.lightbulb_outline,
                                  AssistanceKind.storageCapacity =>
                                    Icons.warehouse_outlined,
                                  AssistanceKind.moves =>
                                    Icons.fast_forward_rounded,
                                  AssistanceKind.time => Icons.more_time,
                                  _ => Icons.anchor,
                                },
                                count: '${v.remaining}',
                                onPressed: _session.canInteract && v.available
                                    ? () => _useAssistance(v.kind)
                                    : null,
                              ),
                        ],
                      ),
                      children: [
                        Container(
                          margin: const EdgeInsets.fromLTRB(7, 4, 7, 3),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFF123C57), Color(0xFF092B40)],
                            ),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: const Color(0xFFE4BF81)),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x44072134),
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${widget.journeyTitle ?? (_session.configuration.transformation?.enabled == true
                                              ? p.t('transformationExample')
                                              : _session.state.transfer.hasCargoBalance
                                              ? p.t('balanceExample')
                                              : _session.configuration.linkedCargo?.enabled == true
                                              ? p.t('linkedExample')
                                              : view.consequence.enabled
                                              ? p.t('consequenceExample')
                                              : view.futureMove.enabled
                                              ? p.t('futureExample')
                                              : 'PRO-02 - ${p.t(_level.example.name)}')}\n${p.tr ? 'Hamle' : 'Moves'} ${view.movesRemaining ?? '∞'}  ·  ${p.tr ? 'Yük' : 'Cargo'} ${report.completedGoalCount}/${report.initialCargoCount}${MediaQuery.sizeOf(context).height < 450 ? ' | ${p.t('journeyTime')}: ${_timeLabel(view.remainingMilliseconds ?? _session.state.activeElapsedMilliseconds)}' : ''}',
                                      key: const ValueKey('dense-level-status'),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: const Color(0xFFFFF2D6),
                                        fontWeight: FontWeight.w800,
                                        fontSize:
                                            MediaQuery.sizeOf(context).width <
                                                360
                                            ? 14
                                            : 15,
                                        height: 1.15,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        minHeight: 7,
                                        backgroundColor: const Color(
                                          0xFF164F71,
                                        ),
                                        color: const Color(0xFFE8C36B),
                                        value: report.initialCargoCount == 0
                                            ? 0.0
                                            : (report.completedGoalCount /
                                                      report.initialCargoCount)
                                                  .clamp(0.0, 1.0)
                                                  .toDouble(),
                                      ),
                                    ),
                                    if (MediaQuery.sizeOf(context).height >=
                                        450)
                                      Text(
                                        '${p.t('journeyTime')}: ${_timeLabel(view.remainingMilliseconds ?? _session.state.activeElapsedMilliseconds)}',
                                        key: const ValueKey('quayside-clock'),
                                        style: const TextStyle(
                                          color: harborCream,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    if (narrowYard)
                                      Text(
                                        challenge,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFFFFD187),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (_session.configuration.checkpointPolicy !=
                                  null)
                                PopupMenuButton<String>(
                                  key: const ValueKey(
                                    'journey-checkpoint-menu',
                                  ),
                                  enabled: _session.canInteract,
                                  tooltip: p.t('journeyCheckpoint'),
                                  icon: const Icon(
                                    Icons.bookmark_border,
                                    color: Colors.white,
                                  ),
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      value: 'create',
                                      enabled: HarborSession.queries
                                          .canCreateCheckpoint(_session.state),
                                      child: Text(p.t('journeyCheckpoint')),
                                    ),
                                    PopupMenuItem(
                                      value: 'restore',
                                      enabled:
                                          _session.state.checkpoint != null &&
                                          HarborSession.queries
                                              .canRestoreCheckpoint(
                                                _session.state,
                                                _session.state.checkpoint!,
                                              ),
                                      child: Text(p.t('journeyRestore')),
                                    ),
                                  ],
                                  onSelected: (action) => _animate(
                                    action == 'create'
                                        ? _session.createCheckpoint()
                                        : _session.restoreCheckpoint(),
                                  ),
                                ),
                              if (_session.configuration.assistance != null)
                                PopupMenuButton<AssistanceKind>(
                                  key: const ValueKey('assistance-menu'),
                                  tooltip: p.assistance(AssistanceKind.hint),
                                  enabled: _session.canInteract,
                                  icon: const Icon(Icons.lightbulb_outline),
                                  color: commerceCream,
                                  surfaceTintColor: Colors.transparent,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: const BorderSide(
                                      color: commerceGold,
                                      width: 2,
                                    ),
                                  ),
                                  constraints: const BoxConstraints(
                                    minWidth: 180,
                                    maxWidth: 280,
                                  ),
                                  itemBuilder: (_) => [
                                    PopupMenuItem<AssistanceKind>(
                                      enabled: false,
                                      child: Text(
                                        p.tr ? 'YARDIMCILAR' : 'HELPERS',
                                        key: const ValueKey('art26-title'),
                                        style: const TextStyle(
                                          color: commerceNavy,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    for (final v
                                        in const AssistanceQueries().snapshot(
                                          _session.state,
                                          areaId: _session.interactionAreaId,
                                        ))
                                      PopupMenuItem(
                                        key: ValueKey('assist-${v.kind.name}'),
                                        value: v.kind,
                                        enabled: v.available,
                                        child: HarborAssistanceRow(
                                          kind: v.kind,
                                          label: p.assistance(v.kind),
                                          remaining: v.remaining,
                                          available: v.available,
                                        ),
                                      ),
                                    if (widget.onPurchaseHint != null)
                                      PopupMenuItem<AssistanceKind>(
                                        enabled: false,
                                        child: TextButton(
                                          key: const ValueKey('buy-paid-hint'),
                                          onPressed: () async {
                                            Navigator.pop(context);
                                            final owner = _session;
                                            final success =
                                                await widget.onPurchaseHint!();
                                            if (!mounted ||
                                                !identical(owner, _session) ||
                                                !success)
                                              return;
                                            final hint =
                                                owner.state.runtime.hint;
                                            if (hint?.isCurrent(owner.state) ==
                                                    true &&
                                                hint!.cargoId != null)
                                              _selection.select(hint.cargoId!);
                                          },
                                          child: Text(
                                            widget.purchaseHintLabel ?? '',
                                          ),
                                        ),
                                      ),
                                  ],
                                  onSelected: _useAssistance,
                                ),
                              if (screenSize.height < 640)
                                _compactHarborSummary(p),
                              IconButton(
                                key: const ValueKey('dense-pause'),
                                tooltip: p.t('pause'),
                                onPressed:
                                    _session.busy ||
                                        !_session.canInteract ||
                                        _pauseDialogOpen ||
                                        _modalOpen
                                    ? null
                                    : _pause,
                                icon: const Icon(Icons.pause_rounded),
                              ),
                            ],
                          ),
                        ),
                        if (view.consequence.enabled)
                          ConsequenceControls(
                            session: _session,
                            drag: _drag,
                            onDrop: _drop,
                            selectedTransferPoints: {
                              for (final point
                                  in view.consequence.transferPoints)
                                if (_selection
                                    .transferTargets(point.id)
                                    .isNotEmpty)
                                  point.id,
                            },
                            onTransfer: (point) async {
                              final targets = _selection.transferTargets(point);
                              if (targets.length == 1) {
                                await _tapTarget(targets.single.destination);
                              } else if (!_selection.chooseTransferPoint(
                                point,
                              )) {
                                _message(p.t('areaDropInvalid'));
                              }
                            },
                            onArea: (id) {
                              _selection.clear();
                              _drag.cancelAll();
                              _session.setInteractionArea(id);
                              _frame();
                            },
                          ),
                        if (view.futureMove.enabled)
                          FutureMoveControls(
                            view: view.futureMove,
                            enabled: _session.canInteract && !_drag.engaged,
                            onWait: (next) => _animate(
                              _session.waitFutureMove(untilNext: next),
                            ),
                            onCancel: (id) =>
                                _animate(_session.cancelFutureMove(id)),
                          ),
                        SizedBox(
                          height: sideDocks
                              ? null
                              : MediaQuery.sizeOf(context).height < 600
                              ? 96
                              : scale > 1.6
                              ? 130
                              : MediaQuery.sizeOf(context).width > 900
                              ? 190
                              : _physicalArena
                              ? 104
                              : 136,
                          child: DecoratedBox(
                            decoration: _physicalArena
                                ? BoxDecoration(
                                    gradient: const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Color(0xFF125A76),
                                        Color(0xFF249FA8),
                                      ],
                                    ),
                                    border: Border(
                                      bottom: sideDocks
                                          ? BorderSide.none
                                          : const BorderSide(
                                              color: Color(0xFFD9B66E),
                                              width: 4,
                                            ),
                                      left: sideDocks
                                          ? const BorderSide(
                                              color: Color(0xFFD9B66E),
                                              width: 4,
                                            )
                                          : BorderSide.none,
                                    ),
                                  )
                                : const BoxDecoration(),
                            child: Flex(
                              direction: sideDocks
                                  ? Axis.vertical
                                  : Axis.horizontal,
                              children: [
                                for (
                                  var i = 0;
                                  i < view.loadingPoints.length;
                                  i++
                                )
                                  Expanded(
                                    child: _dock(view.loadingPoints[i], i, p),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        Flexible(
                          fit: FlexFit.loose,
                          child: LayoutBuilder(
                            builder: (context, available) {
                              final arena = consequenceArenaBounds(
                                _session,
                                _level.layout,
                              );
                              final projected = _projection.bounds(arena);
                              final fittedHeight = math.min(
                                available.maxHeight,
                                math.max(
                                  1.0,
                                  (available.maxWidth - 4) /
                                          projected.width *
                                          projected.height +
                                      4,
                                ),
                              );
                              return SizedBox(
                                height: _physicalArena
                                    ? available.maxHeight
                                    : fittedHeight,
                                child: Stack(
                                  children: [
                                    if (_physicalArena)
                                      const Positioned.fill(
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: [
                                                Color(0xFF17677A),
                                                Color(0xFF0F485C),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    Positioned.fill(
                                      child: LayoutBuilder(
                                        builder: (context, bounds) {
                                          final next = Size(
                                            bounds.maxWidth,
                                            bounds.maxHeight,
                                          );
                                          if (next != _viewport) {
                                            _viewport = next;
                                            WidgetsBinding.instance
                                                .addPostFrameCallback((_) {
                                                  if (mounted) _frame();
                                                });
                                          }
                                          return ClipRect(
                                            key: const ValueKey('dense-arena'),
                                            child: GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTap: _clearCargoFocus,
                                              child: InteractiveViewer(
                                                key: const ValueKey(
                                                  'arena-camera',
                                                ),
                                                transformationController:
                                                    _camera,
                                                constrained: false,
                                                alignment: Alignment.topLeft,
                                                minScale: .001,
                                                maxScale: _arenaMaximumScale,
                                                panEnabled:
                                                    widget.developmentTools &&
                                                    !_drag.engaged,
                                                scaleEnabled:
                                                    widget.developmentTools &&
                                                    !_drag.engaged,
                                                boundaryMargin:
                                                    const EdgeInsets.all(100),
                                                child: DenseArenaCanvas(
                                                  session: _session,
                                                  layout: _level.layout,
                                                  drag: _drag,
                                                  worldKey: _world,
                                                  isometric: _isometric,
                                                  labelAngle: _projection.angle,
                                                  selectedCargoIds: {
                                                    for (final p
                                                        in _level
                                                            .layout
                                                            .placements)
                                                      if (_selection.contains(
                                                        p.cargoId,
                                                      ))
                                                        p.cargoId,
                                                  },
                                                  onBackground:
                                                      _clearCargoFocus,
                                                  inspectedCargoId:
                                                      _inspectedCargo,
                                                  selectedGroupId:
                                                      _selection
                                                          .selection
                                                          ?.linkedGroup
                                                          ?.group
                                                          ?.id ??
                                                      _drag
                                                          .selectedGroup
                                                          ?.group
                                                          ?.id,
                                                  onCargo: _tapCargo,
                                                  onInvalid: () => _message(
                                                    p.t(
                                                      view.consequence.enabled
                                                          ? 'areaDropInvalid'
                                                          : 'dragInvalid',
                                                    ),
                                                  ),
                                                  progress: _session.busy
                                                      ? 0
                                                      : 1,
                                                  motion: _animation,
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    if (widget.developmentTools)
                                      Positioned(
                                        right: 6,
                                        bottom: 6,
                                        child: Flex(
                                          // Full camera tools remain available for
                                          // previews; Journey needs only reset and pinch.
                                          direction:
                                              widget.journeyTitle != null ||
                                                  MediaQuery.sizeOf(context)
                                                          .height <
                                                      600
                                              ? Axis.horizontal
                                              : Axis.vertical,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (widget.developmentTools)
                                              IconButton(
                                                key: const ValueKey('zoom-in'),
                                                tooltip: p.t('zoomIn'),
                                                onPressed: () => _zoom(1.3),
                                                icon: const Icon(Icons.add),
                                              ),
                                            IconButton(
                                              key: const ValueKey('zoom-fit'),
                                              tooltip: p.t('overview'),
                                              onPressed: () =>
                                                  _frame(overview: true),
                                              icon: const Icon(
                                                Icons.fit_screen_rounded,
                                              ),
                                            ),
                                            if (widget.developmentTools)
                                              IconButton(
                                                key: const ValueKey('zoom-out'),
                                                tooltip: p.t('zoomOut'),
                                                onPressed: () => _zoom(1 / 1.3),
                                                icon: const Icon(Icons.remove),
                                              ),
                                          ],
                                        ),
                                      ),
                                    Positioned(
                                      right: 6,
                                      top: 6,
                                      child: PopupMenuButton<String>(
                                        key: const ValueKey('arena-view-menu'),
                                        tooltip: p.tr
                                            ? 'Kamera ve görünüm'
                                            : 'Camera and view',
                                        enabled:
                                            _session.canInteract &&
                                            !_drag.engaged &&
                                            !_session.busy &&
                                            !_modalOpen,
                                        icon: const Icon(
                                          Icons.cameraswitch_outlined,
                                          color: harborInk,
                                        ),
                                        color: const Color(0xFFFFF4DF),
                                        onSelected: _changeCamera,
                                        itemBuilder: (_) => [
                                          PopupMenuItem(
                                            value: 'left',
                                            key: const ValueKey('camera-left'),
                                            child: Text(
                                              p.tr
                                                  ? 'Sola döndür'
                                                  : 'Rotate left',
                                            ),
                                          ),
                                          PopupMenuItem(
                                            value: 'right',
                                            key: const ValueKey('camera-right'),
                                            child: Text(
                                              p.tr
                                                  ? 'Sağa döndür'
                                                  : 'Rotate right',
                                            ),
                                          ),
                                          CheckedPopupMenuItem(
                                            value: 'iso',
                                            key: const ValueKey('camera-iso'),
                                            checked: _isometric,
                                            child: Text(
                                              p.tr ? 'İzometrik' : 'Isometric',
                                            ),
                                          ),
                                          CheckedPopupMenuItem(
                                            value: 'top',
                                            key: const ValueKey('camera-top'),
                                            checked: !_isometric,
                                            child: Text(
                                              p.tr
                                                  ? 'Tepeden görünüm'
                                                  : 'Top-down',
                                            ),
                                          ),
                                          CheckedPopupMenuItem(
                                            value: 'side',
                                            key: const ValueKey(
                                              'camera-side-docks',
                                            ),
                                            enabled: canSideDocks,
                                            checked: sideDocks,
                                            child: Text(
                                              p.tr
                                                  ? 'Gemiler sağda'
                                                  : 'Ships on right',
                                            ),
                                          ),
                                          PopupMenuItem(
                                            value: 'fit',
                                            key: const ValueKey('camera-fit'),
                                            child: Text(p.t('overview')),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Positioned(
                                      left: 6,
                                      top: 6,
                                      child: IconButton(
                                        key: const ValueKey('cargo-picker'),
                                        tooltip: p.t('chooseCargo'),
                                        style: IconButton.styleFrom(
                                          backgroundColor: const Color(
                                            0xEFFFF6DE,
                                          ),
                                          foregroundColor: harborInk,
                                        ),
                                        onPressed: _session.canInteract
                                            ? _picker
                                            : null,
                                        icon: const Icon(
                                          Icons.touch_app_outlined,
                                        ),
                                      ),
                                    ),
                                    if (view.consequence.heldCargo.isNotEmpty)
                                      Positioned(
                                        left: 6,
                                        right: 64,
                                        bottom: 6,
                                        height: 52,
                                        child: ConsequenceHoldingStrip(
                                          selectedCargoIds: {
                                            for (final e
                                                in view.consequence.heldCargo)
                                              if (_selection.contains(
                                                e.cargo.id,
                                              ))
                                                e.cargo.id,
                                          },
                                          session: _session,
                                          drag: _drag,
                                          onCargo: _tapCargo,
                                          onInvalid: () => _message(
                                            p.t(
                                              view.consequence.enabled
                                                  ? 'areaDropInvalid'
                                                  : 'dragInvalid',
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (report.kind ==
                                        GameOutcomeKind.recoveryAvailable)
                                      Positioned(
                                        left: 56,
                                        right: 56,
                                        top: 6,
                                        child: Material(
                                          color: const Color(0xFFFFE3A1),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          child: InkWell(
                                            onTap: view.canUndo ? _undo : null,
                                            child: Padding(
                                              padding: const EdgeInsets.all(8),
                                              child: Text(
                                                p.t('recovery'),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                        for (final station in view.stations)
                          TransformationStationPanel(
                            tapAccepts: _selection.accepts(
                              CargoDestination.transformation(station.id),
                            ),
                            selectedCargoIds: {
                              for (final e in station.outputs)
                                if (_selection.contains(e.cargo.id)) e.cargo.id,
                            },
                            session: _session,
                            drag: _drag,
                            station: station,
                            progress: _animation,
                            onOpen: () => _openTransformation(station),
                            onDrop: _drop,
                            onCargo: _tapCargo,
                          ),
                        SizedBox(
                          height: MediaQuery.sizeOf(context).height < 600
                              ? 60
                              : scale > 1.6
                              ? 96
                              : 70,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 620),
                              child: _storageArea(p),
                            ),
                          ),
                        ),
                      ],
                    ),
                    for (final flight in _groupFlights)
                      AnimatedBuilder(
                        animation: _animation,
                        builder: (context, _) {
                          final t = Curves.easeInOutCubic.transform(
                            _animation.value,
                          );
                          final point =
                              Offset.lerp(flight.from, flight.to, t)! -
                              Offset(0, math.sin(t * math.pi) * 48);
                          return Positioned(
                            key: ValueKey(
                              'linked-flight-${flight.cargo.id.value}',
                            ),
                            left: point.dx - 36,
                            top: point.dy - 25,
                            width: 72,
                            height: 50,
                            child: IgnorePointer(
                              child: DenseCargoVisual(cargo: flight.cargo),
                            ),
                          );
                        },
                      ),
                    if (_flight case final _Flight flight)
                      AnimatedBuilder(
                        animation: _animation,
                        builder: (context, _) {
                          final t = Curves.easeInOutCubic.transform(
                                _animation.value,
                              ),
                              point =
                                  Offset.lerp(flight.from, flight.to, t)! -
                                  Offset(0, math.sin(t * math.pi) * 48);
                          return Positioned(
                            left: point.dx - 36,
                            top: point.dy - 25,
                            width: 72,
                            height: 50,
                            child: IgnorePointer(
                              child: DenseCargoVisual(cargo: flight.cargo),
                            ),
                          );
                        },
                      ),
                    _gameplayFeedback(),
                    if (routeCurrent &&
                        !_pauseDialogOpen &&
                        !_modalOpen &&
                        !widget.developmentTools &&
                        !report.isTerminal &&
                        view.status == GameSessionStatus.paused)
                      Positioned.fill(
                        child: BlockSemantics(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              const ModalBarrier(
                                dismissible: false,
                                color: Color(0xA60B2635),
                              ),
                              Center(
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 16,
                                  ),
                                  child: _art13Panel(
                                    context,
                                    titleKey: const ValueKey('dense-result'),
                                    onResume: _session.resume,
                                    onRestart:
                                        _session.state.mode == GameMode.journey
                                        ? _restart
                                        : null,
                                    onExit: _menu,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (routeCurrent &&
                        !_pauseDialogOpen &&
                        !_modalOpen &&
                        report.isTerminal &&
                        widget.terminalPresentation != null)
                      Positioned.fill(
                        child: BlockSemantics(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              const ModalBarrier(dismissible: false),
                              widget.terminalPresentation!,
                            ],
                          ),
                        ),
                      ),
                    if (routeCurrent &&
                        !_pauseDialogOpen &&
                        !_modalOpen &&
                        ((report.isTerminal &&
                                widget.terminalPresentation == null) ||
                            (widget.developmentTools &&
                                view.status == GameSessionStatus.paused)))
                      Positioned.fill(
                        child: BlockSemantics(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              const ModalBarrier(
                                dismissible: false,
                                color: Color(0xA60B2635),
                              ),
                              Center(
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 16,
                                  ),
                                  child: HarborScenePanel(
                                    key: const ValueKey(
                                      'harbor-scene-result-panel',
                                    ),
                                    titleKey: const ValueKey('dense-result'),
                                    title: p.t(
                                      report.isTerminal
                                          ? (report.kind == GameOutcomeKind.won
                                                ? 'won'
                                                : 'lost')
                                          : 'paused',
                                    ),
                                    emblem: report.kind == GameOutcomeKind.won
                                        ? Icons.emoji_events_rounded
                                        : report.isTerminal
                                        ? Icons.sailing_rounded
                                        : Icons.anchor_rounded,
                                    illustration:
                                        report.kind == GameOutcomeKind.won
                                        ? 'anchor_sign'
                                        : report.isTerminal
                                        ? 'lifebuoy'
                                        : 'anchor_flag',
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (report.isTerminal)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 12,
                                            ),
                                            child: Text(
                                              '${report.completedGoalCount}/${report.initialCargoCount} · ${p.t('used')}: ${report.movesUsed} · ${p.t('departed')}: ${report.departedShipCount}',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                color: harborInk,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                        if (widget.journeyResult != null &&
                                            report.isTerminal)
                                          widget.journeyResult!,
                                        if (report.kind == GameOutcomeKind.lost)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 10,
                                            ),
                                            child: Text(
                                              p.t(
                                                report.reason ==
                                                        GameOutcomeReason
                                                            .timeLimitReached
                                                    ? 'journeyTimeExpired'
                                                    : report.reason ==
                                                          GameOutcomeReason
                                                              .moveLimitReached
                                                    ? 'limit'
                                                    : 'noMoves',
                                              ),
                                              textAlign: TextAlign.center,
                                            ),
                                          ),
                                        if (!report.isTerminal) ...[
                                          Text(
                                            p.t('tapHint'),
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              color: harborInk,
                                              fontSize: 14,
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          HarborSceneAction(
                                            actionKey: const ValueKey(
                                              'dense-resume',
                                            ),
                                            primary: true,
                                            label: p.t('resume'),
                                            onPressed: _session.resume,
                                          ),
                                        ],
                                        if (_session.state.mode ==
                                            GameMode.journey)
                                          HarborSceneAction(
                                            actionKey: const ValueKey(
                                              'dense-restart',
                                            ),
                                            label: p.t('restart'),
                                            onPressed: _restart,
                                          ),
                                        HarborSceneAction(
                                          actionKey: const ValueKey(
                                            'dense-menu',
                                          ),
                                          label:
                                              _session.state.mode ==
                                                  GameMode.endless
                                              ? (p.tr
                                                    ? 'Kaydet ve çık'
                                                    : 'Save and exit')
                                              : p.t(
                                                  widget.journeyTitle == null
                                                      ? 'menu'
                                                      : 'journeyLevels',
                                                ),
                                          onPressed: _menu,
                                        ),
                                        if (!report.isTerminal &&
                                            widget.journeyTitle != null &&
                                            _session.state.mode ==
                                                GameMode.journey)
                                          HarborSceneAction(
                                            icon: Icons.settings_rounded,
                                            label: p.t('journeySettings'),
                                            onPressed: () =>
                                                Navigator.pushNamed(
                                                  context,
                                                  '/settings',
                                                ),
                                          ),
                                        if (!report.isTerminal &&
                                            widget.pauseExtras != null)
                                          widget.pauseExtras!,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (_showArrival &&
                        !report.isTerminal &&
                        view.status == GameSessionStatus.active)
                      Positioned.fill(
                        child: HarborArrivalOverlay(
                          key: ValueKey('arrival-${presentedSession.value}'),
                          title: widget.journeyTitle!,
                          challenge: challenge,
                          skipLabel: p.tr ? 'Başla' : 'Start',
                          onComplete: () {
                            if (_session.state.sessionId == presentedSession)
                              _finishArrival();
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _approvedBand({required Widget child}) => Container(
    margin: const EdgeInsets.fromLTRB(7, 2, 7, 3),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: const Color(0xFF123C57),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFE4BF81)),
    ),
    child: DefaultTextStyle.merge(
      style: const TextStyle(
        color: Color(0xFFFFEBCD),
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
      child: IconTheme.merge(
        data: const IconThemeData(color: Color(0xFFE4BF81), size: 17),
        child: child,
      ),
    ),
  );

  // Read-only compact alternative to the two full-width summary bands.
  // It never exposes queued acceptance rules or hidden cargo properties.
  Widget _compactHarborSummary(PrototypeL10n p) {
    final view = _session.view;
    final wagons = [
      for (final train in view.activeTrains)
        for (final wagon in train.activeWagons) wagon,
    ];
    final selectedId = _selection.selection?.cargoId;
    final selected = selectedId == null
        ? null
        : _session.state.transfer.locate(selectedId)?.cargo;
    const style = TextStyle(
      color: Color(0xFF123C57),
      fontWeight: FontWeight.w700,
      fontSize: 13,
    );
    final summary = <String>[
      p.tr ? 'Sıradaki gemiler' : 'Next ships',
      if (view.nextShips.isEmpty) p.t('queueEmpty'),
      for (var i = 0; i < view.nextShips.length; i++)
        '${i + 1}. ${p.t('ship')} · ${view.nextShips[i].targetUnits}',
      '${p.tr ? 'Aktif vagonlar' : 'Active wagons'}: ${wagons.length}',
      if (selected != null)
        '${p.tr ? 'Seçili yük' : 'Selected cargo'} · '
            '${p.color(selected.properties.colorId)} · '
            '${p.tr ? 'Alan' : 'Units'} ${selected.capacityUnits} · '
            '${p.t('weight')} ${selected.weight}',
    ];
    return PopupMenuButton<int>(
      key: const ValueKey('compact-harbor-summary'),
      tooltip: p.tr ? 'Gemi ve vagon bilgileri' : 'Ship and wagon information',
      enabled: _session.canInteract && !_drag.engaged && !_modalOpen,
      icon: const Icon(Icons.info_outline, color: Color(0xFFE4BF81)),
      color: const Color(0xFFFFEBCD),
      itemBuilder: (_) => [
        for (final line in summary)
          PopupMenuItem<int>(enabled: false, child: Text(line, style: style)),
      ],
    );
  }

  Widget _approvedQueue(PrototypeL10n p) {
    final queue = _session.view.nextShips;
    return _approvedBand(
      child: Row(
        children: [
          const Icon(Icons.directions_boat_outlined),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              p.tr ? 'Sıradaki' : 'Next ships',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: queue.isEmpty
                ? Text(p.t('queueEmpty'), overflow: TextOverflow.ellipsis)
                : Row(
                    children: [
                      for (final next in queue.take(3))
                        Expanded(
                          child: Semantics(
                            label: '${p.t('ship')} · ${next.targetUnits}',
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.directions_boat_filled),
                                  const SizedBox(width: 3),
                                  Text('${next.targetUnits}'),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _approvedWagonStrip(PrototypeL10n p) {
    final view = _session.view;
    // The arena already owns the real wagon/cargo hit areas. This strip is an
    // inventory summary only; it neither moves cargo nor duplicates targets.
    final wagons = [
      for (final train in view.activeTrains)
        for (final wagon in train.activeWagons) wagon,
    ];
    final yard = _session.state.transfer.yard;
    final selectedId = _selection.selection?.cargoId;
    final selected = selectedId == null
        ? null
        : _session.state.transfer.locate(selectedId)?.cargo;
    if (wagons.isEmpty && selected == null) return const SizedBox.shrink();
    return _approvedBand(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wagons.isNotEmpty)
            SizedBox(
              height: 29,
              child: Row(
                children: [
                  const Icon(Icons.train_outlined),
                  const SizedBox(width: 5),
                  Text('${p.tr ? 'Vagon' : 'Wagons'} ${wagons.length}'),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: wagons.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (_, i) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF092B40),
                          border: Border.all(color: const Color(0xFFBDA574)),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 27,
                              height: 22,
                              child: HarborArt('wagon_standard'),
                            ),
                            const SizedBox(width: 3),
                            Text('V${i + 1}'),
                            for (final cargo
                                in wagons[i].cargo
                                    .where((c) => !yard.isFullyOccluded(c.id))
                                    .take(3))
                              Container(
                                width: 9,
                                height: 11,
                                margin: const EdgeInsets.only(left: 3),
                                decoration: BoxDecoration(
                                  color: yard.isColorMasked(cargo.id)
                                      ? const Color(0xFF7B8792)
                                      : cargoColor(cargo.properties.colorId),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (selected != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Container(
                    width: 16,
                    height: 12,
                    decoration: BoxDecoration(
                      color: cargoColor(selected.properties.colorId),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${p.tr ? 'Seçili yük' : 'Selected cargo'} · '
                      '${p.color(selected.properties.colorId)} · '
                      '${p.tr ? 'Alan' : 'Units'} ${selected.capacityUnits} · '
                      '${p.t('weight')} ${selected.weight}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _dock(GameDockView dock, int index, PrototypeL10n p) {
    final ship = dock.ship,
        target = ship == null ? null : CargoDestination.ship(ship.id);
    final accepts =
        target != null &&
        (_selection.accepts(target) || _drag.accepts(_drag.active, target));
    final visibleColor = ship?.matching.visibleConditions
        .whereType<ColorMatch>()
        .firstOrNull
        ?.colorId;
    final departingCargo =
        _session.transition?.result.transfers
            .expand((t) => t.shipFlow?.departures ?? <ShipDeparture>[])
            .where((d) => d.pointId == dock.id)
            .firstOrNull
            ?.ship
            .loadedCargo ??
        const <CargoContainer>[];
    final last = ship?.loadedCargo.lastOrNull;
    final canRetrieve =
        last != null &&
        dock.reachable &&
        _drag.canBegin &&
        HarborSession.queries
                .selectCargo(
                  _session.state,
                  last.id,
                  areaId: _session.interactionAreaId,
                )
                .decision ==
            CargoMoveDecision.retrieval;
    final arrival =
        _session.transition?.result.events.any(
          (e) => e.kind == GameEventKind.shipArrived && e.ownerId == dock.id,
        ) ??
        false;
    final departed =
        _session.transition?.result.events.any(
          (e) => e.kind == GameEventKind.shipDeparted && e.ownerId == dock.id,
        ) ??
        false;
    final dockVisual = DragTarget<HarborDragPayload>(
      onWillAcceptWithDetails: (d) =>
          target != null && _drag.accepts(d.data.ticket, target),
      onAcceptWithDetails: (d) => _drop(d.data, target!),
      builder: (context, candidates, rejected) => Container(
        key: _docks[dock.id],
        margin: const EdgeInsets.fromLTRB(1, 0, 1, 0),
        padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 2),
        decoration: BoxDecoration(
          color: accepts ? const Color(0x2274CFA9) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: accepts ? harborGold : Colors.transparent,
            width: 2,
          ),
        ),
        child: HarborCargoDraggable(
          drag: _drag,
          cargoId: last?.id,
          canDrag: canRetrieve,
          feedback: Material(
            type: MaterialType.transparency,
            child: SizedBox(
              width: 96,
              height: 64,
              child: last == null
                  ? const SizedBox()
                  : DenseCargoVisual(
                      cargo: last,
                      showWeight: _session.state.transfer.hasCargoBalance,
                    ),
            ),
          ),
          child: GestureDetector(
            key: ValueKey('dense-dock-${dock.id.value}'),
            behavior: HitTestBehavior.opaque,
            onTap:
                ship == null ||
                    (!dock.reachable && !accepts) ||
                    !_session.canInteract
                ? null
                : () => _selection.selection != null
                      ? _tapTarget(CargoDestination.ship(ship.id))
                      : _manifest(ship),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: accepts
                          ? const [Color(0xFFFFE391), Color(0xFFF4C54B)]
                          : const [Color(0xFFFFF9E8), Color(0xFFF0DFC2)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(color: Color(0x5512374A), offset: Offset(0, 2)),
                    ],
                    border: Border.all(
                      color: accepts ? harborGold : const Color(0xFFCBB088),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (visibleColor != null)
                          Container(
                            width: 13,
                            height: 13,
                            decoration: BoxDecoration(
                              color: cargoColor(visibleColor),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        const SizedBox(width: 4),
                        if (accepts)
                          const Icon(
                            Icons.check_rounded,
                            color: harborInk,
                            size: 14,
                          )
                        else if (!dock.reachable)
                          const Padding(
                            padding: EdgeInsets.only(right: 3),
                            child: Icon(
                              Icons.lock_outline_rounded,
                              color: harborInk,
                              size: 12,
                            ),
                          ),
                        Text(
                          ship == null
                              ? p.t('emptyDock')
                              : '${ship.usedCapacity}/${ship.totalCapacity}${ship.reservedCapacity > 0 ? ' (+${ship.reservedCapacity})' : ''}',
                          semanticsLabel: ship == null
                              ? null
                              : '${String.fromCharCode(65 + index)} · ${p.color(visibleColor)} · ${ship.usedCapacity}/${ship.totalCapacity}; ${p.t('futureReserved')}: ${ship.reservedCapacity}; ${p.t('weight')}: ${ship.reservedWeight}',
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            color: harborInk,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: AnimatedBuilder(
                    animation: _animation,
                    builder: (context, _) => ClipRect(
                      child: Stack(
                        children: [
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: Padding(
                              padding: EdgeInsets.zero,
                              child: Transform.translate(
                                offset: Offset(
                                  arrival ? -(1 - _animation.value) * 100 : 0,
                                  0,
                                ),
                                child: SizedBox(
                                  width: MediaQuery.sizeOf(context).width > 900
                                      ? 300
                                      : 160,
                                  child: ship == null
                                      ? const Icon(
                                          Icons.anchor_rounded,
                                          color: Colors.white54,
                                        )
                                      : BalancedShipMotion(
                                          balance: ship.balance,
                                          child: HarborShipArt(
                                            cargo: ship.loadedCargo,
                                            acceptanceColor: visibleColor,
                                            capacity: ship.totalCapacity,
                                            topDown: !_isometric,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                          if (departed)
                            Positioned.fill(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    bottom:
                                        ship?.balance != null ||
                                            MediaQuery.sizeOf(context).height <
                                                600
                                        ? 0
                                        : 0,
                                  ),
                                  child: Transform.translate(
                                    offset: Offset(_animation.value * 190, 0),
                                    child: Opacity(
                                      opacity: 1 - _animation.value,
                                      child: SizedBox(
                                        width:
                                            MediaQuery.sizeOf(context).width >
                                                900
                                            ? 300
                                            : 160,
                                        child: HarborShipArt(
                                          cargo: departingCargo,
                                          acceptanceColor: departingCargo
                                              .firstOrNull
                                              ?.properties
                                              .colorId,
                                          capacity: departingCargo.fold<int>(
                                            0,
                                            (sum, c) => sum + c.capacityUnits,
                                          ),
                                          topDown: !_isometric,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (ship?.balance != null)
                  ShipBalanceIndicator(
                    key: ValueKey('balance-${ship!.id.value}'),
                    ship: ship,
                    preview:
                        _selection.balancePreviews[ship.id] ??
                        _drag.balancePreviews[ship.id],
                    reservation: _drag.previewIsReservation,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return Opacity(
      opacity: dock.reachable || accepts ? 1 : .85,
      child: dockVisual,
    );
  }

  Widget _undoButton(PrototypeL10n p) {
    final view = _session.view;
    return IconButton(
      key: const ValueKey('dense-undo'),
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xFF16445E),
        foregroundColor: const Color(0xFFFFEBCD),
        disabledBackgroundColor: const Color(0xFF275C70),
        disabledForegroundColor: const Color(0xFFC8E4E8),
        side: const BorderSide(color: Color(0xFFE4BF81)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      tooltip: '${p.t('undo')} (${view.undoRemaining})',
      onPressed: _session.canInteract && view.canUndo && !_drag.engaged
          ? _undo
          : null,
      icon: Badge(
        label: Text('${view.undoRemaining}'),
        child: const Icon(Icons.undo_rounded),
      ),
    );
  }

  Widget _storageArea(PrototypeL10n p) {
    final view = _session.view,
        target = CargoDestination.storage(view.storage.id),
        accepts =
            _selection.accepts(target) ||
            _drag.accepts(
              _drag.active,
              CargoDestination.storage(view.storage.id),
            );
    return GestureDetector(
      onTap: () => _tapTarget(target),
      child: DragTarget<HarborDragPayload>(
        onWillAcceptWithDetails: (d) => _drag.accepts(d.data.ticket, target),
        onAcceptWithDetails: (d) => _drop(d.data, target),
        builder: (context, candidates, rejected) => Container(
          key: _storage,
          margin: const EdgeInsets.fromLTRB(6, 0, 6, 3),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: accepts
                  ? const [Color(0xFF225C62), Color(0xFF123C57)]
                  : const [Color(0xFF123C57), Color(0xFF092B40)],
            ),
            boxShadow: const [
              BoxShadow(color: Color(0x551B3948), offset: Offset(0, 2)),
            ],
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: accepts ? harborGold : const Color(0xFFE4BF81),
              width: 2,
            ),
          ),
          child: Row(
            key: const ValueKey('dense-storage'),
            children: [
              _undoButton(p),
              if (accepts)
                const Icon(
                  Icons.add_circle_outline,
                  color: harborGold,
                  size: 20,
                ),
              Semantics(
                label:
                    '${p.t('depot')} ${view.storage.usedCapacity}/${view.storage.capacity}',
                child: SizedBox(
                  width: 72,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          height: 26,
                          width: 52,
                          child: HarborArt('depot'),
                        ),
                        Text(
                          view.consequence.enabled
                              ? p.t(
                                  view.consequence.storagePolicy ==
                                          ConsequenceStoragePolicy.shared
                                      ? 'sharedStorage'
                                      : 'separateStorage',
                                )
                              : p.t('depotShort'),
                          style: const TextStyle(
                            color: Color(0xFFFFEBCD),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${view.storage.usedCapacity}/${view.storage.capacity}',
                          style: const TextStyle(
                            color: Color(0xFFE4BF81),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final cargo in view.storage.cargo)
                        SizedBox(
                          width: 62,
                          height: 56,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: ArenaCargoToken(
                              cargo: cargo,
                              highlight: _selection.contains(cargo.id),
                              drag: _drag,
                              onTap: () => _tapCargo(cargo.id),
                              onInvalid: () => _message(
                                p.t(
                                  view.consequence.enabled
                                      ? 'areaDropInvalid'
                                      : 'dragInvalid',
                                ),
                              ),
                              blocked: !view.storage.canRemove(cargo.id),
                            ),
                          ),
                        ),
                      for (
                        var i = 0;
                        i <
                            math.min(
                              8,
                              view.storage.capacity - view.storage.usedCapacity,
                            );
                        i++
                      )
                        Container(
                          width: 32,
                          height: 34,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          child: const CustomPaint(painter: HarborEmptySlot()),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
