import 'dart:async';
import 'dart:math' as math;

// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/harbor_drag_controller.dart';
import '../../application/harbor_selection_controller.dart';
import '../../application/harbor_session.dart';
import '../../application/tutorial_controller.dart';
import '../../development/arena_layout.dart';
import '../../development/cargo_balance_level.dart';
import '../../development/consequence_level.dart';
import '../../development/dense_arena_levels.dart';
import '../../development/future_move_level.dart';
import '../../development/linked_cargo_level.dart';
import '../../development/spatial_arena_levels.dart';
import '../../development/transformation_level.dart';
import '../app_scope.dart';
import '../widgets/contextual_tutorial_overlay.dart';
import '../widgets/harbor_commerce_art.dart';
import '../widgets/harbor_pause_art.dart';
import 'arena_camera_projection.dart';
import 'cargo_balance_widgets.dart';
import 'consequence_widgets.dart';
import 'dense_arena_canvas.dart';
import 'future_move_widgets.dart';
import 'gameplay_final_art.dart';
import 'gameplay_level_title.dart';
import 'gameplay_viewport_policy.dart';
import 'harbor_arena.dart' show cargoColor;
import 'harbor_cargo_draggable.dart';
import 'harbor_game_art.dart';
import 'harbor_scene_style.dart';
import 'legacy_harbor_prototype_screen.dart';
import 'manual_balance_picker.dart';
import 'pro04_arrival.dart';
import 'prototype_l10n.dart';
import 'quayside_cargo_art.dart';
import 'quayside_layout.dart';
import 'ship_manifest.dart';
import 'step01_information_depot.dart';
import 'transformation_widgets.dart';

