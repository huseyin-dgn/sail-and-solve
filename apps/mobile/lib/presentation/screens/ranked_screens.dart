import 'package:backend_contracts/ranked_policy.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/app_session.dart';
import '../../application/ranked_controller.dart';
import '../../infrastructure/game_api_client.dart';
import '../../infrastructure/supabase_account.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../prototype/dense_harbor_screen.dart';
import '../widgets/local_actions.dart';
import 'social_screen.dart';

class RankedEntryScreen extends StatefulWidget {
  const RankedEntryScreen({required this.account, super.key});
  final SupabaseAccount? account;
  @override
  State<RankedEntryScreen> createState() => _RankedEntryState();
}

class _RankedEntryState extends State<RankedEntryScreen> {
  GameApiClient? api;
  Map<String, Object?>? board;
  String? status;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    if (widget.account != null) api = GameApiClient(widget.account!);
  }

  @override
  void dispose() {
    api?.close();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    await runLocalAction(context, () async {
      try {
        await action();
      } on OnlineFailure catch (e) {
        status = e.code == 'run_expired'
            ? context.l10n.onlineExpired
            : context.l10n.rankedPending;
        rethrow;
      }
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n,
        app = AppScope.of(context),
        account = widget.account;
    final eligible =
        account?.online == true &&
        account?.identity?.rankedEligible == true &&
        api?.configured == true;
    final owner = account?.identity?.id,
        pending = owner == null
            ? null
            : (app.onlineLocal['ranked'] as Map?)?[owner] as Map?;
    return Scaffold(
      appBar: AppBar(title: Text(l.rankedTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l.rankedNotice),
          if (!eligible) Text(l.rankedRequiresAccount),
          if (!app.remoteConfig.allows('ranked'))
            Text(
              Localizations.localeOf(context).languageCode == 'tr'
                  ? 'Yeni sıralamalı oyunlar duraklatıldı.'
                  : 'New ranked runs are paused.',
            ),
          if (status != null) Text(status!),
          TextButton(
            onPressed:
                !eligible ||
                    busy ||
                    pending != null ||
                    !app.remoteConfig.allows('ranked')
                ? null
                : () => _run(() async {
                    final issued = await api!.request(
                      'POST',
                      '/v1/runs/start',
                      body: {'protocol': 1},
                    );
                    if (!context.mounted) return;
                    final controller = RankedController(
                      app: app,
                      transport: api!,
                      owner: owner!,
                      authorized: () =>
                          account!.online && account.identity?.id == owner,
                      issued: issued,
                    );
                    await Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            RankedPlayScreen(controller: controller),
                      ),
                    );
                  }),
            child: Text(l.rankedStart),
          ),
          if (pending != null) ...[
            TextButton(
              onPressed: busy || !eligible
                  ? null
                  : () => _run(() async {
                      final result = await api!.request(
                        'POST',
                        '/v1/runs/submit',
                        body: Map<String, Object?>.from(pending['body'] as Map),
                      );
                      status = result['verified'] == true
                          ? l.rankedVerified
                          : result['pending'] == true
                          ? l.rankedPending
                          : l.rankedRejected;
                      if (result['pending'] != true)
                        await clearRankedPending(app, owner!);
                    }),
              child: Text(l.rankedRetry),
            ),
            TextButton(
              onPressed: () => _run(() async {
                if (await confirmLocalAction(
                  context,
                  title: l.rankedDiscard,
                  message: l.rankedNotice,
                  confirm: l.rankedDiscard,
                )) {
                  await clearRankedPending(app, owner!);
                }
              }),
              child: Text(l.rankedDiscard),
            ),
          ],
          TextButton(
            onPressed: !eligible || busy
                ? null
                : () => _run(() async {
                    board = await api!.request('GET', '/v1/leaderboard');
                  }),
            child: Text(l.rankedRefresh),
          ),
          TextButton(
            onPressed: !eligible || busy
                ? null
                : () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => SocialScreen(account: account!),
                    ),
                  ),
            child: Text(
              Localizations.localeOf(context).languageCode == 'tr'
                  ? 'Arkadaşlar ve arkadaş sıralaması'
                  : 'Friends and friends leaderboard',
            ),
          ),
          if (board != null) ...[
            Text('${l.rankedOwn}: ${board!['own'] ?? "—"}'),
            for (final row in board!['rows'] as List)
              ListTile(
                title: Text('${row['rank']}. ${row['name']}'),
                trailing: Text('${row['score']}'),
              ),
          ],
        ],
      ),
    );
  }
}

class RankedPlayScreen extends StatefulWidget {
  const RankedPlayScreen({required this.controller, super.key});
  final RankedController controller;
  @override
  State<RankedPlayScreen> createState() => _RankedPlayState();
}

class _RankedPlayState extends State<RankedPlayScreen> {
  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  Future<void> leave() async {
    final l = context.l10n;
    if (await confirmLocalAction(
          context,
          title: l.rankedDiscard,
          message: l.rankedNotice,
          confirm: l.rankedDiscard,
        ) &&
        mounted)
      Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller, l = context.l10n;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => Scaffold(
        body: Column(
          children: [
            Expanded(
              child: DenseHarborScreen(
                session: c.harbor,
                level: c.level,
                journeyTitle: l.rankedTitle,
                onJourneyRestart: leave,
                onJourneyExit: leave,
              ),
            ),
            SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${l.rankedGoal}: ${c.shipped}/${RankedPolicy.goal}'),
                  Text(switch (c.phase) {
                    RankedPhase.verified => l.rankedVerified,
                    RankedPhase.rejected => l.rankedRejected,
                    RankedPhase.expired => l.onlineExpired,
                    RankedPhase.pending => l.rankedPending,
                    _ => l.rankedNotice,
                  }),
                  if (c.receipt?['score'] != null)
                    Text('${l.rankedOwn}: ${c.receipt!['score']}'),
                  TextButton(
                    onPressed:
                        c.shipped == RankedPolicy.goal &&
                            c.phase != RankedPhase.verified
                        ? c.submit
                        : null,
                    child: Text(l.rankedSubmit),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
