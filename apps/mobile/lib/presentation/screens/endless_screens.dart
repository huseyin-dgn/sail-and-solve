// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/app_session.dart';
import '../../application/endless_controller.dart';
import '../../application/local_app_data.dart';
import '../../development/physical_content_routing.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../prototype/dense_harbor_screen.dart';
import '../prototype/prototype_l10n.dart';
import '../widgets/endless_entry_art.dart';
import '../widgets/endless_result_art.dart';
import '../widgets/player_progression_widgets.dart';
import 'daily_missions_screen.dart';

class EndlessEntryScreen extends StatefulWidget {
  const EndlessEntryScreen({super.key});
  @override
  State<EndlessEntryScreen> createState() => _EndlessEntryState();
}

class _EndlessEntryState extends State<EndlessEntryScreen> {
  bool _opening = false;

  Future<void> _open(bool resume) async {
    if (_opening) return;
    _opening = true;
    final app = AppScope.of(context), p = PrototypeL10n(context);
    final owner = app.journeyOwnerKey, epoch = app.ownerEpoch;
    bool retryLoss = false;
    try {
      while (mounted &&
          owner != null &&
          owner == app.journeyOwnerKey &&
          epoch == app.ownerEpoch) {
        Object? saved;
        try {
          saved = app.endlessSnapshot;
        } catch (_) {
          saved = true;
        }
        final canonical = saved is Map ? saved['canonical'] : null;
        // Only a persisted loss may use the one-tap retry path.
        if (retryLoss && !(canonical is Map && canonical['status'] == 'lost')) {
          throw StateError('No saved lost run');
        }
        if (!resume && saved != null && !retryLoss) {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: Text(
                p.tr
                    ? 'Mevcut oturum sonlandırılsın mı?'
                    : 'End the existing run?',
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
          if (confirmed != true ||
              !mounted ||
              owner != app.journeyOwnerKey ||
              epoch != app.ownerEpoch)
            return;
        }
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
        if (!mounted ||
            !controller.validOwner ||
            (!resume && controller.saveStatus != EndlessSaveStatus.saved)) {
          controller.dispose();
          if (!mounted) return;
          throw StateError('New run was not saved');
        }
        final retry = await Navigator.push<bool>(
          context,
          MaterialPageRoute<bool>(
            builder: (_) => EndlessPlayScreen(controller: controller),
          ),
        );
        if (!mounted) return;
        setState(() {});
        if (retry != true) break;
        // The previous route has already returned a durable loss. A new
        // controller creates a fresh lease, session identity and journal.
        retryLoss = true;
        resume = false;
      }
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
    } finally {
      _opening = false;
    }
  }

  Future<void> _achievements() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const DailyMissionsScreen(
          initialTab: PlayerRewardsTab.achievements,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = PrototypeL10n(context);
    final app = AppScope.of(context);
    bool saved;
    try {
      final record = app.endlessSnapshot;
      final canonical = record is Map ? record['canonical'] : null;
      final runtime = canonical is Map ? canonical['endless'] : null;
      saved =
          record != null &&
          !(runtime is Map && runtime['ended'] == true) &&
          !(canonical is Map && canonical['status'] == 'lost');
    } catch (_) {
      // Retain the existing recovery path for an unreadable save.
      saved = true;
    }
    EndlessEntryRecords? records;
    try {
      records = EndlessEntryRecords.fromProgression(app.playerProgression);
    } catch (_) {
      // Unavailable data is not a zero record.
    }
    return EndlessEntryArt(
      tr: p.tr,
      records: records,
      onContinue: saved ? () => _open(true) : null,
      onNewRun: () => _open(false),
      onAchievements: _achievements,
      onSettings: () => Navigator.pushNamed(context, '/settings'),
      onBack: () => Navigator.maybePop(context),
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
  bool _lossSaving = false;

  void _finishLoss({required bool retry}) {
    if (!mounted ||
        _leaving ||
        !c.validOwner ||
        !isEndlessGameLoss(c.harbor.state) ||
        c.harbor.transition != null ||
        !c.currentVersionSaved)
      return;
    _leaving = true;
    final navigator = Navigator.of(context);
    if (retry) {
      navigator.pop(true);
    } else {
      navigator.popUntil(
        (route) => route.settings.name == '/menu' || route.isFirst,
      );
    }
  }

  Future<void> _retryLossSave() async {
    if (_lossSaving ||
        !c.validOwner ||
        c.currentVersionSaved ||
        c.saveStatus == EndlessSaveStatus.saving)
      return;
    setState(() => _lossSaving = true);
    try {
      await c.save();
    } finally {
      if (mounted) setState(() => _lossSaving = false);
    }
  }

  bool _exitPromptOpen = false;

  // The pause art has four actions. Finishing a run remains possible only
  // through an explicit exit choice; merely saving never settles a run.
  Future<void> _requestExit() async {
    if (_exitPromptOpen || _leaving || _ending || !c.validOwner) return;
    if (c.harbor.state.isTerminal || c.harbor.state.runtime.ended) {
      await _leave();
      return;
    }
    _exitPromptOpen = true;
    final tr = PrototypeL10n(context).tr;
    String? choice;
    try {
      choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr ? 'Seferden ayrıl' : 'Leave voyage'),
          content: Text(
            tr ? 'Kaydet ve sonra devam et veya seferi bitirip sonucunu al.' : 'Save and resume later, or finish the voyage and view its results.',
          ),
          scrollable: true,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr ? 'Vazgeç' : 'Cancel'),
            ),
            TextButton(
              key: const ValueKey('endless-end'),
              onPressed: () => Navigator.pop(ctx, 'end'),
              child: Text(tr ? 'Seferi bitir' : 'End run'),
            ),
            FilledButton(
              key: const ValueKey('endless-save-exit'),
              onPressed: () => Navigator.pop(ctx, 'save'),
              child: Text(tr ? 'Kaydet ve çık' : 'Save and exit'),
            ),
          ],
        ),
      );
    } finally {
      _exitPromptOpen = false;
    }
    if (!mounted || !c.validOwner) return;
    if (choice == 'save') await _leave();
    if (choice == 'end') await _end(confirmed: true);
  }

  Future<void> _leave() async {
    if (_leaving) return;
    if (isEndlessGameLoss(c.harbor.state)) {
      _finishLoss(retry: false);
      return;
    }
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
  Future<void> _end({bool confirmed = false}) async {
    if (_ending) return;
    _ending = true;
    final p = PrototypeL10n(context);
    final confirm = confirmed
        ? true
        : await showDialog<bool>(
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
    if (confirm != true || !mounted || !c.validOwner) {
      _ending = false;
      return;
    }
    c.harbor.endEndless();
    if (!c.harbor.state.runtime.ended ||
        c.harbor.state.runtime.endlessIssue != null) {
      _ending = false;
      return;
    }
    await (c.pendingSave ?? c.save());
    if (mounted && c.validOwner && c.saveStatus == EndlessSaveStatus.saved) {
      final ownRoute = ModalRoute.of(context);
      final navigator = Navigator.of(context);
      navigator.popUntil((route) => identical(route, ownRoute));
      final finalState = c.harbor.state;
      final settlement = c.settlement;
      final profileName = c.app.profile?.name;
      final toMenu = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        useSafeArea: false,
        builder: (ctx) => Dialog.fullscreen(
          child: EndlessResultArt(
            key: const ValueKey('endless-final-statistics'),
            tr: p.tr,
            state: finalState,
            settlement: settlement,
            profileName: profileName,
            onMenu: () => Navigator.pop(ctx, true),
            onContinue: () => Navigator.pop(ctx, false),
          ),
        ),
      );
      if (!mounted || !c.validOwner) return;
      if (toMenu == true) {
        navigator.popUntil(
          (route) => route.settings.name == '/menu' || route.isFirst,
        );
      } else {
        navigator.pop();
      }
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
      // Keep the arena alive until its last transfer animation is complete.
      // Technical failures and manually ended runs retain their own paths.
      if (isEndlessGameLoss(c.harbor.state) && c.harbor.transition == null) {
        final saved = c.currentVersionSaved;
        return PopScope<bool>(
          canPop: false,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) _finishLoss(retry: false);
          },
          child: Scaffold(
            body: EndlessResultArt(
              key: const ValueKey('art15-loss-screen'),
              tr: p.tr,
              state: c.harbor.state,
              settlement: saved ? c.settlement : null,
              profileName: c.app.profile?.name,
              lossSaved: saved,
              onRetrySave:
                  !_lossSaving && c.saveStatus == EndlessSaveStatus.failed
                  ? _retryLossSave
                  : null,
              onMenu: () => _finishLoss(retry: false),
              onContinue: () => _finishLoss(retry: true),
            ),
          ),
        );
      }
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
              onJourneyExit: _requestExit,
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