class DenseHarborScreen extends StatefulWidget {
  const DenseHarborScreen({
    this.developmentTools = false,
    this.contextualTutorials = false,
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
  final bool contextualTutorials;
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
  ContextualTutorialController? _tutorial;
  late final AnimationController _animation;
  final _camera = TransformationController();
  final bool _isometric = false;
  ArenaCameraProjection get _projection => const ArenaCameraProjection();
  final _transferKeys = <EntityId, GlobalKey>{},
      _stationKeys = <EntityId, GlobalKey>{};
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

  late ArenaLayout _displayLayout;
  void _setLevel(DenseArenaLevel level) {
    _level = level;
    _displayLayout = level.layout.forQuay(level.configuration.arenaProfile);
    _viewport = Size.zero;
  }

  void _install(DenseArenaLevel level, [HarborSession? session]) {
    _clearFeedback();
    _stationKeys.clear();
    _transferKeys.clear();
    _setLevel(level);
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
    if (!identical(oldWidget.session, widget.session)) {
      _animation.stop();
      _animation.reset();
      _flight = null;
      _groupFlights = const [];
      _disposeSession();
      _install(
        widget.level ?? DenseArenaExamples.build(ArenaExample.medium),
        widget.session,
      );
      _syncTutorial();
    } else if (widget.level != null && !identical(widget.level, _level)) {
      _setLevel(widget.level!);
    }
    if (oldWidget.contextualTutorials != widget.contextualTutorials)
      _syncTutorial();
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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTutorial();
  }

  void _syncTutorial() {
    final app = context
        .dependOnInheritedWidgetOfExactType<AppScope>()
        ?.notifier;
    if (!widget.contextualTutorials || app?.journeyOwnerKey == null) {
      _tutorial?.removeListener(_changed);
      _tutorial?.dispose();
      _tutorial = null;
      return;
    }
    if (_tutorial?.session == _session && _tutorial?.validOwner == true) return;
    _tutorial?.removeListener(_changed);
    _tutorial?.dispose();
    _tutorial = ContextualTutorialController(
      app: app!,
      session: _session,
      selection: _selection,
    )..addListener(_changed);
  }

  void _finishArrival() {
    if (!mounted || !_showArrival) return;
    setState(() => _showArrival = false);
    _session.finishPresentationIntro();
  }

  void _disposeSession() {
    _tutorial?.removeListener(_changed);
    _tutorial?.dispose();
    _tutorial = null;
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

  Offset? _center(GlobalKey? key) {
    final box = key?.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize
        ? box.localToGlobal(box.size.center(Offset.zero))
        : null;
  }

  Offset? _cargoPoint(EntityId cargo) {
    final location = _session.state.transfer.locate(cargo);
    if (location?.kind == CargoLocationKind.activeWagon) {
      final p = _displayLayout.byId[cargo];
      final box = _world.currentContext?.findRenderObject();
      if (p != null && box is RenderBox)
        return box.localToGlobal(Offset(p.x + p.width / 2, p.y + p.height / 2));
    }
    if (location?.kind == CargoLocationKind.storage) return _center(_storage);
    if (location?.kind == CargoLocationKind.stationOutput)
      return _center(_stationKeys[location!.address.ownerId]);
    if (location?.kind == CargoLocationKind.transferPoint)
      return _center(_transferKeys[location!.address.ownerId]);
    final dock = _session.state.transfer.fleet.pointForShip(
      location?.address.ownerId ?? EntityId('none'),
    );
    return dock == null ? null : _center(_docks[dock.id]!);
  }

  Offset? _targetPoint(CargoDestination target) {
    if (target.kind == CargoDestinationKind.areaTransfer)
      return _center(_transferKeys[target.ownerId]);
    if (target.kind == CargoDestinationKind.transformation)
      return _center(_stationKeys[target.ownerId]);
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
            : result.transformationIssue != null
            ? transformationExplanation(
                p,
                TransformationOptions(
                  const [],
                  issues: [result.transformationIssue!],
                ),
              )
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
        final p = _displayLayout.byId[location.cargo.id];
        final world = _world.currentContext?.findRenderObject();
        if (p != null && world is RenderBox) {
          return world.localToGlobal(
            Offset(p.x + p.width / 2, p.y + p.height / 2),
          );
        }
      }
      if (location.kind == CargoLocationKind.transferPoint)
        return _center(_transferKeys[location.address.ownerId]);
      if (location.kind == CargoLocationKind.stationOutput)
        return _center(_stationKeys[location.address.ownerId]);
      if (location.kind == CargoLocationKind.storage) return _center(_storage);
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
    TransformCargo? command;
    try {
      command = await showTransformationDialog(
        context,
        owner,
        station,
        initialCargo: initialCargo,
        initialCargoIds: initialInputs,
      );
    } finally {
      _modalOpen = false;
      if (mounted) setState(() {});
    }
    if (command == null || !mounted || !identical(owner, _session)) return;
    final risk = const TransformationSafetyQueries().beforeTransformation(
      owner.state,
      command,
    );
    if (!await _approveTransformationRisk(risk) ||
        !mounted ||
        !identical(owner, _session))
      return;
    await _animate(owner.transform(command));
  }

  Future<bool> _approveTransformationRisk(
    TransformationSafetyWarning? risk,
  ) async {
    if (risk == null) return true;
    final owner = _session, before = _session.state;
    final tr = PrototypeL10n(context).tr;
    _modalOpen = true;
    bool? accepted;
    try {
      accepted = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          key: const ValueKey('transformation-source-warning'),
          backgroundColor: harborCream,
          surfaceTintColor: Colors.transparent,
          shape: harborDialogShape,
          scrollable: true,
          title: Text(
            tr
                ? 'Dönüşüm için ham yük gerekli'
                : 'Raw cargo is needed for transformation',
          ),
          content: Text(
            risk.endsRun
                ? (tr
                      ? 'Bu kayıtta depoya veya aktarıma taşınmış ham yük tarifte kullanılamıyor. İşlem seferi yenilgiyle bitirecek. Geri dönüp mevcut geri alma hakkını veya yeniden başlatmayı kullanabilirsin.'
                      : 'Raw cargo moved to storage or transfer cannot be used by the recipe in this save. This action will end the run in defeat. Go back to use an available Undo or restart.')
                : (tr
                      ? 'Bu ham yük burada dönüşümde kullanılamaz ve sahaya geri getirilemez. Mevcut gemiler de yükü kabul etmiyor. Taşımak gerekli dönüşümü erişilemez bırakabilir.'
                      : 'This raw cargo cannot be transformed here or returned to the yard. The available ships do not accept it either. Moving it may leave a required transformation unreachable.'),
          ),
          actions: [
            TextButton(
              key: const ValueKey('transformation-warning-cancel'),
              onPressed: () => Navigator.pop(c, false),
              child: Text(
                tr ? 'Geri dön' : 'Go back',
                style: const TextStyle(fontFamily: 'Roboto'),
              ),
            ),
            FilledButton(
              key: const ValueKey('transformation-warning-continue'),
              onPressed: () => Navigator.pop(c, true),
              child: Text(
                tr ? 'Yine de uygula' : 'Proceed anyway',
                style: const TextStyle(fontFamily: 'Roboto'),
              ),
            ),
          ],
        ),
      );
    } finally {
      _modalOpen = false;
      if (mounted) setState(() {});
    }
    return accepted == true &&
        mounted &&
        identical(owner, _session) &&
        owner.state.sessionId == before.sessionId &&
        owner.state.version == before.version &&
        owner.canInteract;
  }

