// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/endless_controller.dart';
import '../../application/local_app_data.dart';
import '../../development/physical_content_routing.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../prototype/dense_harbor_screen.dart';
import '../prototype/harbor_game_art.dart';
import '../prototype/harbor_scene_style.dart';
import '../prototype/prototype_l10n.dart';
import '../prototype/quayside_endless_statistics.dart';
import '../widgets/player_progression_widgets.dart';

class EndlessEntryScreen extends StatefulWidget {
  const EndlessEntryScreen({super.key});
  @override
  State<EndlessEntryScreen> createState() => _EndlessEntryState();
}

class _EndlessEntryState extends State<EndlessEntryScreen> {
  Future<void> _open(bool resume) async {
    final app = AppScope.of(context), p = PrototypeL10n(context);
    Object? saved;
    try {
      saved = app.endlessSnapshot;
    } catch (_) {
      saved = true;
    }
    if (!resume && saved != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(
            p.tr ? 'Mevcut oturum sonlandırılsın mı?' : 'End the existing run?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(p.t('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(p.tr ? 'Yeni oyun' : 'New run'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    try {
      final controller = EndlessController(
        app: app,
        configuration: PhysicalContentRouting.endless(
          paidHintLimit:
              app.progressionPolicy.services['paid-hint']?.enabled == true
              ? app.progressionPolicy.services['paid-hint']!.purchaseLimit
              : 0,
          resume: resume,
          snapshot: saved,
        ),
        sessionId: EntityId('endless-${PlayerProfile.create().id}'),
        resume: resume,
      );
      if (!resume) await controller.save();
      if (!mounted) {
        controller.dispose();
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => EndlessPlayScreen(controller: controller),
        ),
      );
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              p.tr
                  ? 'Kayıt açılamadı. Mevcut veriler korundu.'
                  : 'The run could not be loaded. Existing data was preserved.',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context);
    bool saved;
    try {
      final record = AppScope.of(context).endlessSnapshot;
      final canonical = record is Map ? record['canonical'] : null;
      final runtime = canonical is Map ? canonical['endless'] : null;
      saved =
          record != null &&
          !(runtime is Map && runtime['ended'] == true) &&
          !(canonical is Map && canonical['status'] == 'lost');
    } catch (_) {
      saved = true;
    }
    return Scaffold(
      backgroundColor: harborInk,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const RepaintBoundary(
            child: Image(
              image: AssetImage('assets/art/voyage_full_scene.webp'),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
          ),
          const ColoredBox(color: Color(0x480B344D)),
          SafeArea(
            child: Stack(
              children: [
                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 64, 24, 24),
                    child: HarborScenePanel(
                      title: 'Endless',
                      emblem: Icons.sailing_rounded,
                      illustration: 'anchor_flag',
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            p.tr
                                ? 'Deterministik geliştirme oturumu'
                                : 'Deterministic development run',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: harborInk,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (saved)
                            HarborSceneAction(
                              actionKey: const ValueKey('endless-continue'),
                              primary: true,
                              onPressed: () => _open(true),
                              label: p.tr ? 'Devam et' : 'Continue',
                            ),
                          HarborSceneAction(
                            actionKey: const ValueKey('endless-new'),
                            onPressed: () => _open(false),
                            label: p.tr ? 'Yeni oyun' : 'New run',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  top: 8,
                  child: IconButton.filledTonal(
                    tooltip: p.tr ? 'Geri dön' : 'Go back',
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class EndlessPlayScreen extends StatefulWidget {
  const EndlessPlayScreen({required this.controller, super.key});
  final EndlessController controller;
  @override
  State<EndlessPlayScreen> createState() => _EndlessPlayState();
}

class _EndlessPlayState extends State<EndlessPlayScreen> {
  EndlessController get c => widget.controller;
  bool _leaving = false;
  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    await c.pauseAndSave();
    if (mounted && c.saveStatus == EndlessSaveStatus.saved) {
      Navigator.pop(context);
    } else {
      _leaving = false;
    }
  }

  Future<bool> _buyHint() async {
    final l = context.l10n;
    final service = c.app.progressionPolicy.services['paid-hint'];
    if (service == null || !service.enabled || c.purchasing) return false;
    final state = c.harbor.state;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.progressBuyHint(service.price)),
        content: Text(l.progressConfirmPurchase(service.price)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(PrototypeL10n(context).t('cancel')),
          ),
          FilledButton(
            key: const ValueKey('confirm-paid-hint'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(PrototypeL10n(context).t('confirm')),
          ),
        ],
      ),
    );
    if (confirmed != true ||
        !mounted ||
        (state.sessionId != c.harbor.state.sessionId || !c.validOwner))
      return false;
    try {
      await c.purchase('paid-hint');
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.progressPurchaseSuccess)));
      return true;
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.progressPurchaseError)));
      return false;
    }
  }

  bool _ending = false;
  Future<void> _end() async {
    if (_ending) return;
    _ending = true;
    final p = PrototypeL10n(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(p.tr ? 'Oturum sonlandırılsın mı?' : 'End this run?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(p.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(p.tr ? 'Sonlandır' : 'End run'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) {
      _ending = false;
      return;
    }
    c.harbor.endEndless();
    await (c.pendingSave ?? c.save());
    if (mounted && c.saveStatus == EndlessSaveStatus.saved) {
      final ownRoute = ModalRoute.of(context);
      final navigator = Navigator.of(context);
      navigator.popUntil((route) => identical(route, ownRoute));
      final finalState = c.harbor.state;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: SingleChildScrollView(
            child: HarborScenePanel(
              title: p.tr ? 'Endless tamamlandı' : 'Endless run complete',
              emblem: Icons.sailing_rounded,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PlayerSettlementSummary(
                    settlement: c.settlement,
                    saved: c.saveStatus == EndlessSaveStatus.saved,
                  ),
                  QuaysideEndlessStatistics(
                    key: const ValueKey('endless-final-statistics'),
                    state: finalState,
                  ),
                  const SizedBox(height: 16),
                  HarborSceneAction(
                    label: p.t('menu'),
                    actionKey: const ValueKey('endless-result-close'),
                    primary: true,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      if (!mounted) return;
      navigator.pop();
    } else {
      _ending = false;
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: c,
    builder: (context, _) {
      final p = PrototypeL10n(context);
      if (!c.validOwner)
        return Scaffold(
          body: Center(child: Text(p.t('journeyProfileChanged'))),
        );
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) _leave();
        },
        child: Stack(
          children: [
            DenseHarborScreen(
              key: ValueKey(c.harbor.state.sessionId),
              session: c.harbor,
              level: c.level,
              journeyResult: PlayerSettlementSummary(
                settlement: c.settlement,
                saved: c.saveStatus == EndlessSaveStatus.saved,
              ),
              purchaseHintLabel: context.l10n.progressBuyHint(
                c.app.progressionPolicy.services['paid-hint']?.price ?? 0,
              ),
              onPurchaseHint:
                  c.app.progressionPolicy.services['paid-hint']?.enabled == true
                  ? _buyHint
                  : null,
              journeyTitle: 'Endless · ${c.harbor.state.runtime.stage + 1}',
              onJourneyRestart: _end,
              onJourneyExit: _leave,
              pauseExtras: AnimatedBuilder(
                animation: c,
                builder: (context, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${p.tr ? "Gönderilen" : "Shipped"}: ${c.harbor.outcome.shippedCargoCount}',
                    ),
                    TextButton(
                      onPressed: () =>
                          Navigator.pushNamed(context, '/store', arguments: c),
                      child: Text(context.l10n.storeTitle),
                    ),
                    TextButton(
                      key: const ValueKey('endless-save'),
                      onPressed: c.saveStatus == EndlessSaveStatus.saving
                          ? null
                          : c.save,
                      child: Text(
                        c.saveStatus == EndlessSaveStatus.failed
                            ? (p.tr
                                  ? 'Kayıt başarısız · Yeniden dene'
                                  : 'Save failed · Retry')
                            : (p.tr ? 'Kaydet' : 'Save'),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('endless-end'),
                      onPressed: _end,
                      child: Text(p.tr ? 'Oturumu sonlandır' : 'End run'),
                    ),
                  ],
                ),
              ),
            ),
            if (c.saveStatus == EndlessSaveStatus.failed ||
                c.harbor.state.runtime.endlessIssue != null ||
                c.journal.atPersistenceBudget)
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Material(
                  color: Colors.amber.shade100,
                  child: TextButton(
                    onPressed: () {
                      if (c.harbor.state.runtime.endlessIssue != null) {
                        c.harbor.retryEndless();
                      } else {
                        c.save();
                      }
                    },
                    child: Text(
                      p.tr
                          ? 'Teknik işlem tamamlanamadı · Yeniden dene'
                          : 'Technical operation incomplete · Retry',
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}
