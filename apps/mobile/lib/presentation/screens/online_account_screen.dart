// ignore_for_file: deprecated_member_use
import 'package:backend_contracts/backend_contracts.dart';
import 'package:flutter/material.dart';

import '../../application/app_session.dart';
import '../../application/online_account.dart';
import '../../infrastructure/game_api_client.dart';
import '../../infrastructure/supabase_account.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../widgets/components.dart';
import '../widgets/local_actions.dart';

class OnlineAccountScreen extends StatelessWidget {
  const OnlineAccountScreen({required this.account, super.key});
  final SupabaseAccount? account;
  @override
  Widget build(BuildContext context) {
    final a = account, app = AppScope.of(context), l = context.l10n;
    if (a == null)
      return Scaffold(
        appBar: AppBar(title: Text(l.onlineAccount)),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(l.onlineUnavailable),
        ),
      );
    return ListenableBuilder(
      listenable: a,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(l.onlineAccount)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(_status(context, a.phase)),
            Text(l.onlinePrivateNotice),
            Text(l.storeDeletionNotice),
            if (a.identity?.anonymous == true) Text(l.onlineAnonymousWarning),
            if (a.identity == null) ...[
              TextButton(
                onPressed: () => runLocalAction(context, a.anonymous),
                child: Text(l.onlineAnonymous),
              ),
              TextButton(
                onPressed: () => Navigator.pushNamed(context, '/login'),
                child: Text(l.signIn),
              ),
              TextButton(
                onPressed: () => Navigator.pushNamed(context, '/register'),
                child: Text(l.createAccount),
              ),
            ] else ...[
              TextButton(
                onPressed: () => runLocalAction(context, a.refreshIdentity),
                child: Text(l.onlineRefresh),
              ),
              if (a.identity!.anonymous)
                TextButton(
                  onPressed: () => _link(context, a),
                  child: Text(l.onlineLink),
                ),
              TextButton(
                onPressed: () => _import(context, app, a),
                child: Text(l.onlineImport),
              ),
              TextButton(
                onPressed: () => Navigator.pushNamed(context, '/cloud'),
                child: Text(l.cloudSave),
              ),
              TextButton(
                onPressed: () => runLocalAction(context, a.signOut),
                child: Text(l.signOut),
              ),
              TextButton(
                onPressed: () => _delete(context, a),
                child: Text(l.onlineDelete),
              ),
            ],
            if (a.phase == AccountPhase.recovery)
              TextButton(
                onPressed: () => _recover(context, a),
                child: Text(l.onlineNewPassword),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, SupabaseAccount account) async {
    final l = context.l10n;
    final owner = account.identity?.id, generation = account.sessionEpoch;
    if (await confirmLocalAction(
          context,
          title: l.onlineDelete,
          message: l.onlineDeleteNotice,
          confirm: l.onlineDelete,
        ) &&
        context.mounted &&
        owner != null &&
        account.identity?.id == owner &&
        account.sessionEpoch == generation) {
      await runLocalAction(context, () async {
        final api = GameApiClient(account);
        try {
          if (AppScope.of(context).hasPendingAccountOperations(owner)) {
            await showInfo(
              context,
              title: l.onlineDelete,
              message: l.securityClosurePending,
            );
            return;
          }
          final result = await api.request(
            'POST',
            '/v1/account/close',
            body: {'confirm': true, 'operation': operationUuid()},
          );
          await account.signOut();
          if (context.mounted && result['deleted'] != true) {
            await showInfo(
              context,
              title: l.onlineDelete,
              message: l.securityClosureHeld,
            );
          }
        } on OnlineFailure catch (e) {
          if (e.code != 'reauthentication_required') rethrow;
          if (context.mounted)
            await showInfo(
              context,
              title: l.onlineDelete,
              message: l.securityReauth,
            );
        } finally {
          api.close();
        }
      });
    }
  }

  Future<void> _import(
    BuildContext context,
    AppSession app,
    SupabaseAccount a,
  ) async {
    final l = context.l10n, owner = a.identity?.id, epoch = a.epoch;
    if (owner == null || !a.online) return;
    final yes = await confirmLocalAction(
      context,
      title: l.onlineImport,
      message:
          '${l.onlineImportPreview}\nXP: ${app.playerProgression.xp} · ${app.playerProgression.wallet.balance}',
      confirm: l.onlineImport,
    );
    if (yes != true || !context.mounted) return;
    await runLocalAction(context, () async {
      await app.backupBeforeOnline();
      if (a.epoch != epoch || a.identity?.id != owner)
        throw StateError('Stale account');
      final mapping = await a.client.rpc('my_owner_mapping');
      if (mapping != null && mapping['localProfile'] != app.profile!.id)
        throw StateError('Existing cloud owner mapping');
      await a.client.rpc(
        'bind_local_profile',
        params: {'p_local_profile': app.profile!.id},
      );
      if (a.epoch != epoch || a.identity?.id != owner)
        throw StateError('Stale account');
      await app.bindAccount(owner);
    });
  }

  Future<void> _link(BuildContext context, SupabaseAccount a) async {
    final email = TextEditingController(), password = TextEditingController();
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(context.l10n.onlineLink),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: email,
              decoration: InputDecoration(labelText: context.l10n.email),
            ),
            TextField(
              controller: password,
              obscureText: true,
              decoration: InputDecoration(labelText: context.l10n.password),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(context.l10n.onlineLink),
          ),
        ],
      ),
    );
    if (yes == true && context.mounted)
      await runLocalAction(
        context,
        () => a.linkEmail(email.text.trim(), password.text),
      );
    email.dispose();
    password.dispose();
  }

  Future<void> _recover(BuildContext context, SupabaseAccount a) async {
    final password = TextEditingController();
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(context.l10n.onlineNewPassword),
        content: TextField(controller: password, obscureText: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(context.l10n.saveName),
          ),
        ],
      ),
    );
    if (yes == true && context.mounted)
      await runLocalAction(
        context,
        () => a.updateRecoveredPassword(password.text),
      );
    password.dispose();
  }

  String _status(BuildContext context, AccountPhase phase) => switch (phase) {
    AccountPhase.authenticated => context.l10n.onlineAuthenticated,
    AccountPhase.cachedOffline => context.l10n.onlineOffline,
    AccountPhase.confirmation => context.l10n.onlineConfirmation,
    AccountPhase.loading || AccountPhase.linking => context.l10n.onlineLoading,
    AccountPhase.expired => context.l10n.onlineExpired,
    AccountPhase.failure => context.l10n.authFailed,
    AccountPhase.unavailable => context.l10n.onlineUnavailable,
    _ => context.l10n.onlineSignedOut,
  };
}
