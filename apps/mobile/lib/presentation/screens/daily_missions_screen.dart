import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/app_session.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../prototype/prototype_l10n.dart';
import '../widgets/harbor_stage.dart';
import '../widgets/harbor_support_page.dart';
import '../widgets/local_actions.dart';
import '../widgets/player_progression_widgets.dart';

enum PlayerRewardsTab { achievements, missions, login }

/// ART-21–23 share a presentation shell, not a second reward authority.
class DailyMissionsScreen extends StatefulWidget {
  const DailyMissionsScreen({
    this.initialTab = PlayerRewardsTab.missions,
    super.key,
  });
  final PlayerRewardsTab initialTab;
  @override
  State<DailyMissionsScreen> createState() => _DailyMissionsScreenState();
}

class _DailyMissionsScreenState extends State<DailyMissionsScreen>
    with WidgetsBindingObserver {
  AppSession? app;
  Object? error;
  bool busy = false;
  Timer? timer;
  late PlayerRewardsTab _tab = widget.initialTab;
  AchievementStatus? _filter;
  String? _owner;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Minute precision is enough for the countdown. Never tick an idle route
    // every frame, or write the save merely to refresh a displayed clock.
    timer = Timer.periodic(const Duration(minutes: 1), (_) {
      final a = app;
      if (!mounted ||
          a == null ||
          ModalRoute.of(context)?.isCurrent != true ||
          busy)
        return;
      try {
        if (a.dailyPolicy.period(a.dailyClock.now()) > a.dailyProgress.period) {
          refresh();
        } else if (_tab != PlayerRewardsTab.achievements) {
          setState(() {});
        }
      } catch (e) {
        setState(() => error = e);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = AppScope.of(context);
    final owner = current.journeyOwnerKey;
    if (!identical(app, current) || _owner != owner) {
      app = current;
      _owner = owner;
      _filter = null;
      error = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(app, current) && _owner == owner) refresh();
      });
    }
  }

  Future<void> refresh() async {
    final a = app;
    if (!mounted || busy || a == null || _owner == null) return;
    final owner = _owner;
    setState(() => busy = true);
    try {
      await a.refreshDaily();
      if (mounted && identical(app, a) && _owner == owner) error = null;
    } catch (e) {
      if (mounted && identical(app, a) && _owner == owner) error = e;
    } finally {
      if (mounted) {
        setState(() => busy = false);
        if (!identical(app, a) || _owner != owner) refresh();
      }
    }
  }

  Future<void> _claim(PlayerReward reward) async {
    final a = app;
    if (busy || a == null || _owner == null || a.journeyOwnerKey != _owner)
      return;
    final owner = _owner;
    // Recheck the live ledger: a displayed card is never a claim receipt.
    PlayerReward? live;
    try {
      live = a.playerProgression.rewards[reward.claimId];
    } catch (e) {
      setState(() => error = e);
      return;
    }
    if (live == null || live.claimed || live.mode != RewardClaimMode.manual)
      return;
    final claimId = live.claimId;
    setState(() => busy = true);
    try {
      await runLocalAction(context, () => a.claimPlayerReward(claimId));
    } finally {
      if (mounted) {
        setState(() => busy = false);
        if (!identical(app, a) || _owner != owner) refresh();
      }
    }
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

  bool get _tr => Localizations.localeOf(context).languageCode == 'tr';
  String _t(String tr, String en) => _tr ? tr : en;

  String _remaining(DateTime end, DateTime now) {
    final minutes = end.difference(now).inMinutes.clamp(0, 525600).toInt();
    return '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final a = AppScope.of(context), l = context.l10n;
    final titles = [
      l.progressAchievements,
      l.dailyMissions,
      _t('Günlük giriş ödülleri', 'Daily login rewards'),
    ];
    final icons = [
      Icons.emoji_events_rounded,
      Icons.assignment_turned_in_rounded,
      Icons.calendar_month_rounded,
    ];
    int? wallet;
    List<Widget> rows;
    try {
      final p = a.playerProgression;
      wallet = p.wallet.balance;
      rows = switch (_tab) {
        PlayerRewardsTab.achievements => _achievements(a, p),
        PlayerRewardsTab.missions => _missions(a, p),
        PlayerRewardsTab.login => _login(a, p),
      };
    } catch (_) {
      rows = [
        _Paper(
          child: Text(l.progressSaveError, style: const TextStyle(color: _ink)),
        ),
      ];
    }
    return Scaffold(
      backgroundColor: _navy,
      body: LayoutBuilder(
        builder: (context, viewport) => Center(
          child: SizedBox(
            width: harborStageWidth(viewport),
            child: Stack(
              fit: StackFit.expand,
              children: [
                const RepaintBoundary(child: _RewardBackdrop()),
                SafeArea(
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView.builder(
                          key: ValueKey('art21-23-scroll-${_tab.name}'),
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                          itemCount: rows.length + 1,
                          itemBuilder: (context, i) => i == 0
                              ? Column(
                                  children: [
                                    _RewardHeader(
                                      title: titles[_tab.index],
                                      icon: icons[_tab.index],
                                      emblem: _tab.name,
                                      wallet: wallet,
                                      onBack: () => Navigator.maybePop(context),
                                      onRefresh: busy ? null : refresh,
                                      tr: _tr,
                                    ),
                                    if (error != null)
                                      _Paper(
                                        child: Text(
                                          l.loadFailure,
                                          style: const TextStyle(color: _ink),
                                        ),
                                      ),
                                    if (busy)
                                      const Padding(
                                        padding: EdgeInsets.only(top: 6),
                                        child: LinearProgressIndicator(
                                          minHeight: 3,
                                          value: null,
                                        ),
                                      ),
                                    const SizedBox(height: 10),
                                  ],
                                )
                              : Padding(
                                  padding: const EdgeInsets.only(bottom: 7),
                                  child: rows[i - 1],
                                ),
                        ),
                      ),
                      _RewardNavigation(
                        tab: _tab,
                        tr: _tr,
                        onSelect: (value) {
                          if (_tab != value) setState(() => _tab = value);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _achievements(AppSession a, PlayerProgression p) {
    final l = context.l10n;
    final views = p.achievementViews(a.progressionPolicy);
    final definitions = {
      for (final d in a.progressionPolicy.catalog.definitions) d.id: d,
    };
    final rewards = <String, PlayerReward>{};
    for (final r in p.rewards.values) {
      if (r.source != RewardSource.achievement) continue;
      final previous = rewards[r.sourceId];
      if (previous == null || previous.claimed && !r.claimed)
        rewards[r.sourceId] = r;
    }
    final filtered = views
        .where((v) => _filter == null || v.status == _filter)
        .toList();
    return [
      _Paper(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 5,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              children: [
                for (final entry in <(AchievementStatus?, String)>[
                  (null, _t('Tümü', 'All')),
                  (
                    AchievementStatus.inProgress,
                    _t('Devam eden', 'In progress'),
                  ),
                  (AchievementStatus.completed, _t('Tamamlanan', 'Completed')),
                  (AchievementStatus.claimed, _t('Alınan', 'Claimed')),
                  (AchievementStatus.locked, _t('Kilitli', 'Locked')),
                ])
                  ChoiceChip(
                    key: ValueKey('art21-filter-${entry.$1?.name ?? 'all'}'),
                    selected: _filter == entry.$1,
                    onSelected: (_) => setState(() => _filter = entry.$1),
                    label: Text(entry.$2),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _filter == entry.$1 ? Colors.white : _ink,
                    ),
                    selectedColor: _navy,
                    backgroundColor: const Color(0xFFF5DBA8),
                    showCheckmark: false,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${_t('Tamamlanan başarım', 'Achievements completed')}: ${views.where((v) => v.unlocked).length} / ${views.length}',
              key: const ValueKey('art21-completed'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: _ink, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
      if (filtered.isEmpty)
        _Paper(
          child: Text(
            _t('Bu durumda başarım yok.', 'No achievements in this category.'),
            style: const TextStyle(color: _ink),
          ),
        ),
      for (final v in filtered)
        _achievementCard(v, definitions[v.id], rewards[v.id], a),
      _Paper(
        child: TextButton.icon(
          key: const ValueKey('art21-all-rewards'),
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) => HarborSupportPage(
                title: _t('Tüm ödüller ve kayıtlar', 'All rewards and records'),
                icon: Icons.card_giftcard_rounded,
                compactHeader: true,
                child: const PlayerProgressionPanel(
                  harborStyle: true,
                  showSummary: false,
                ),
              ),
            ),
          ),
          icon: const Icon(Icons.history_rounded, color: _navy),
          label: Text(
            _t('Tüm ödüller ve kayıtlar', 'All rewards and records'),
            style: const TextStyle(color: _navy, fontWeight: FontWeight.w800),
          ),
        ),
      ),
      // Preserve access to the shared manual reward ledger and record history.
      if (views.isEmpty)
        _Paper(
          child: Text(
            l.progressDevelopment,
            style: const TextStyle(color: _ink),
          ),
        ),
    ];
  }

  Widget _achievementCard(
    AchievementView v,
    AchievementDefinition? definition,
    PlayerReward? reward,
    AppSession a,
  ) {
    final l = context.l10n;
    final bundle = v.hidden
        ? null
        : reward?.bundle ??
              a.progressionPolicy.rewards[definition?.rewardId]?.bundle;
    final category = v.hidden ? null : definition?.category;
    final status = switch (v.status) {
      AchievementStatus.locked => _t('Kilitli', 'Locked'),
      AchievementStatus.inProgress => _t('Devam ediyor', 'In progress'),
      AchievementStatus.completed => l.dailyComplete,
      AchievementStatus.claimed => l.progressClaimed,
    };
    return _RewardCard(
      key: ValueKey('art21-achievement-${v.id}'),
      icon: v.hidden ? Icons.lock_rounded : _categoryIcon(category),
      asset: v.hidden ? null : _categoryAsset(category),
      title: v.hidden
          ? l.progressHidden
          : l.progressAchievementName(v.titleKey!),
      detail: v.hidden
          ? null
          : l.progressAchievementDescription(v.descriptionKey!),
      value: v.value,
      target: v.target,
      status: status,
      completed: v.unlocked,
      muted: v.hidden,
      reward: bundle,
      claimKey: reward == null ? null : ValueKey('claim-${reward.claimId}'),
      claimLabel: l.progressClaim,
      onClaim:
          !busy &&
              !v.hidden &&
              v.claimable &&
              reward != null &&
              !reward.claimed &&
              reward.mode == RewardClaimMode.manual
          ? () => _claim(reward)
          : null,
      tr: _tr,
    );
  }

  List<Widget> _missions(AppSession a, PlayerProgression p) {
    final l = context.l10n, d = a.dailyProgress;
    final current = {for (final m in d.missions) m.claimId(d.owner, d.period)};
    final done = d.missions.where((m) => m.complete).length;
    return [
      _Paper(
        child: Column(
          children: [
            Text(
              _t('Görevler yenileniyor', 'Missions renew in'),
              style: const TextStyle(color: _ink, fontWeight: FontWeight.w800),
            ),
            Text(
              d.period < 0
                  ? '—'
                  : _remaining(a.dailyPolicy.end(d.period), a.dailyClock.now()),
              key: const ValueKey('art22-countdown'),
              style: const TextStyle(
                color: Color(0xFF137744),
                fontWeight: FontWeight.w900,
                fontSize: 23,
              ),
            ),
            Text(
              l.dailySettlementNotice,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _ink, fontSize: 11),
            ),
          ],
        ),
      ),
      for (final m in d.missions)
        _missionCard(m, p.rewards[m.claimId(d.owner, d.period)]),
      _Paper(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _t('Günlük görev ilerlemesi', 'Daily mission progress'),
              style: const TextStyle(color: _ink, fontWeight: FontWeight.w800),
            ),
            _ProgressTrack(value: done, target: d.missions.length),
          ],
        ),
      ),
      ..._pastRewards(p, RewardSource.dailyMission, current),
    ];
  }

  Widget _missionCard(DailyMission m, PlayerReward? reward) {
    final l = context.l10n;
    return _RewardCard(
      key: ValueKey('art22-mission-${m.template.id}'),
      icon: _missionIcon(m.template.id),
      asset: m.template.id == 'ships'
          ? 'ship.webp'
          : m.template.id == 'obligations'
          ? 'container.webp'
          : null,
      title: _missionName(context, m.template.id),
      value: m.value,
      target: m.template.target,
      status: reward?.claimed == true
          ? l.dailyClaimed
          : m.complete
          ? l.dailyComplete
          : l.dailyProgress,
      completed: m.complete,
      reward: reward?.bundle ?? m.template.reward,
      claimKey: reward == null ? null : ValueKey('claim-${reward.claimId}'),
      claimLabel: l.dailyClaim,
      onClaim:
          !busy &&
              reward != null &&
              !reward.claimed &&
              reward.mode == RewardClaimMode.manual
          ? () => _claim(reward)
          : null,
      tr: _tr,
    );
  }

  List<Widget> _pastRewards(
    PlayerProgression p,
    RewardSource source,
    Set<String> excluded,
  ) {
    final l = context.l10n;
    final past = p.rewards.values
        .where(
          (r) =>
              r.source == source && !r.claimed && !excluded.contains(r.claimId),
        )
        .toList();
    return [
      if (past.isNotEmpty)
        _Paper(
          child: Text(
            _t('Önceki kazanılmış ödüller', 'Earlier earned rewards'),
            style: const TextStyle(color: _ink, fontWeight: FontWeight.w800),
          ),
        ),
      for (final r in past)
        _RewardCard(
          key: ValueKey('art23-past-${r.claimId}'),
          icon: Icons.card_giftcard_rounded,
          title: source == RewardSource.dailyLogin
              ? _t('Giriş ödülü', 'Login reward')
              : _t('Görev ödülü', 'Mission reward'),
          status: l.dailyComplete,
          completed: true,
          reward: r.bundle,
          claimLabel: l.dailyClaim,
          claimKey: ValueKey('claim-${r.claimId}'),
          onClaim: !busy && r.mode == RewardClaimMode.manual
              ? () => _claim(r)
              : null,
          tr: _tr,
        ),
    ];
  }

  List<Widget> _login(AppSession a, PlayerProgression p) {
    final l = context.l10n, login = a.dailyLogin, reward = login.reward;
    final d = a.dailyProgress;
    return [
      _Paper(
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _LoginStat(
                    label: l.dailyStreak,
                    value: '${login.streak}',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _LoginStat(
                    label: _t('En iyi seri', 'Best streak'),
                    value: '${d.bestStreak}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (login.enabled)
              Text(
                '${_t('Sonraki uygun giriş', 'Next eligible login')}: ${_remaining(login.nextEligibleDate, a.dailyClock.now())}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _ink),
              ),
            if (login.clockRegressed)
              Text(
                _t(
                  'Cihaz tarihi geri alınmış. Kayıtlı gün korunuyor.',
                  'Device clock moved backwards. Saved day is preserved.',
                ),
                style: const TextStyle(color: _ink),
                textAlign: TextAlign.center,
              ),
            if (!login.enabled)
              Text(
                _t(
                  'Giriş ödülleri henüz etkin değil.',
                  'Login rewards are not enabled yet.',
                ),
                key: const ValueKey('art23-disabled'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
          ],
        ),
      ),
      _Paper(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _t('7 günlük seri takibi', '7-day streak tracker'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: _ink, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, box) {
                final largeText =
                    MediaQuery.textScalerOf(context).scale(12) > 18;
                final columns = largeText
                    ? 2
                    : box.maxWidth >= 320
                    ? 4
                    : 3;
                final width = (box.maxWidth - (columns - 1) * 6) / columns;
                return Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var i = 1; i <= 7; i++)
                      SizedBox(
                        width: width,
                        child: _LoginDay(
                          day: i,
                          reached: login.enabled && login.streak >= i,
                          next: login.enabled && login.streak + 1 == i,
                          tr: _tr,
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Text(
              _t(
                'Takvim seri ilerlemesini gösterir; ayrı günlük veya 7. gün ödülü vaat etmez.',
                'The calendar tracks streak progress; it does not promise separate day or day-seven rewards.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: _ink, fontSize: 11),
            ),
          ],
        ),
      ),
      if (login.enabled && reward != null)
        _RewardCard(
          key: const ValueKey('art23-current-reward'),
          icon: Icons.card_giftcard_rounded,
          title: _t('Mevcut giriş ödülü', 'Current login reward'),
          status: reward.claimed ? l.dailyClaimed : l.dailyComplete,
          completed: true,
          reward: reward.bundle,
          claimLabel: l.dailyClaim,
          claimKey: ValueKey('claim-${reward.claimId}'),
          onClaim:
              !busy && login.claimable && reward.mode == RewardClaimMode.manual
              ? () => _claim(reward)
              : null,
          tr: _tr,
        ),
      if (login.enabled && reward == null)
        _Paper(
          child: Text(
            _t(
              'Henüz alınabilir giriş ödülü yok.',
              'No login reward available yet.',
            ),
            style: const TextStyle(color: _ink),
          ),
        ),
      // An older earned reward remains valid even if the policy is disabled.
      ..._pastRewards(p, RewardSource.dailyLogin, {
        if (login.enabled && reward != null) reward.claimId,
      }),
    ];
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

const _navy = Color(0xFF0C3555);
const _ink = Color(0xFF15334B);
const _gold = Color(0xFFDFA94D);
const _cream = Color(0xFFFFECCC);

IconData _categoryIcon(AchievementCategory? category) => switch (category) {
  AchievementCategory.stars => Icons.star_rounded,
  AchievementCategory.ports => Icons.anchor_rounded,
  AchievementCategory.cargo => Icons.inventory_2_rounded,
  AchievementCategory.ships => Icons.directions_boat_rounded,
  AchievementCategory.endless => Icons.all_inclusive_rounded,
  AchievementCategory.future => Icons.hourglass_bottom,
  AchievementCategory.consequence => Icons.hub_rounded,
  AchievementCategory.linked => Icons.link_rounded,
  AchievementCategory.balance => Icons.balance_rounded,
  AchievementCategory.transformation => Icons.swap_horiz_rounded,
  AchievementCategory.playerLevel => Icons.workspace_premium_rounded,
  _ => Icons.emoji_events_rounded,
};
String? _categoryAsset(AchievementCategory? category) => switch (category) {
  AchievementCategory.cargo => 'container.webp',
  AchievementCategory.ships => 'ship.webp',
  AchievementCategory.ports => 'anchor.webp',
  AchievementCategory.journey => 'compass.webp',
  _ => null,
};
IconData _missionIcon(String id) => switch (id) {
  'stars' => Icons.star_rounded,
  'ships' => Icons.directions_boat_rounded,
  'obligations' => Icons.inventory_2_rounded,
  'future' => Icons.hourglass_bottom,
  'linked' => Icons.link_rounded,
  'balance' => Icons.balance_rounded,
  'consequence' => Icons.hub_rounded,
  'transformation' => Icons.swap_horiz_rounded,
  'score' => Icons.emoji_events_rounded,
  'waves' => Icons.waves_rounded,
  _ => Icons.explore_rounded,
};

class _RewardBackdrop extends StatelessWidget {
  const _RewardBackdrop();
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Image.asset(
        'assets/art/voyage_full_scene.webp',
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        filterQuality: FilterQuality.low,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => const ColoredBox(color: _navy),
      ),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x120C3555), Color(0x990C3555), Color(0xDF063449)],
            stops: [0, .45, 1],
          ),
        ),
      ),
    ],
  );
}

class _RewardHeader extends StatelessWidget {
  const _RewardHeader({
    required this.title,
    required this.icon,
    required this.emblem,
    required this.wallet,
    required this.onBack,
    required this.onRefresh,
    required this.tr,
  });
  final String title, emblem;
  final IconData icon;
  final int? wallet;
  final VoidCallback onBack;
  final VoidCallback? onRefresh;
  final bool tr;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          _CircleAction(
            icon: Icons.arrow_back_rounded,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: onBack,
          ),
          const Expanded(child: Center(child: HarborPageLogo(height: 54))),
          _CircleAction(
            icon: Icons.refresh_rounded,
            tooltip: tr ? 'Yenile' : 'Refresh',
            onPressed: onRefresh,
          ),
        ],
      ),
      const SizedBox(height: 3),
      Align(
        alignment: Alignment.centerRight,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _navy,
            border: Border.all(color: _gold),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Wrap(
              spacing: 5,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Icon(
                  Icons.monetization_on_rounded,
                  color: Color(0xFFFFD76B),
                  size: 19,
                ),
                Text(
                  wallet == null ? '—' : '$wallet',
                  key: const ValueKey('art21-23-wallet'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      SizedBox(
        height: 80,
        width: 176,
        child: Image.asset(
          'assets/art/player_rewards_$emblem.webp',
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) =>
              Center(child: _Medallion(icon: icon, size: 70)),
        ),
      ),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF246789), _navy, Color(0xFF08243E)],
          ),
          border: Border.all(color: _gold, width: 2),
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(color: Color(0x55132C40), offset: Offset(0, 3)),
          ],
        ),
        child: Column(
          children: [
            Text(
              title,
              key: const ValueKey('art21-23-title'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _cream,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(width: 28, child: Divider(color: _gold)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.anchor_rounded, size: 16, color: _gold),
                ),
                SizedBox(width: 28, child: Divider(color: _gold)),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: _navy,
      border: Border.all(color: _gold, width: 1.5),
      shape: BoxShape.circle,
    ),
    child: IconButton(
      icon: Icon(icon, color: onPressed == null ? Colors.white38 : _cream),
      tooltip: tooltip,
      onPressed: onPressed,
    ),
  );
}

