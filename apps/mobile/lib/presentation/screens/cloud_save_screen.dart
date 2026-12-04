import 'package:backend_contracts/backend_contracts.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/app_session.dart';
import '../../application/cloud_sync.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../widgets/local_actions.dart';

class CloudSaveScreen extends StatelessWidget {
  const CloudSaveScreen({required this.sync, super.key});
  final CloudSync? sync;
  @override
  Widget build(BuildContext context) {
    final s = sync, l = context.l10n, app = AppScope.of(context);
    if (s == null)
      return Scaffold(
        appBar: AppBar(title: Text(l.cloudSave)),
        body: Text(l.onlineUnavailable),
      );
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(l.cloudSave)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(_status(context, s.phase)),
            Text(l.onlinePrivateNotice),
            Text(
              '${l.cloudLastSync}: ${s.lastSynced?.toUtc().toIso8601String() ?? "—"}',
            ),
            Text(
              '${l.cloudLocal}: ${app.playerProgression.xp} XP · ${app.playerProgression.wallet.balance}',
            ),
            if (s.conflict != null)
              Text(
                '${l.cloudRemote}: r${s.conflict!.revision} · ${s.conflict!.serverTime.toUtc()}',
              ),
            TextButton(
              onPressed: s.phase == SyncPhase.syncing
                  ? null
                  : () => runLocalAction(context, s.sync),
              child: Text(l.cloudSync),
            ),
            if (s.phase == SyncPhase.conflict)
              TextButton(
                onPressed: () => _chooseLocal(context, s, app),
                child: Text(l.cloudChooseLocal),
              ),
            TextButton(
              onPressed: () => _restore(context, s),
              child: Text(l.cloudRestore),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseLocal(
    BuildContext context,
    CloudSync s,
    AppSession app,
  ) async {
    if (await confirmLocalAction(
          context,
          title: context.l10n.cloudChooseLocal,
          message: context.l10n.cloudConflictNotice,
          confirm: context.l10n.cloudChooseLocal,
        ) &&
        context.mounted)
      await runLocalAction(context, () async {
        await app.backupBeforeOnline();
        await s.sync(chooseLocal: true);
      });
  }

  Future<void> _restore(BuildContext context, CloudSync s) async {
    if (await confirmLocalAction(
          context,
          title: context.l10n.cloudRestore,
          message: context.l10n.cloudConflictNotice,
          confirm: context.l10n.cloudRestore,
        ) &&
        context.mounted)
      await runLocalAction(context, () => s.restore(confirmed: true));
  }

  String _status(BuildContext context, SyncPhase phase) => switch (phase) {
    SyncPhase.synced => context.l10n.cloudSynced,
    SyncPhase.syncing => context.l10n.cloudSyncing,
    SyncPhase.conflict => context.l10n.cloudConflict,
    SyncPhase.dirty => context.l10n.cloudPending,
    SyncPhase.offline => context.l10n.onlineOffline,
    SyncPhase.expired => context.l10n.onlineExpired,
    SyncPhase.oversized => context.l10n.cloudOversized,
    SyncPhase.quota => context.l10n.cloudQuota,
    SyncPhase.rateLimited ||
    SyncPhase.serverUnavailable => context.l10n.cloudRetry,
    SyncPhase.corrupt || SyncPhase.failure => context.l10n.loadFailure,
    _ => context.l10n.cloudReady,
  };
}