  Future<bool> _approveRawMove(
    HarborSelection selection,
    CargoDestination target,
  ) {
    final risk = const TransformationSafetyQueries().beforeTransfer(
      _session.state,
      CargoTransferCommand(
        cargoId: selection.cargoId,
        source: selection.source,
        destination: target,
        areaId: selection.areaId,
        confirmStorage: true,
      ),
    );
    return _approveTransformationRisk(risk);
  }

  Future<void> _waitSafely(bool next) async {
    if (!_session.canInteract || _modalOpen) return;
    final owner = _session;
    final command = WaitFutureMove(
      sessionId: owner.state.sessionId,
      expectedVersion: owner.state.version,
      untilNext: next,
    );
    final risk = const TransformationSafetyQueries().beforeCommand(
      owner.state,
      command,
    );
    if (!await _approveTransformationRisk(risk) ||
        !mounted ||
        !identical(owner, _session))
      return;
    await _animate(owner.waitFutureMove(untilNext: next));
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
    if (!await _approveRawMove(ticket.selection, target)) {
      owner.cancelAll();
      return;
    }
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
        session: owner,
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
    if (location?.kind == CargoLocationKind.transferPoint &&
        !location!.isAccessible) {
      final p = PrototypeL10n(context);
      _message(
        p.tr ? 'Bu aktarım noktasında önce sıradaki yükü taşı.' : 'Move the next cargo in this transfer point’s release order first.',
      );
      return;
    }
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
      _message(
        PrototypeL10n(context).issue(_session.select(id)?.options.issue),
      );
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
    final resolved = _selection.resolvedDestination(target);
    if (resolved == null ||
        !await _approveRawMove(selected, resolved) ||
        !mounted ||
        !identical(_selection.selection, selected))
      return;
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

  Future<void> _manifest(GameShipView ship) async {
    if (!_session.canInteract || _drag.engaged || _modalOpen) return;
    _modalOpen = true;
    final owner = _session, version = _session.state.version;
    final area = owner.interactionAreaId;
    EntityId? id;
    try {
      id = await showShipManifest(context, owner, ship);
    } finally {
      if (mounted && identical(owner, _session))
        setState(() => _modalOpen = false);
    }
    if (!mounted ||
        id == null ||
        !identical(owner, _session) ||
        version != owner.state.version ||
        area != owner.interactionAreaId)
      return;
    final selected = owner.select(id);
    if (selected == null) return;
    if (selected.options.decision != CargoMoveDecision.retrieval) {
      _message(PrototypeL10n(context).issue(selected.options.issue));
      return;
    }
    final cargo = owner.state.transfer.locate(id)!.cargo;
    _selection.clear();
    await _animate(
      owner.move(selected, CargoDestination.storage(owner.view.storage.id)),
      cargo: cargo,
      from: _targetPoint(CargoDestination.ship(ship.id)),
      to: _targetPoint(CargoDestination.storage(owner.view.storage.id)),
    );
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
      _displayLayout.placements.any((p) => p.physicalFootprint != null);
  // Fixed legacy boards retain 44px cargo targets even with phone insets.
  // Physical production arenas keep their approved station sizing.
  bool get _compactFixedArena =>
      !_physicalArena &&
      !_session.state.transfer.hasCargoBalance &&
      _session.configuration.arenaProfile != null &&
      MediaQuery.sizeOf(context).width < 350 &&
      MediaQuery.sizeOf(context).height < 640;
  double get _arenaMaximumScale {
    if (!_physicalArena) return 2.5;
    final size = MediaQuery.sizeOf(context);
    // Ten-unit standard loads stay near 13.5% of a portrait phone's width.
    // Fit still zooms OUT to include dense yards; cargo proportions/polygons
    // and logical placements are not changed by this presentation cap.
    return size.shortestSide < 600 ? size.width * .0135 : 11;
  }

  void _frame({bool overview = false}) {
    if (_viewport.isEmpty) return;
    final bounds = consequenceArenaBounds(_session, _displayLayout);
    _camera.value = _projection.fit(
      bounds,
      _viewport,
      inset: _physicalArena ? (overview ? 32 : 20) : (overview ? 10 : 4),
      maximumScale: _arenaMaximumScale,
      centerVertically: _physicalArena,
    );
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
    final playerTitle = GameplayLevelTitle.parts(
      context,
      _session.state,
      fallback: widget.journeyTitle,
    );
    final assistance = const AssistanceQueries().snapshot(
      _session.state,
      areaId: _session.interactionAreaId,
    );
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final screenSize = MediaQuery.sizeOf(context);
    final compactViewport = GameplayViewportPolicy(MediaQuery.of(context))
        .compact;
    final shortPortrait =
        screenSize.height > screenSize.width && screenSize.height < 740;
    final sideDocks =
        screenSize.width >= 900 && screenSize.width > screenSize.height;
    final narrowYard =
        _session.configuration.arenaProfile?.narrow ??
        (_level.example == ArenaExample.hard &&
            _displayLayout.size.width / _displayLayout.size.height < .70);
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
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFF3171A5), Color(0xFF163C6B)],
                          ),
                        ),
                      ),
                    ),
                    QuaysideLayout(
                      sideDocks: sideDocks,
                      queue: _approvedQueue(p),
                      mechanics: QuaysideMechanics(
                        title: p.tr ? 'Aktif Mekanikler' : 'Active Mechanics',
                        labels: [
                          if (view.futureMove.enabled &&
                              (view.futureMove.pending.isNotEmpty ||
                                  view.futureMove.canWait))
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
                            key: const ValueKey('gameplay-undo-control'),
                            icon: Icons.undo_rounded,
                            count: '${view.undoRemaining}',
                            onPressed:
                                _session.canInteract &&
                                    view.canUndo &&
                                    !_drag.engaged
                                ? _undo
                                : null,
                          ),
                          for (final v in assistance)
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
                          if (!assistance.any(
                            (v) => v.kind == AssistanceKind.hint,
                          ))
                            QuaysideControl(
                              label: p.assistance(AssistanceKind.hint),
                              icon: Icons.lightbulb_outline,
                              count: '—',
                              onPressed: null,
                            ),
                          QuaysideControl(
                            label: p.t('chooseCargo'),
                            key: const ValueKey('gameplay-cargo-picker'),
                            icon: Icons.touch_app_outlined,
                            count: '',
                            onPressed: _session.canInteract ? _picker : null,
                          ),
                        ],
                      ),
                      children: [
                        GameplayHeader(
                          child: Container(
                            margin: EdgeInsets.fromLTRB(
                              shortPortrait ? 2 : 4,
                              0,
                              shortPortrait ? 2 : 4,
                              shortPortrait ? 1 : 3,
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: 2,
                              vertical: shortPortrait ? 0 : 2,
                            ),
                            child: LevelInformationC(
                              header: GameplayHeaderAD(
                                compact: compactViewport,
                                information: _compactHarborSummary(p),
                                badge: widget.developmentTools
                                    ? null
                                    : playerTitle.badge,
                                title: Text(
                                  widget.developmentTools
                                      ? '${widget.journeyTitle ?? (_session.configuration.transformation?.enabled == true
                                                ? p.t('transformationExample')
                                                : _session.state.transfer.hasCargoBalance
                                                ? p.t('balanceExample')
                                                : _session.configuration.linkedCargo?.enabled == true
                                                ? p.t('linkedExample')
                                                : view.consequence.enabled
                                                ? p.t('consequenceExample')
                                                : view.futureMove.enabled
                                                ? p.t('futureExample')
                                                : 'PRO-02 - ${p.t(_level.example.name)}')}'
                                      : playerTitle.name,
                                  key: const ValueKey('dense-level-status'),
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFFFFF0D2),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                    height: 1.15,
                                  ),
                                ),
                                actions: [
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
                                              .canCreateCheckpoint(
                                                _session.state,
                                              ),
                                          child: Text(p.t('journeyCheckpoint')),
                                        ),
                                        PopupMenuItem(
                                          value: 'restore',
                                          enabled:
                                              _session.state.checkpoint !=
                                                  null &&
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
                                      tooltip: p.assistance(
                                        AssistanceKind.hint,
                                      ),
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
                                            in const AssistanceQueries()
                                                .snapshot(
                                                  _session.state,
                                                  areaId: _session
                                                      .interactionAreaId,
                                                ))
                                          PopupMenuItem(
                                            key: ValueKey(
                                              'assist-${v.kind.name}',
                                            ),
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
                                              key: const ValueKey(
                                                'buy-paid-hint',
                                              ),
                                              onPressed: () async {
                                                Navigator.pop(context);
                                                final owner = _session;
                                                final success = await widget
                                                    .onPurchaseHint!();
                                                if (!mounted ||
                                                    !identical(
                                                      owner,
                                                      _session,
                                                    ) ||
                                                    !success)
                                                  return;
                                                final hint =
                                                    owner.state.runtime.hint;
                                                if (hint?.isCurrent(
                                                          owner.state,
                                                        ) ==
                                                        true &&
                                                    hint!.cargoId != null)
                                                  _selection.select(
                                                    hint.cargoId!,
                                                  );
                                              },
                                              child: Text(
                                                widget.purchaseHintLabel ?? '',
                                              ),
                                            ),
                                          ),
                                      ],
                                      onSelected: _useAssistance,
                                    ),
                                  IconButton(
                                    key: const ValueKey('dense-pause'),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints.tightFor(
                                      width: 44,
                                      height: 44,
                                    ),
                                    iconSize: 26,
                                    style: IconButton.styleFrom(
                                      backgroundColor: const Color(0xFFC5E4FF),
                                      foregroundColor: const Color(0xFF123C57),
                                      elevation: 3,
                                      shadowColor: const Color(0xFF426B9B),
                                      side: const BorderSide(
                                        color: Colors.white,
                                        width: 1.5,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      disabledBackgroundColor: const Color(
                                        0xFF456475,
                                      ),
                                      disabledForegroundColor: const Color(
                                        0xFFB9CACF,
                                      ),
                                    ),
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
                          ),
                        ),
                        if (view.consequence.enabled)
                          ConsequenceControls(
                            transferKey: (id) => _transferKeys.putIfAbsent(
                              id,
                              () => GlobalKey(),
                            ),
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
                        if (view.futureMove.enabled &&
                            (view.futureMove.pending.isNotEmpty ||
                                view.futureMove.canWait))
                          FutureMoveControls(
                            view: view.futureMove,
                            enabled: _session.canInteract && !_drag.engaged,
                            onWait: _waitSafely,
                            onCancel: (id) =>
                                _animate(_session.cancelFutureMove(id)),
                          ),
                        if ((view.movesRemaining != null &&
                                view.movesRemaining! <= 3) ||
                            (view.remainingMilliseconds != null &&
                                view.remainingMilliseconds! <= 30000))
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              [
                                if (view.movesRemaining != null &&
                                    view.movesRemaining! <= 3)
                                  p.tr
                                      ? 'Son ${view.movesRemaining} hamle'
                                      : '${view.movesRemaining} moves left',
                                if (view.remainingMilliseconds != null &&
                                    view.remainingMilliseconds! <= 30000)
                                  p.tr
                                      ? 'Kalan süre ${_timeLabel(view.remainingMilliseconds!)}'
                                      : 'Time left ${_timeLabel(view.remainingMilliseconds!)}',
                              ].join(' · '),
                              key: const ValueKey('critical-limit-warning'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFFFFE19A),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        SizedBox(
                          key: const ValueKey('gameplay-berths'),
                          height: sideDocks
                              ? null
                              : shortPortrait
                              ? (screenSize.height < 640 ? 88 : 100)
                              : screenSize.height < 640
                              ? 94
                              : screenSize.height < 740
                              ? 108
                              : scale > 1.6 &&
                                    _session.state.transfer.hasCargoBalance
                              ? 136
                              : screenSize.width > 900
                              ? 190
                              : screenSize.width < 600
                              ? 112
                              : 126,
                          child: DecoratedBox(
                            decoration: _physicalArena
                                ? BoxDecoration(
                                    image: const DecorationImage(
                                      image: AssetImage(
                                        'assets/art/gameplay_final/harbor.webp',
                                      ),
                                      fit: BoxFit.cover,
                                      alignment: Alignment.bottomCenter,
                                    ),
                                    gradient: const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Color(0x00125A76),
                                        Color(0x00249FA8),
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
                                : const BoxDecoration(
                                    image: DecorationImage(
                                      image: AssetImage(
                                        'assets/art/gameplay_final/harbor.webp',
                                      ),
                                      fit: BoxFit.cover,
                                      alignment: Alignment.bottomCenter,
                                    ),
                                  ),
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
                                _displayLayout,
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
                                    Positioned.fill(
                                      child: ValueListenableBuilder<Matrix4>(
                                        valueListenable: _camera,
                                        builder: (context, matrix, _) =>
                                            GameplayArenaStage(
                                              camera: _physicalArena
                                                  ? matrix
                                                  : null,
                                              child: const SizedBox.expand(),
                                            ),
                                      ),
                                    ),
                                    if (_physicalArena)
                                      const Positioned.fill(
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: [
                                                Color(0x0017677A),
                                                Color(0x000F485C),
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
                                                  groundBounds: arena,
                                                  session: _session,
                                                  layout: _displayLayout,
                                                  drag: _drag,
                                                  worldKey: _world,
                                                  isometric: _isometric,
                                                  labelAngle: _projection.angle,
                                                  selectedCargoIds: {
                                                    for (final p
                                                        in _displayLayout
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
                                    if (view.consequence.heldCargo.isNotEmpty)
                                      Positioned(
                                        left: 6,
                                        right: 64,
                                        bottom: 6,
                                        height: math.min(
                                          68.0,
                                          math.max(1.0, fittedHeight - 12),
                                        ),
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
                            key: _stationKeys.putIfAbsent(
                              station.id,
                              () => GlobalKey(),
                            ),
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
                          height: 56,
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
                            const Interval(0, .56).transform(_animation.value),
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
                              child: Transform.scale(
                                scale: 1 - .72 * t,
                                child: Opacity(
                                  opacity:
                                      1 - const Interval(.83, 1).transform(t),
                                  child: DenseCargoVisual(cargo: flight.cargo),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    if (_flight case final _Flight flight)
                      AnimatedBuilder(
                        animation: _animation,
                        builder: (context, _) {
                          final t = Curves.easeInOutCubic.transform(
                                const Interval(
                                  0,
                                  .56,
                                ).transform(_animation.value),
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
                              child: Transform.scale(
                                scale: 1 - .72 * t,
                                child: Opacity(
                                  opacity:
                                      1 - const Interval(.83, 1).transform(t),
                                  child: DenseCargoVisual(cargo: flight.cargo),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    _gameplayFeedback(),
                    if (_tutorial != null &&
                        routeCurrent &&
                        !_showArrival &&
                        !_pauseDialogOpen &&
                        !_modalOpen &&
                        !_drag.engaged &&
                        _session.canInteract &&
                        !report.isTerminal)
                      Positioned.fill(
                        child: ContextualTutorialOverlay(
                          controller: _tutorial!,
                          rootKey: _root,
                          layout: _displayLayout,
                          geometry: _camera,
                        ),
                      ),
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
                                              p.outcomeReason(report.reason),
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
      if (_session.configuration.moveLimit != null)
        '${p.tr ? 'Hamle sınırı' : 'Move limit'}: ${_session.configuration.moveLimit}',
      if (_session.configuration.timePolicy?.limitMilliseconds != null)
        '${p.tr ? 'Süre sınırı' : 'Time limit'}: ${_timeLabel(_session.configuration.timePolicy!.limitMilliseconds!)}',
      if (_session.view.movesRemaining != null)
        '${p.tr ? 'Kalan hamle' : 'Moves remaining'}: ${_session.view.movesRemaining}',
      if (_session.view.remainingMilliseconds != null)
        '${p.tr ? 'Kalan süre' : 'Time remaining'}: ${_timeLabel(_session.view.remainingMilliseconds!)}',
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
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        backgroundColor: Colors.transparent,
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      iconSize: 20,
      icon: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF255578), Color(0xFF102F4B)],
          ),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF9CB8CC), width: 1.3),
        ),
        child: const Icon(
          Icons.info_outline_rounded,
          color: Colors.white,
          size: 20,
        ),
      ),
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
                              color: gameplayCargoColor(
                                visibleColor,
                                cargoColor(visibleColor),
                              ),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Icon(
                              freightMark(
                                gameplayCargoColor(
                                  visibleColor,
                                  cargoColor(visibleColor),
                                ),
                              ),
                              size: 11,
                              color: Colors.white,
                            ),
                          ),
                        const SizedBox(width: 4),
                        if (ship?.departureBlockedByBalance == true)
                          Icon(
                            Icons.balance_rounded,
                            key: ValueKey(
                              'ship-needs-balance-${ship!.id.value}',
                            ),
                            color: const Color(0xFFAD611B),
                            size: 15,
                          )
                        else if (accepts)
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
                          )
                        else if (ship != null &&
                            ship.usedCapacity == ship.totalCapacity)
                          const Icon(
                            Icons.inventory_2_rounded,
                            color: harborInk,
                            size: 13,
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
                                  arrival
                                      ? -(1 -
                                                const Interval(
                                                  .68,
                                                  1,
                                                  curve: Curves.easeOut,
                                                ).transform(_animation.value)) *
                                            320
                                      : 0,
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
                                    offset: Offset(
                                      // Cast off slowly while the last load is in
                                      // flight, then clear the berth at speed.
                                      7 *
                                              const Interval(
                                                0,
                                                .54,
                                              ).transform(_animation.value) +
                                          293 *
                                              const Interval(
                                                .54,
                                                .92,
                                                curve: Curves.easeIn,
                                              ).transform(_animation.value),
                                      0,
                                    ),
                                    child: Opacity(
                                      opacity:
                                          1 -
                                          const Interval(
                                            .68,
                                            .92,
                                          ).transform(_animation.value),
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
    final button = IconButton(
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
    return _compactFixedArena
        ? SizedBox(width: 44, height: 44, child: button)
        : button;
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
          margin: EdgeInsets.fromLTRB(6, 0, 6, _compactFixedArena ? 0 : 3),
          padding: EdgeInsets.symmetric(
            horizontal: 6,
            vertical: _compactFixedArena ? 0 : 3,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: accepts
                  ? const [Color(0xFFFFEFBC), Color(0xFFD8E8FF)]
                  : const [Color(0xFFFFFFFA), Color(0xFFDEE6F4)],
            ),
            boxShadow: const [
              BoxShadow(color: Color(0x551B3948), offset: Offset(0, 2)),
            ],
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: accepts ? harborGold : const Color(0xFFA8BCD9),
              width: _compactFixedArena ? 1 : 2,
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
                  height: _compactFixedArena ? 44 : null,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          height: 32,
                          width: 48,
                          child: Image(
                            image: AssetImage(
                              'assets/art/gameplay_final/depot-v2.webp',
                            ),
                            fit: BoxFit.contain,
                          ),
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
                            color: Color(0xFF123C57),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${view.storage.usedCapacity}/${view.storage.capacity}',
                          style: const TextStyle(
                            color: Color(0xFF123C57),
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
                          width: 60,
                          height: 44,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: DepotSlotB(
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
                        ),
                      for (
                        var i = 0;
                        i < view.storage.capacity - view.storage.usedCapacity;
                        i++
                      )
                        const DepotSlotB(),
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
