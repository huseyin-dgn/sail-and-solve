// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/harbor_session.dart';
import 'harbor_arena.dart';
import 'manual_balance_picker.dart';
import 'prototype_l10n.dart';

class LegacyHarborPrototypeScreen extends StatefulWidget {
  const LegacyHarborPrototypeScreen({this.session, super.key});
  final HarborSession? session;
  @override
  State<LegacyHarborPrototypeScreen> createState() =>
      _LegacyHarborPrototypeScreenState();
}

class _LegacyHarborPrototypeScreenState
    extends State<LegacyHarborPrototypeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final HarborSession _session;
  late final AnimationController _animation;
  @override
  void initState() {
    super.initState();
    _session = widget.session ?? HarborSession();
    _session.addListener(_changed);
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    WidgetsBinding.instance.addObserver(this);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.removeListener(_changed);
    _animation.dispose();
    if (widget.session == null) _session.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed || !mounted) return;
    final transition = _session.transition;
    if (transition != null) {
      _animation.stop();
      _session.finishAnimation(transition.serial);
    }
    _session.pause();
  }

  void _message(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  Future<void> _animate(GameCommandResult? result) async {
    if (result == null) return;
    final p = PrototypeL10n(context);
    if (!result.isApplied) {
      _message(
        result.issue == GameCommandIssue.staleVersion ||
                result.issue == GameCommandIssue.sessionMismatch
            ? p.t('stale')
            : result.issue == GameCommandIssue.departureBarrier
            ? p.t('barrier')
            : p.issue(result.transfer?.issue),
      );
      return;
    }
    final transition = _session.transition;
    if (transition == null) return;
    if (!MediaQuery.disableAnimationsOf(context)) {
      try {
        await _animation.forward(from: 0).orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (mounted) _session.finishAnimation(transition.serial);
  }

  Future<void> _cargo(EntityId id) async {
    final selection = _session.select(id);
    if (selection == null) return;
    final p = PrototypeL10n(context);
    final options = selection.options;
    CargoDestination? destination;
    var confirm = false;
    switch (options.decision) {
      case CargoMoveDecision.automaticShip:
        destination = CargoDestination.ship(options.automaticTarget!.shipId);
      case CargoMoveDecision.shipChoice:
        final target = await showDialog<EntityId>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: Text(p.t('choose')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final target in options.targets)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      key: ValueKey('target-${target.shipId.value}'),
                      onPressed: () => Navigator.pop(context, target.shipId),
                      child: Text(
                        _shipDescription(
                          _session.view.activeShips.firstWhere(
                            (s) => s.id == target.shipId,
                          ),
                          p,
                        ),
                      ),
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
        if (target != null) destination = CargoDestination.ship(target);
      case CargoMoveDecision.storageConfirmation:
        confirm =
            await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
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
        if (confirm)
          destination = CargoDestination.storage(
            _session.state.transfer.storage.id,
          );
      case CargoMoveDecision.retrieval:
        destination = CargoDestination.storage(
          _session.state.transfer.storage.id,
        );
      case CargoMoveDecision.noOption ||
          CargoMoveDecision.incomplete ||
          CargoMoveDecision.invalid:
        _message(p.issue(options.issue));
    }
    if (!mounted || destination == null) return;
    if (!_session.isCurrent(selection)) {
      _message(p.t('stale'));
      return;
    }
    CargoRegion? region;
    if (destination.kind == CargoDestinationKind.ship) {
      final assignments = {selection.cargoId: destination.ownerId!};
      if (manualBalanceMembers(_session.state, assignments).isNotEmpty) {
        final regions = await chooseManualBalance(
          context,
          state: _session.state,
          selection: selection,
          assignments: assignments,
          destination: destination,
        );
        if (!mounted || regions == null || !_session.isCurrent(selection))
          return;
        region = regions[selection.cargoId];
      }
    }
    await _animate(
      _session.move(
        selection,
        destination,
        confirmStorage: confirm,
        balanceRegion: region,
      ),
    );
  }

  Future<void> _ship(EntityId pointId) async {
    if (!_session.canInteract) return;
    final ship = _session.view.loadingPoints
        .where((d) => d.id == pointId)
        .first
        .ship;
    if (ship == null) return;
    final version = _session.state.version;
    final owner = _session.state.sessionId;
    final p = PrototypeL10n(context);
    final id = await showDialog<EntityId>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text('${p.t('manifest')} • ${_shipName(ship, p)}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_shipDescription(ship, p)),
            const SizedBox(height: 12),
            if (ship.loadedCargo.isEmpty) Text(p.t('shipEmpty')),
            for (final c in ship.loadedCargo)
              OutlinedButton(
                key: ValueKey('retrieve-${c.id.value}'),
                onPressed: () => Navigator.pop(context, c.id),
                child: Text(
                  '${p.color(c.properties.colorId)} • ${c.capacityUnits} • ${p.t('retrieve')}',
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
    if (!mounted ||
        id == null ||
        owner != _session.state.sessionId ||
        version != _session.state.version)
      return;
    await _cargo(id);
  }

  String _shipName(GameShipView ship, PrototypeL10n p) {
    final dock = _session.view.loadingPoints.indexWhere(
      (d) => d.ship?.id == ship.id,
    );
    return '${p.t('ship')} ${String.fromCharCode(65 + dock)}';
  }

  String _shipDescription(GameShipView ship, PrototypeL10n p) {
    // Only the safe player projection is rendered. Never inspect raw rule IDs.
    final colors = ship.matching.visibleConditions
        .whereType<ColorMatch>()
        .map((rule) => p.color(rule.colorId))
        .join(', ');
    return '${_shipName(ship, p)}\n${p.t('accepts')}: $colors\n${p.t('capacity')}: ${ship.usedCapacity}/${ship.totalCapacity}\n${p.t('weight')}: ${ship.totalWeight}/${ship.maxWeight}';
  }

  Future<void> _restart() async {
    final p = PrototypeL10n(context);
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: Text(p.t('restartTitle')),
            content: Text(p.t('restartBody')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(p.t('cancel')),
              ),
              FilledButton(
                key: const ValueKey('confirm-restart'),
                onPressed: () => Navigator.pop(context, true),
                child: Text(p.t('restart')),
              ),
            ],
          ),
        ) ??
        false;
    if (!mounted || !confirmed) return;
    _animation.stop();
    _session.restart();
  }

  void _menu() =>
      Navigator.of(context).pushNamedAndRemoveUntil('/menu', (_) => false);
  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context);
    final view = _session.view;
    final report = _session.outcome;
    final paused = view.status == GameSessionStatus.paused;
    return PopScope(
      canPop: !_session.busy,
      child: Scaffold(
        backgroundColor: const Color(0xFF0B455D),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1160),
              child: SingleChildScrollView(
                key: const ValueKey('harbor-scroll'),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.t('dev'),
                              style: const TextStyle(
                                color: Color(0xFFFFD36E),
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              p.t('title'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 27,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        TextButton.icon(
                          key: const ValueKey('pause'),
                          onPressed: !_session.busy && !report.isTerminal
                              ? () {
                                  if (paused) {
                                    _session.resume();
                                  } else {
                                    _session.pause();
                                  }
                                }
                              : null,
                          icon: Icon(
                            paused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                          ),
                          label: Text(p.t(paused ? 'resume' : 'pause')),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _Metric(p.t('moves'), '${view.movesRemaining ?? '∞'}'),
                        _Metric(
                          p.t('shipped'),
                          '${report.shippedCargoCount}/${report.initialCargoCount}',
                          metricKey: 'shipped-count',
                        ),
                        _Metric(
                          p.t('remaining'),
                          '${report.remainingCargoCount}',
                        ),
                        _Metric(p.t('undoLeft'), '${view.undoRemaining}'),
                        _Metric(
                          p.t('retrievals'),
                          '${view.retrievalsRemaining}',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (report.isTerminal)
                      _panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              p.t(
                                report.kind == GameOutcomeKind.won
                                    ? 'won'
                                    : 'lost',
                              ),
                              key: const ValueKey('game-result'),
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if (report.kind == GameOutcomeKind.lost)
                              Text(
                                p.t(
                                  report.reason ==
                                          GameOutcomeReason.moveLimitReached
                                      ? 'limit'
                                      : 'noMoves',
                                ),
                              ),
                            Text(
                              '${p.t('shipped')}: ${report.shippedCargoCount} • ${p.t('used')}: ${report.movesUsed} • ${p.t('departed')}: ${report.departedShipCount}',
                            ),
                          ],
                        ),
                      ),
                    if (paused)
                      _panel(
                        child: Text(
                          p.t('paused'),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    if (report.kind == GameOutcomeKind.recoveryAvailable)
                      _panel(child: Text(p.t('recovery'))),
                    if (!paused && report.kind == GameOutcomeKind.incomplete)
                      _panel(child: Text(p.t('incomplete'))),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children:
                          [
                                FilledButton.icon(
                                  key: const ValueKey('undo'),
                                  onPressed:
                                      _session.canInteract && view.canUndo
                                      ? () => _animate(_session.undo())
                                      : null,
                                  icon: const Icon(Icons.undo_rounded),
                                  label: Text(
                                    '${p.t('undo')} (${view.undoRemaining})',
                                  ),
                                ),
                                OutlinedButton.icon(
                                  key: const ValueKey('restart'),
                                  onPressed: _session.busy ? null : _restart,
                                  icon: const Icon(Icons.restart_alt_rounded),
                                  label: Text(p.t('restart')),
                                ),
                                OutlinedButton.icon(
                                  key: const ValueKey('menu'),
                                  onPressed: _menu,
                                  icon: const Icon(Icons.home_rounded),
                                  label: Text(p.t('menu')),
                                ),
                              ]
                              .map(
                                (w) => Theme(
                                  data: Theme.of(context).copyWith(
                                    outlinedButtonTheme:
                                        OutlinedButtonThemeData(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: const Color(
                                              0xFF123E53,
                                            ),
                                            backgroundColor: const Color(
                                              0xFFFFF3D5,
                                            ),
                                          ),
                                        ),
                                  ),
                                  child: w,
                                ),
                              )
                              .toList(),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      p.t('arenaHint'),
                      style: const TextStyle(color: Color(0xFFD4EDED)),
                    ),
                    const SizedBox(height: 12),
                    AnimatedBuilder(
                      animation: _animation,
                      builder: (context, _) => HarborArena(
                        session: _session,
                        progress: _session.busy ? _animation.value : 1,
                        onCargo: _cargo,
                        onShip: _ship,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            p.t('queue'),
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              for (var i = 0; i < view.nextShips.length; i++)
                                Chip(
                                  label: Text(
                                    '${i + 1}. ${p.t('ship')} - ${view.nextShips[i].targetUnits}',
                                  ),
                                ),
                            ],
                          ),
                          if (view.nextShips.isEmpty) Text(p.t('queueEmpty')),
                          Text(
                            '${p.t('waiting')}: ${_session.state.transfer.yard.trains.expand((t) => t.wagons).where((w) => w.status == WagonStatus.notArrived).length}',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final ship in view.activeShips)
                          SizedBox(
                            width: 250,
                            child: _panel(
                              child: Text(_shipDescription(ship, p)),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      p.t('description'),
                      style: const TextStyle(color: Color(0xFFB7DCE4)),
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

  Widget _panel({required Widget child}) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF2D4),
      borderRadius: BorderRadius.circular(18),
    ),
    child: child,
  );
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, {this.metricKey});
  final String label;
  final String value;
  final String? metricKey;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFF19627B),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      '$label  $value',
      key: metricKey == null ? null : ValueKey(metricKey),
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
    ),
  );
}