class _Medallion extends StatelessWidget {
  const _Medallion({
    required this.icon,
    this.asset,
    this.size = 54,
    this.muted = false,
  });
  final IconData icon;
  final String? asset;
  final double size;
  final bool muted;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(child: CustomPaint(painter: _MedalPainter(muted))),
        Padding(
          padding: EdgeInsets.all(size * .20),
          child: asset == null
              ? Icon(
                  icon,
                  color: muted
                      ? const Color(0xFFE1DFD8)
                      : const Color(0xFFFFD572),
                  size: size * .51,
                  shadows: const [
                    Shadow(color: Color(0xAA052238), offset: Offset(0, 2)),
                  ],
                )
              : Image.asset(
                  'assets/art/$asset',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.low,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) =>
                      Icon(icon, size: size * .48, color: _gold),
                ),
        ),
      ],
    ),
  );
}

class _MedalPainter extends CustomPainter {
  const _MedalPainter(this.muted);
  final bool muted;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    final outline = Path()
      ..moveTo(c.dx, 2)
      ..lineTo(size.width - 4, r * .48)
      ..lineTo(size.width - 4, r * 1.45)
      ..quadraticBezierTo(
        size.width * .78,
        size.height - 4,
        c.dx,
        size.height - 2,
      )
      ..quadraticBezierTo(size.width * .22, size.height - 4, 4, r * 1.45)
      ..lineTo(4, r * .48)
      ..close();
    final rect = Offset.zero & size;
    canvas.drawPath(
      outline,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: muted
              ? const [Color(0xFFAAA79B), Color(0xFF565B5D)]
              : const [Color(0xFFFFE4A0), Color(0xFFA66C24), Color(0xFFFFD471)],
        ).createShader(rect),
    );
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(.85);
    canvas.translate(-c.dx, -c.dy);
    canvas.drawPath(
      outline,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: muted
              ? const [Color(0xFF777C7B), Color(0xFF4B5358)]
              : const [Color(0xFF2979A0), Color(0xFF092A49)],
        ).createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MedalPainter oldDelegate) =>
      oldDelegate.muted != muted;
}

