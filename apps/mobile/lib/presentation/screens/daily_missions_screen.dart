import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/app_session.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../widgets/local_actions.dart';

class DailyMissionsScreen extends StatefulWidget {
  const DailyMissionsScreen({super.key});
  @override
  State<DailyMissionsScreen> createState() => _DailyMissionsScreenState();
}

class _DailyMissionsScreenState extends State<DailyMissionsScreen>
    with WidgetsBindingObserver {
  AppSession? app;
  Object? error;
  bool busy = false;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(minutes: 1), (_) {
      final a = app;
      if (a != null &&
          a.dailyPolicy.period(a.dailyClock.now()) > a.dailyProgress.period)
        refresh();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (app == null) {
      app = AppScope.of(context);
      refresh();
    }
  }

  Future<void> refresh() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await app!.refreshDaily();
      error = null;
    } catch (e) {
      error = e;
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = AppScope.of(context), l = context.l10n, d = a.dailyProgress;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.dailyMissions),
        actions: [
          IconButton(
            onPressed: busy ? null : refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${l.dailyPeriod}: ${a.dailyPolicy.end(d.period).toIso8601String()}',
          ),
          Text(l.dailySettlementNotice),
          if (error != null) Text(l.loadFailure),
          if (busy) const LinearProgressIndicator(),
          for (final m in d.missions)
            Card(
              child: ListTile(
                title: Text(_missionName(context, m.template.id)),
                subtitle: Text(
                  '${m.value}/${m.template.target} · ${m.template.reward.xp} XP · ${m.template.reward.currency} ${l.dailyCredits}',
                ),
                trailing: Builder(
                  builder: (_) {
                    final reward = a
                        .playerProgression
                        .rewards[m.claimId(d.owner, d.period)];
                    if (reward?.claimed == true) return Text(l.dailyClaimed);
                    if (reward != null)
                      return TextButton(
                        onPressed: busy
                            ? null
                            : () async {
                                setState(() => busy = true);
                                await runLocalAction(
                                  context,
                                  () => a.claimPlayerReward(reward.claimId),
                                );
                                if (mounted) setState(() => busy = false);
                              },
                        child: Text(l.dailyClaim),
                      );
                    return Text(m.complete ? l.dailyComplete : l.dailyProgress);
                  },
                ),
              ),
            ),
          if (a.dailyPolicy.loginEnabled)
            Text('${l.dailyStreak}: ${d.streak} (${d.bestStreak})'),
          // Completed past-day rewards remain claimable in the shared ledger.
          for (final r in a.playerProgression.rewards.values.where(
            (r) =>
                !r.claimed &&
                (r.source == RewardSource.dailyLogin ||
                    r.source == RewardSource.dailyMission) &&
                !d.missions.any(
                  (m) => m.claimId(d.owner, d.period) == r.claimId,
                ),
          ))
            TextButton(
              onPressed: busy
                  ? null
                  : () => runLocalAction(
                      context,
                      () => a.claimPlayerReward(r.claimId),
                    ),
              child: Text('${l.dailyClaim} · ${r.sourceId}'),
            ),
        ],
      ),
    );
  }

  String _missionName(BuildContext context, String id) {
    final l = context.l10n;
    return switch (id) {
      'journey' => l.dailyJourney,
      'stars' => l.dailyStars,
      'unassisted' => l.dailyUnassisted,
      'ships' => l.dailyShips,
      'obligations' => l.dailyCargo,
      'waves' => l.dailyWaves,
      'score' => l.dailyScore,
      'future' => l.dailyFuture,
      'linked' => l.dailyLinked,
      'consequence' => l.dailyConsequence,
      'balance' => l.dailyBalance,
      'transformation' => l.dailyTransformation,
      _ => l.dailyMissions,
    };
  }
}
