// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/endless_controller.dart';
import '../../application/local_app_data.dart';
import '../app_scope.dart';
import '../prototype/dense_harbor_screen.dart';
import '../prototype/prototype_l10n.dart';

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
        configuration: EndlessDevelopment.configuration(
          assistance: EndlessDevelopment.assistance(),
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
      appBar: AppBar(title: const Text('Endless')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  p.tr
                      ? 'Deterministik geliştirme oturumu'
                      : 'Deterministic development run',
                ),
                if (saved)
                  FilledButton(
                    key: const ValueKey('endless-continue'),
                    onPressed: () => _open(true),
                    child: Text(p.tr ? 'Devam et' : 'Continue'),
                  ),
                OutlinedButton(
                  key: const ValueKey('endless-new'),
                  onPressed: () => _open(false),
                  child: Text(p.tr ? 'Yeni oyun' : 'New run'),
                ),
              ],
            ),
          ),
        ),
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
                      key: const ValueKey('endless-save'),
                      onPressed: c.saveStatus == EndlessSaveStatus.saving
                          ? null
                          : c.save,
                      child: Text(
                        c.saveStatus == EndlessSaveStatus.failed
                            ? (p.tr
                                  ? 'Kay?t ba?ar?s?z ? Yeniden dene'
                                  : 'Save failed ? Retry')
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