class _Paper extends StatelessWidget {
  const _Paper({required this.child, this.highlight = false});
  final Widget child;
  final bool highlight;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: highlight
              ? const [Color(0xFFFFF6D9), Color(0xFFF4D290)]
              : const [Color(0xFFFFF4E0), Color(0xFFEBD6AF)],
        ),
        border: Border.all(
          color: highlight ? const Color(0xFFFFD16A) : const Color(0xFFCDA46C),
          width: highlight ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(15),
        boxShadow: const [
          BoxShadow(color: Color(0x44102B3F), offset: Offset(0, 2)),
        ],
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: _ink),
        child: child,
      ),
    ),
  );
}

class _ProgressTrack extends StatelessWidget {
  const _ProgressTrack({required this.value, required this.target});
  final int value, target;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 5),
      ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: LinearProgressIndicator(
          value: target <= 0 ? 0 : (value / target).clamp(0.0, 1.0).toDouble(),
          minHeight: 9,
          color: target > 0 && value >= target
              ? const Color(0xFF238448)
              : const Color(0xFF16799A),
          backgroundColor: const Color(0xFFC8BDA9),
        ),
      ),
      const SizedBox(height: 3),
      Text(
        '$value / $target',
        textAlign: TextAlign.right,
        style: const TextStyle(
          color: _ink,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    ],
  );
}

