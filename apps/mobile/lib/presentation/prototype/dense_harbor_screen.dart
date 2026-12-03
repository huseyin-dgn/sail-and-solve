import 'dart:math' as math;

// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/harbor_drag_controller.dart';
import '../../application/harbor_session.dart';
import '../../development/cargo_balance_level.dart';
import '../../development/consequence_level.dart';
import '../../development/dense_arena_levels.dart';
import '../../development/future_move_level.dart';
import '../../development/linked_cargo_level.dart';
import '../../development/transformation_level.dart';
import 'cargo_balance_widgets.dart';
import 'consequence_widgets.dart';
import 'dense_arena_canvas.dart';
import 'future_move_widgets.dart';
import 'harbor_arena.dart' show cargoColor;
import 'harbor_cargo_draggable.dart';
import 'harbor_game_art.dart';
import 'legacy_harbor_prototype_screen.dart';
import 'linked_cargo_widgets.dart';
import 'prototype_l10n.dart';
import 'transformation_widgets.dart';

class DenseHarborScreen extends StatefulWidget {
  const DenseHarborScreen({
    this.session,
    this.level,
    this.journeyTitle,
    this.onJourneyRestart,
    this.onJourneyExit,
    this.journeyResult,
    super.key,
  });
  final HarborSession? session;
  final DenseArenaLevel? level;
  final String? journeyTitle;
  final VoidCallback? onJourneyRestart, onJourneyExit;
  final Widget? journeyResult;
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
  late final AnimationController _animation;
  final _camera = TransformationController();
  final _root = GlobalKey(), _world = GlobalKey(), _storage = GlobalKey();
  final _docks = <EntityId, GlobalKey>{};
  bool _owns = true;
  Size _viewport = Size.zero;
  _Flight? _flight;
  List<_Flight> _groupFlights = const [];
  EntityId? _selectedGroupId;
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
    _level = level;
    _owns = session == null;
    _session = session ?? HarborSession(configuration: level.configuration);
    if (_session.configuration.id != level.configuration.id)
      throw ArgumentError('Arena configuration mismatch');
    _drag = HarborDragController(_session);
    _drag.addListener(_changed);
    _session.addListener(_changed);
    for (final dock in _session.view.loadingPoints) {
      _docks.putIfAbsent(dock.id, () => GlobalKey());
    }
    _viewport = Size.zero;
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _disposeSession() {
    _drag.removeListener(_changed);
    _session.removeListener(_changed);
    _drag.dispose();
    if (_owns) _session.dispose();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposeSession();
    _animation.dispose();
    _camera.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed || !mounted) return;
    _drag.cancelAll();
    _animation.stop();
    _flight = null;
    _groupFlights = const [];
    _selectedGroupId = null;
    if (_session.transition case final HarborTransition t)
      _session.finishAnimation(t.serial);
    _session.pause();
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
      );
  }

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
    if (target.kind == CargoDestinationKind.storage) return _center(_storage);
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
    final scheduled = result.events.any(
      (e) =>
          e.kind == GameEventKind.futureMoveScheduled && e.ownerId == cargo?.id,
    );
    if (!scheduled &&
        cargo != null &&
        from != null &&
        to != null &&
        root is RenderBox) {
      setState(
        () => _flight = _Flight(
          cargo,
          root.globalToLocal(from),
          root.globalToLocal(to),
        ),
      );
    }
    final groupFlights = <_Flight>[];
    if (root is RenderBox) {
      for (final transfer in result.transfers.where((t) => t.groupId != null)) {
        for (final source in transfer.groupSources) {
          final placement = _level.layout.byId[source.cargo.id];
          final world = _world.currentContext?.findRenderObject();
          final destination = transfer.groupDestinations
              .where((d) => d.cargo.id == source.cargo.id)
              .first;
          final point =
              result.state.transfer.fleet
                  .pointForShip(destination.address.ownerId)
                  ?.id ??
              result.transfers
                  .expand((t) => t.shipFlow?.departures ?? <ShipDeparture>[])
                  .where(
                    (d) =>
                        d.ship.loadedCargo.any((c) => c.id == source.cargo.id),
                  )
                  .firstOrNull
                  ?.pointId;
          final to = point == null ? null : _center(_docks[point]!);
          if (placement != null && world is RenderBox && to != null) {
            final from = world.localToGlobal(
              Offset(
                placement.x + placement.width / 2,
                placement.y + placement.height / 2,
              ),
            );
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
    final owner = _session;
    final command = await showTransformationDialog(
      context,
      owner,
      station,
      initialCargo: initialCargo,
    );
    if (command == null || !mounted || !identical(owner, _session)) return;
    await _animate(owner.transform(command));
  }

  Future<void> _drop(HarborDragPayload payload, CargoDestination target) async {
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
    final pending = owner.prepare(ticket, target);
    if (pending == null) return;
    LinkedCargoDistribution? distribution;
    if (pending.groupDistributions.isNotEmpty) {
      distribution = pending.groupDistributions.length == 1
          ? pending.groupDistributions.single
          : await chooseLinkedDistribution(
              context,
              options: ticket.selection.linkedGroup!,
              distributions: pending.groupDistributions,
              docks: _session.view.loadingPoints,
            );
      if (!mounted || !identical(owner, _drag)) return;
      if (distribution == null) {
        owner.cancelAll();
        return;
      }
    }
    var confirmed = false;
    if (pending.requiresConfirmation) confirmed = await _confirmStorage();
    if (!mounted || !identical(owner, _drag)) return;
    final result = owner.commit(
      pending,
      confirmed: confirmed,
      distribution: distribution,
    );
    if (result == null) {
      if (confirmed) _message(PrototypeL10n(context).t('stale'));
      return;
    }
    await _animate(result);
  }

  Future<bool> _confirmStorage() async {
    final p = PrototypeL10n(context);
    return await showDialog<bool>(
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
  }

  Future<void> _tapCargo(EntityId id) async {
    if (_session.canInteract && _drag.canTransformCargo(id)) {
      final choice = _drag.transformationOptions.choices.firstWhere(
        (c) => c.sources.containsKey(id),
      );
      await _openTransformation(
        _session.view.stations.firstWhere((s) => s.id == choice.stationId),
        initialCargo: id,
      );
      return;
    }

    if (_drag.engaged) return;
    final owner = _session, selected = _session.select(id);
    if (selected == null) return;
    final p = PrototypeL10n(context);
    if (selected.linkedGroup != null) {
      final linked = selected.linkedGroup!;
      if (!linked.canMove) {
        _message(
          p.t(
            linked.decision == LinkedCargoDecision.pending
                ? 'futurePending'
                : 'linkedBlocked',
          ),
        );
        return;
      }
      setState(() => _selectedGroupId = linked.group!.id);
      try {
        final distribution = linked.decision == LinkedCargoDecision.automatic
            ? linked.distributions.single
            : await chooseLinkedDistribution(
                context,
                options: linked,
                distributions: linked.distributions,
                docks: owner.view.loadingPoints,
              );
        if (!mounted ||
            !identical(owner, _session) ||
            !owner.isCurrent(selected) ||
            distribution == null)
          return;
        await _animate(owner.moveGroup(selected, distribution));
      } finally {
        if (mounted && identical(owner, _session))
          setState(() => _selectedGroupId = null);
      }
      return;
    }
    if (selected.options.areaTargets.isNotEmpty) {
      final action = await showDialog<Object>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(p.t('choose')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final target in selected.options.areaTargets)
                OutlinedButton(
                  key: ValueKey(
                    'area-target-${target.pointId.value}-${target.targetAreaId.value}-${target.shipId?.value ?? 'hold'}',
                  ),
                  onPressed: () => Navigator.pop(context, target.destination),
                  child: Text(
                    '${p.t('transfer')} → ${target.targetAreaId.value}${target.shipId == null ? '' : ' / ${target.shipId!.value}'}',
                  ),
                ),
              if (selected.options.decision != CargoMoveDecision.noOption &&
                  selected.options.decision != CargoMoveDecision.invalid &&
                  selected.options.decision != CargoMoveDecision.incomplete)
                OutlinedButton(
                  onPressed: () => Navigator.pop(context, 'normal'),
                  child: Text(p.t('normalMove')),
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
      if (!mounted || !identical(owner, _session) || !owner.isCurrent(selected))
        return;
      if (action is CargoDestination) {
        await _animate(owner.move(selected, action));
        return;
      }
      if (action != 'normal') return;
    }
    CargoDestination? target;
    var confirmed = false;
    final targetLabels = {
      for (final target in selected.options.targets)
        target.shipId: _shipLabel(
          owner.view.activeShips.firstWhere((s) => s.id == target.shipId),
          p,
        ),
    };
    switch (selected.options.decision) {
      case CargoMoveDecision.automaticShip:
        target = CargoDestination.ship(
          selected.options.automaticTarget!.shipId,
        );
      case CargoMoveDecision.shipChoice:
        final ship = await showDialog<EntityId>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: harborCream,
            surfaceTintColor: Colors.transparent,
            shape: harborDialogShape,
            scrollable: true,
            title: Text(p.t('choose')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final t in selected.options.targets)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      key: ValueKey('dense-target-${t.shipId.value}'),
                      onPressed: () => Navigator.pop(context, t.shipId),
                      child: Text(targetLabels[t.shipId]!),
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
        if (ship != null) target = CargoDestination.ship(ship);
      case CargoMoveDecision.storageConfirmation:
        confirmed = await _confirmStorage();
        if (confirmed) target = CargoDestination.storage(owner.view.storage.id);
      case CargoMoveDecision.retrieval:
        target = CargoDestination.storage(owner.view.storage.id);
      case CargoMoveDecision.noOption ||
          CargoMoveDecision.incomplete ||
          CargoMoveDecision.invalid:
        _message(p.issue(selected.options.issue));
    }
    if (!mounted || target == null) return;
    if (!identical(owner, _session) || !owner.isCurrent(selected)) {
      _message(p.t('stale'));
      return;
    }
    final from = _cargoPoint(id),
        to = _targetPoint(target),
        cargo = owner.state.transfer.locate(id)!.cargo;
    await _animate(
      owner.move(selected, target, confirmStorage: confirmed),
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
    if (!_session.canInteract || _drag.engaged) return;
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
    if (mounted &&
        id != null &&
        identical(owner, _session) &&
        version == owner.state.version)
      await _tapCargo(id);
  }

  Future<void> _picker() async {
    if (!_session.canInteract || _drag.engaged) return;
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
    if (mounted &&
        id != null &&
        identical(owner, _session) &&
        version == owner.state.version)
      await _tapCargo(id);
  }

  Future<void> _undo() async {
    if (_drag.engaged) return;
    final id = _session.state.history?.result?.cargoId;
    final from = id == null ? null : _cargoPoint(id),
        cargo = id == null ? null : _session.state.transfer.locate(id)?.cargo;
    final r = _session.undo();
    final to = id == null ? null : _cargoPoint(id);
    await _animate(r, cargo: cargo, from: from, to: to);
  }

  void _matrix(double scale, double x, double y) {
    _camera.value = Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(x, y, 0);
  }

  void _frame({bool overview = false}) {
    if (_viewport.isEmpty) return;
    final bounds = consequenceArenaBounds(_session, _level.layout);
    final fit = math.min(
      _viewport.width / bounds.width,
      _viewport.height / bounds.height,
    );
    final scale = (overview ? fit : math.max(.55, fit)).clamp(.25, 2.5);
    _matrix(
      scale,
      (_viewport.width - bounds.width * scale) / 2 - bounds.left * scale,
      (_viewport.height - bounds.height * scale) / 2 - bounds.top * scale,
    );
  }

  void _zoom(double factor) {
    final old = _camera.value.getMaxScaleOnAxis(),
        next = (old * factor).clamp(.25, 2.5);
    final x = (_viewport.width / 2 - _camera.value.storage[12]) / old,
        y = (_viewport.height / 2 - _camera.value.storage[13]) / old;
    _matrix(
      next,
      _viewport.width / 2 - x * next,
      _viewport.height / 2 - y * next,
    );
  }

  void _restart() {
    _drag.cancelAll();
    _animation.stop();
    _flight = null;
    _groupFlights = const [];
    _selectedGroupId = null;
    if (widget.onJourneyRestart != null) {
      widget.onJourneyRestart!();
      return;
    }
    _session.restart();
    _frame();
  }

  void _replace(ArenaExample example) {
    _animation.stop();
    _flight = null;
    _groupFlights = const [];
    _selectedGroupId = null;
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

  Future<void> _pause() async {
    if (_session.busy) return;
    _drag.cancelAll();
    if (_session.state.status == GameSessionStatus.active) _session.pause();
    final p = PrototypeL10n(context), owner = _session;
    final action = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: harborCream,
        surfaceTintColor: Colors.transparent,
        shape: harborDialogShape,
        scrollable: true,
        title: Text(p.t('paused')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(p.t('helpDrag')),
            const SizedBox(height: 12),
            Text(
              '${p.t('depot')}: ${owner.view.storage.usedCapacity}/${owner.view.storage.capacity}',
            ),
            if (widget.journeyTitle == null) ...[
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
                        combined ? 'transformation-combined' : 'transformation',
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
                        combined ? 'level-balance-combined' : 'level-balance',
                      ),
                      onPressed: () => Navigator.pop(
                        context,
                        combined ? 'balance-combined' : 'balance',
                      ),
                      child: Text(
                        p.t(combined ? 'balanceCombined' : 'balanceExample'),
                      ),
                    ),
                  OutlinedButton(
                    key: const ValueKey('level-linked'),
                    onPressed: () => Navigator.pop(context, 'linked'),
                    child: Text(p.t('linkedExample')),
                  ),
                  OutlinedButton(
                    key: const ValueKey('level-consequence'),
                    onPressed: () => Navigator.pop(context, 'consequence'),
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
                      onPressed: () => Navigator.pop(context, example.name),
                      child: Text(p.t(example.name)),
                    ),
                ],
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, 'classic'),
                child: Text(p.t('classic')),
              ),
            ],
            Text(
              '${p.t('queue')}: ${owner.view.nextShips.map((s) => s.targetUnits).join(' / ')}',
            ),
            if (widget.journeyTitle != null)
              TextButton(
                onPressed: () => Navigator.pop(context, 'journey-settings'),
                child: Text(p.t('journeySettings')),
              ),
            if (!owner.outcome.isTerminal)
              FilledButton(
                key: const ValueKey('dense-resume'),
                onPressed: () => Navigator.pop(context, 'resume'),
                child: Text(p.t('resume')),
              ),
            OutlinedButton(
              key: const ValueKey('dense-restart'),
              onPressed: () => Navigator.pop(context, 'restart'),
              child: Text(p.t('restart')),
            ),
            TextButton(
              key: const ValueKey('dense-menu'),
              onPressed: () => Navigator.pop(context, 'menu'),
              child: Text(
                p.t(widget.journeyTitle == null ? 'menu' : 'journeyLevels'),
              ),
            ),
          ],
        ),
      ),
    );
    if (!mounted || !identical(owner, _session)) return;
    if (action == 'journey-settings') {
      await Navigator.pushNamed(context, '/settings');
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
    if (action == 'transformation' || action == 'transformation-combined') {
      _animation.stop();
      _flight = null;
      _groupFlights = const [];
      _selectedGroupId = null;
      _disposeSession();
      _install(
        TransformationDevelopmentLevel.build(
          combined: action == 'transformation-combined',
        ),
      );
      setState(() {});
      return;
    }
    if (action == 'balance' || action == 'balance-combined') {
      _animation.stop();
      _flight = null;
      _groupFlights = const [];
      _selectedGroupId = null;
      _disposeSession();
      _install(
        CargoBalanceDevelopmentLevel.build(
          combined: action == 'balance-combined',
        ),
      );
      setState(() {});
      return;
    }
    if (action == 'linked') {
      _animation.stop();
      _flight = null;
      _groupFlights = const [];
      _selectedGroupId = null;
      _disposeSession();
      _install(LinkedCargoDevelopmentLevel.build());
      setState(() {});
      return;
    }
    if (action == 'consequence') {
      _animation.stop();
      _flight = null;
      _groupFlights = const [];
      _selectedGroupId = null;
      _disposeSession();
      _install(ConsequenceDevelopmentLevel.build());
      setState(() {});
      return;
    }
    if (action == 'future') {
      _animation.stop();
      _flight = null;
      _groupFlights = const [];
      _selectedGroupId = null;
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

  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context),
        view = _session.view,
        report = _session.outcome;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return PopScope(
      canPop: !_session.busy,
      child: Scaffold(
        backgroundColor: harborInk,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SizedBox(
              width: double.infinity,
              child: SafeArea(
                child: Stack(
                  key: _root,
                  children: [
                    const Positioned.fill(child: HarborWater()),
                    Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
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
                                          : 'PRO-02 - ${p.t(_level.example.name)}')}\n${view.movesRemaining ?? '∞'}  |  ${report.completedGoalCount}/${report.initialCargoCount}${view.remainingMilliseconds == null ? "" : "  |  ${p.t('journeyTime')}: ${(view.remainingMilliseconds! / 1000).ceil()}"}',
                                  key: const ValueKey('dense-level-status'),
                                  style: const TextStyle(
                                    color: Color(0xFFFFE1A3),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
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
                              IconButton(
                                key: const ValueKey('dense-undo'),
                                style: IconButton.styleFrom(
                                  disabledBackgroundColor: const Color(
                                    0xFF275C70,
                                  ),
                                  disabledForegroundColor: const Color(
                                    0xFFC8E4E8,
                                  ),
                                ),
                                tooltip:
                                    '${p.t('undo')} (${view.undoRemaining})',
                                onPressed:
                                    _session.canInteract &&
                                        view.canUndo &&
                                        !_drag.engaged
                                    ? _undo
                                    : null,
                                icon: Badge(
                                  label: Text('${view.undoRemaining}'),
                                  child: const Icon(Icons.undo_rounded),
                                ),
                              ),
                              IconButton(
                                key: const ValueKey('dense-pause'),
                                tooltip: p.t('pause'),
                                onPressed: _session.busy ? null : _pause,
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
                            onArea: (id) {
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
                          height:
                              view.consequence.enabled &&
                                  MediaQuery.sizeOf(context).height < 600
                              ? (view.activeShips.any((s) => s.balance != null)
                                    ? 96
                                    : 80)
                              : scale > 1.6
                              ? 130
                              : 112,
                          child: Row(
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
                        Expanded(
                          child: Stack(
                            children: [
                              const Positioned.fill(child: HarborWater()),
                              const Positioned(
                                left: 6,
                                bottom: 8,
                                width: 64,
                                height: 80,
                                child: IgnorePointer(child: HarborArt('crane')),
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
                                      child: InteractiveViewer(
                                        key: const ValueKey('arena-camera'),
                                        transformationController: _camera,
                                        constrained: false,
                                        minScale: .25,
                                        maxScale: 2.5,
                                        panEnabled: !_drag.engaged,
                                        scaleEnabled: !_drag.engaged,
                                        boundaryMargin: const EdgeInsets.all(
                                          100,
                                        ),
                                        child: AnimatedBuilder(
                                          animation: _animation,
                                          builder: (context, _) =>
                                              DenseArenaCanvas(
                                                session: _session,
                                                layout: _level.layout,
                                                drag: _drag,
                                                worldKey: _world,
                                                selectedGroupId:
                                                    _selectedGroupId ??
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
                                                    ? _animation.value
                                                    : 1,
                                              ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              Positioned(
                                right: 6,
                                bottom: 6,
                                child: Flex(
                                  direction:
                                      MediaQuery.sizeOf(context).height < 600
                                      ? Axis.horizontal
                                      : Axis.vertical,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      key: const ValueKey('zoom-in'),
                                      tooltip: p.t('zoomIn'),
                                      onPressed: () => _zoom(1.3),
                                      icon: const Icon(Icons.add),
                                    ),
                                    IconButton(
                                      key: const ValueKey('zoom-fit'),
                                      tooltip: p.t('overview'),
                                      onPressed: () => _frame(overview: true),
                                      icon: const Icon(
                                        Icons.fit_screen_rounded,
                                      ),
                                    ),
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
                                left: 6,
                                top: 6,
                                child: IconButton(
                                  key: const ValueKey('cargo-picker'),
                                  tooltip: p.t('chooseCargo'),
                                  onPressed: _picker,
                                  icon: const Icon(Icons.touch_app_outlined),
                                ),
                              ),
                              if (view.consequence.heldCargo.isNotEmpty)
                                Positioned(
                                  left: 6,
                                  right: 64,
                                  bottom: 6,
                                  height: 52,
                                  child: ConsequenceHoldingStrip(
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
                                    borderRadius: BorderRadius.circular(10),
                                    child: InkWell(
                                      onTap: view.canUndo ? _undo : null,
                                      child: Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: Text(
                                          p.t('recovery'),
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              if (report.isTerminal ||
                                  view.status == GameSessionStatus.paused)
                                Positioned.fill(
                                  child: ColoredBox(
                                    color: const Color(0x99123D55),
                                    child: Center(
                                      child: SingleChildScrollView(
                                        padding: const EdgeInsets.all(16),
                                        child: Card(
                                          color: harborCream,
                                          surfaceTintColor: Colors.transparent,
                                          shape: harborDialogShape,
                                          elevation: 8,
                                          child: Padding(
                                            padding: const EdgeInsets.all(16),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                SizedBox(
                                                  height: 52,
                                                  width: 72,
                                                  child: HarborArt(
                                                    report.kind ==
                                                            GameOutcomeKind.won
                                                        ? 'anchor_sign'
                                                        : report.isTerminal
                                                        ? 'lifebuoy'
                                                        : 'anchor_flag',
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  p.t(
                                                    report.isTerminal
                                                        ? (report.kind ==
                                                                  GameOutcomeKind
                                                                      .won
                                                              ? 'won'
                                                              : 'lost')
                                                        : 'paused',
                                                  ),
                                                  key: const ValueKey(
                                                    'dense-result',
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 22,
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                ),
                                                if (report.isTerminal)
                                                  Text(
                                                    '${report.completedGoalCount}/${report.initialCargoCount} - ${p.t('used')}: ${report.movesUsed} - ${p.t('departed')}: ${report.departedShipCount}',
                                                  ),
                                                if (widget.journeyResult !=
                                                        null &&
                                                    report.isTerminal)
                                                  widget.journeyResult!,
                                                if (report.kind ==
                                                    GameOutcomeKind.lost)
                                                  Text(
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
                                                  ),
                                                if (!report.isTerminal)
                                                  FilledButton(
                                                    onPressed: () =>
                                                        _session.resume(),
                                                    child: Text(p.t('resume')),
                                                  ),
                                                OutlinedButton(
                                                  onPressed: _restart,
                                                  child: Text(p.t('restart')),
                                                ),
                                                TextButton(
                                                  onPressed: _menu,
                                                  child: Text(
                                                    p.t(
                                                      widget.journeyTitle ==
                                                              null
                                                          ? 'menu'
                                                          : 'journeyLevels',
                                                    ),
                                                  ),
                                                ),
                                              ],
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
                        for (final station in view.stations)
                          TransformationStationPanel(
                            session: _session,
                            drag: _drag,
                            station: station,
                            progress: _animation,
                            onOpen: () => _openTransformation(station),
                            onDrop: _drop,
                            onCargo: _tapCargo,
                          ),
                        SizedBox(
                          height:
                              view.consequence.enabled &&
                                  MediaQuery.sizeOf(context).height < 600
                              ? 60
                              : scale > 1.6
                              ? 96
                              : 82,
                          child: _storageArea(p),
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
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dock(GameDockView dock, int index, PrototypeL10n p) {
    final ship = dock.ship,
        target = ship == null ? null : CargoDestination.ship(ship.id);
    final selectedGroup = _selectedGroupId == null
        ? null
        : HarborSession.queries.linkedGroup(
            _session.state,
            _selectedGroupId!,
            areaId: _session.interactionAreaId,
          );
    final accepts =
        target != null &&
        (_drag.accepts(_drag.active, target) ||
            (selectedGroup?.canMove == true &&
                selectedGroup!.distributions.any(
                  (d) => d.assignments.values.contains(ship!.id),
                )));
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
        margin: const EdgeInsets.fromLTRB(3, 0, 3, 5),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: accepts ? const Color(0x6684E5B5) : const Color(0x19003463),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: accepts ? harborGold : Colors.transparent,
            width: accepts ? 3 : 1,
          ),
          boxShadow: accepts
              ? const [BoxShadow(color: Color(0x88FFE260), blurRadius: 8)]
              : const [],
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
            onTap: ship == null || !dock.reachable
                ? null
                : () => _manifest(ship),
            child: Column(
              children: [
                Text(
                  '${String.fromCharCode(65 + index)} - ${ship == null ? '—' : p.color(visibleColor)}',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    height: ship?.balance == null ? null : 1.1,
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Expanded(
                  child: AnimatedBuilder(
                    animation: _animation,
                    builder: (context, _) => ClipRect(
                      child: Stack(
                        children: [
                          const Align(
                            alignment: Alignment.bottomCenter,
                            child: SizedBox(
                              height: 23,
                              width: 120,
                              child: IgnorePointer(
                                child: HarborArt('pier_long', fit: BoxFit.fill),
                              ),
                            ),
                          ),
                          Align(
                            child: Transform.translate(
                              offset: Offset(
                                arrival ? -(1 - _animation.value) * 100 : 0,
                                0,
                              ),
                              child: SizedBox(
                                width: 144,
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
                                        ),
                                      ),
                              ),
                            ),
                          ),
                          if (departed)
                            Positioned.fill(
                              child: Align(
                                child: Transform.translate(
                                  offset: Offset(_animation.value * 190, 0),
                                  child: Opacity(
                                    opacity: 1 - _animation.value,
                                    child: SizedBox(
                                      width: 144,
                                      child: HarborShipArt(
                                        cargo: departingCargo,
                                        acceptanceColor: departingCargo
                                            .firstOrNull
                                            ?.properties
                                            .colorId,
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
                    preview: _drag.balancePreviews[ship.id],
                    reservation: _drag.previewIsReservation,
                  ),
                Text(
                  ship == null
                      ? p.t('emptyDock')
                      : '${ship.usedCapacity}/${ship.totalCapacity}${ship.reservedCapacity > 0 ? ' (+${ship.reservedCapacity})' : ''}',
                  semanticsLabel: ship == null
                      ? null
                      : '${ship.usedCapacity}/${ship.totalCapacity}; ${p.t('futureReserved')}: ${ship.reservedCapacity}; ${p.t('weight')}: ${ship.reservedWeight}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    height: ship?.balance == null ? null : 1.1,
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Opacity(opacity: dock.reachable ? 1 : .35, child: dockVisual);
  }

  Widget _storageArea(PrototypeL10n p) {
    final view = _session.view,
        target = CargoDestination.storage(view.storage.id),
        accepts = _drag.accepts(
          _drag.active,
          CargoDestination.storage(view.storage.id),
        );
    return DragTarget<HarborDragPayload>(
      onWillAcceptWithDetails: (d) => _drag.accepts(d.data.ticket, target),
      onAcceptWithDetails: (d) => _drop(d.data, target),
      builder: (context, candidates, rejected) => Container(
        key: _storage,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: accepts
                ? const [Color(0xFFFFE98A), Color(0xFFFFC74D)]
                : const [Color(0xFFFFF1CF), Color(0xFFE8C18B)],
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          border: Border.all(
            color: accepts ? harborGold : const Color(0xFFD3A667),
            width: 2,
          ),
        ),
        child: Row(
          key: const ValueKey('dense-storage'),
          children: [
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
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${view.storage.usedCapacity}/${view.storage.capacity}',
                        style: const TextStyle(fontSize: 14),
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
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