class _RewardCard extends StatelessWidget {
  const _RewardCard({
    required this.icon,
    required this.title,
    required this.status,
    required this.completed,
    required this.tr,
    required this.claimLabel,
    this.detail,
    this.asset,
    this.value,
    this.target,
    this.reward,
    this.onClaim,
    this.claimKey,
    this.muted = false,
    super.key,
  });
  final IconData icon;
  final String title, status, claimLabel;
  final String? asset, detail;
  final int? value, target;
  final bool completed, muted, tr;
  final RewardBundle? reward;
  final VoidCallback? onClaim;
  final Key? claimKey;
  @override
  Widget build(BuildContext context) {
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _ink,
            fontSize: 15,
            fontWeight: FontWeight.w900,
          ),
        ),
        if (detail != null) ...[
          const SizedBox(height: 3),
          Text(detail!, style: const TextStyle(color: _ink, fontSize: 12)),
        ],
        if (value != null && target != null)
          _ProgressTrack(value: value!, target: target!),
        Text(
          status,
          style: TextStyle(
            color: completed
                ? const Color(0xFF12663E)
                : const Color(0xFF56606B),
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
    final award = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (reward != null) _RewardBundleView(bundle: reward!, tr: tr),
        if (onClaim != null) ...[
          const SizedBox(height: 5),
          FilledButton(
            key: claimKey,
            onPressed: onClaim,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF157642),
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 44),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: _gold),
              ),
            ),
            child: Text(
              claimLabel,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
        ],
      ],
    );
    return _Paper(
      highlight: onClaim != null,
      child: LayoutBuilder(
        builder: (context, box) {
          final split =
              box.maxWidth >= 305 &&
              MediaQuery.textScalerOf(context).scale(12) <= 15;
          final main = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Medallion(icon: icon, asset: asset, muted: muted),
              const SizedBox(width: 9),
              Expanded(child: body),
            ],
          );
          return split && (reward != null || onClaim != null)
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: main),
                    const SizedBox(width: 8),
                    SizedBox(width: 104, child: award),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    main,
                    if (reward != null || onClaim != null) ...[
                      const SizedBox(height: 7),
                      award,
                    ],
                  ],
                );
        },
      ),
    );
  }
}

class _RewardBundleView extends StatelessWidget {
  const _RewardBundleView({required this.bundle, required this.tr});
  final RewardBundle bundle;
  final bool tr;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0x55D5AA5F),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Padding(
      padding: const EdgeInsets.all(6),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 7,
        runSpacing: 4,
        children: [
          if (bundle.currency > 0)
            _RewardAmount(
              icon: Icons.monetization_on_rounded,
              label: '${bundle.currency}',
            ),
          if (bundle.xp > 0)
            _RewardAmount(icon: Icons.star_rounded, label: '${bundle.xp} XP'),
          for (final e in bundle.rights.entries)
            if (e.value > 0)
              Text(
                '${PrototypeL10n(context).assistance(e.key)} ×${e.value}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
          if (bundle.references.isNotEmpty)
            Text(
              tr
                  ? 'Ek ödül: ${bundle.references.length}'
                  : 'Extra rewards: ${bundle.references.length}',
              style: const TextStyle(color: _ink, fontSize: 11),
            ),
          if (bundle.currency == 0 &&
              bundle.xp == 0 &&
              bundle.rights.values.every((v) => v == 0) &&
              bundle.references.isEmpty)
            Text(
              tr ? 'Ek ödül yok' : 'No extra reward',
              style: const TextStyle(color: _ink, fontSize: 11),
            ),
        ],
      ),
    ),
  );
}

class _RewardAmount extends StatelessWidget {
  const _RewardAmount({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: const Color(0xFFB77A17), size: 18),
      const SizedBox(width: 3),
      Flexible(
        child: Text(
          label,
          style: const TextStyle(
            color: _ink,
            fontWeight: FontWeight.w900,
            fontSize: 12,
          ),
        ),
      ),
    ],
  );
}

class _LoginStat extends StatelessWidget {
  const _LoginStat({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: _ink,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
      Text(
        value,
        style: const TextStyle(
          color: _navy,
          fontSize: 27,
          fontWeight: FontWeight.w900,
        ),
      ),
    ],
  );
}

class _LoginDay extends StatelessWidget {
  const _LoginDay({
    required this.day,
    required this.reached,
    required this.next,
    required this.tr,
  });
  final int day;
  final bool reached, next, tr;
  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey('art23-day-$day'),
    padding: const EdgeInsets.all(6),
    decoration: BoxDecoration(
      color: next ? const Color(0xFFFFDA87) : const Color(0xFFF0DDBB),
      border: Border.all(
        color: next ? const Color(0xFFB87B17) : const Color(0xFFC7AB7C),
        width: next ? 2 : 1,
      ),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      children: [
        Text(
          tr ? '$day. Gün' : 'Day $day',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _ink,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 5),
        Icon(
          reached
              ? Icons.check_circle_rounded
              : next
              ? Icons.calendar_today_rounded
              : Icons.lock_outline_rounded,
          size: 29,
          color: reached
              ? const Color(0xFF157642)
              : next
              ? const Color(0xFFAA731C)
              : const Color(0xFF737D82),
        ),
        const SizedBox(height: 5),
        Text(
          reached
              ? (tr ? 'Giriş yapıldı' : 'Logged in')
              : next
              ? (tr ? 'Sıradaki' : 'Next')
              : '—',
          textAlign: TextAlign.center,
          style: const TextStyle(color: _ink, fontSize: 10),
        ),
      ],
    ),
  );
}

class _RewardNavigation extends StatelessWidget {
  const _RewardNavigation({
    required this.tab,
    required this.tr,
    required this.onSelect,
  });
  final PlayerRewardsTab tab;
  final bool tr;
  final ValueChanged<PlayerRewardsTab> onSelect;
  @override
  Widget build(BuildContext context) {
    final labels = tr
        ? ['Başarımlar', 'Görevler', 'Günlük ödül']
        : ['Achievements', 'Missions', 'Daily reward'];
    const icons = [
      Icons.emoji_events_rounded,
      Icons.assignment_turned_in_rounded,
      Icons.card_giftcard_rounded,
    ];
    return Material(
      color: const Color(0xFF53321C),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFB77940), Color(0xFF6F4528), Color(0xFF422A1C)],
          ),
          border: Border(top: BorderSide(color: _gold, width: 2)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 7, 6, 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              for (final value in PlayerRewardsTab.values)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Semantics(
                      selected: tab == value,
                      child: OutlinedButton(
                        key: ValueKey('art21-23-tab-${value.name}'),
                        onPressed: () => onSelect(value),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: tab == value
                              ? const Color(0xFF135C83)
                              : const Color(0xFF233B4B),
                          foregroundColor: _cream,
                          side: BorderSide(
                            color: tab == value
                                ? const Color(0xFFFFD76B)
                                : const Color(0xFF9B825F),
                            width: tab == value ? 2 : 1,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 3,
                            vertical: 6,
                          ),
                          minimumSize: const Size(44, 55),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              icons[value.index],
                              color: tab == value
                                  ? const Color(0xFFFFD46B)
                                  : _cream,
                              size: 24,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              labels[value.index],
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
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
