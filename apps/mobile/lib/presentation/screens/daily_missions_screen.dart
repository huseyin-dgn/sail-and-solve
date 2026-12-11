import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../application/app_session.dart';
import '../app_scope.dart';
import '../localization.dart';
import '../prototype/prototype_l10n.dart';
import '../widgets/harbor_final_art.dart';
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
        child: Wrap(
          spacing: 5,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            for (final entry in <(AchievementStatus?, String)>[
              (null, _t('Tümü', 'All')),
              (AchievementStatus.inProgress, _t('Devam eden', 'In progress')),
              (AchievementStatus.completed, _t('Tamamlanan', 'Completed')),
              (AchievementStatus.claimed, _t('Alınan', 'Claimed')),
              (AchievementStatus.locked, _t('Kilitli', 'Locked')),
            ])
              DecoratedBox(
                decoration: HarborFinalPalette.frame(
                  _filter == entry.$1
                      ? HarborFinalPalette.blue
                      : HarborFinalPalette.paper,
                  radius: 22,
                  shadow: _filter == entry.$1,
                ),
                child: ChoiceChip(
                  key: ValueKey('art21-filter-${entry.$1?.name ?? 'all'}'),
                  selected: _filter == entry.$1,
                  onSelected: (_) => setState(() => _filter = entry.$1),
                  label: Text(entry.$2, textAlign: TextAlign.center),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: _filter == entry.$1 ? _cream : _ink,
                  ),
                  selectedColor: Colors.transparent,
                  backgroundColor: Colors.transparent,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  showCheckmark: false,
                ),
              ),
          ],
        ),
      ),
      HarborFinalFrame(
        radius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
        child: Text(
          '${_t('Tamamlanan başarım', 'Achievements completed')}: ${views.where((v) => v.unlocked).length} / ${views.length}',
          key: const ValueKey('art21-completed'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _cream,
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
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
      HarborFinalFrame(
        radius: 18,
        padding: const EdgeInsets.all(9),
        child: Column(
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                const Icon(
                  Icons.timer_outlined,
                  color: HarborFinalPalette.gold,
                  size: 25,
                ),
                Text(
                  _t('Görevler yenileniyor', 'Missions renew in'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: HarborFinalPalette.cream,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                DecoratedBox(
                  decoration: HarborFinalPalette.frame(
                    HarborFinalPalette.yellow,
                    radius: 20,
                    shadow: false,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 5,
                    ),
                    child: Text(
                      d.period < 0
                          ? '—'
                          : _remaining(
                              a.dailyPolicy.end(d.period),
                              a.dailyClock.now(),
                            ),
                      key: const ValueKey('art22-countdown'),
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w900,
                        fontSize: 23,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              l.dailySettlementNotice,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: HarborFinalPalette.cream,
                fontSize: 11,
              ),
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
      showUnavailableClaim: true,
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
                    icon: Icons.event_available_rounded,
                    label: l.dailyStreak,
                    value: '${login.streak}',
                  ),
                ),
                Container(width: 1, height: 58, color: const Color(0xFFCDA46C)),
                Expanded(
                  child: _LoginStat(
                    icon: Icons.emoji_events_rounded,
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
              style: const TextStyle(
                color: _ink,
                fontWeight: FontWeight.w900,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, box) {
                final largeText =
                    MediaQuery.textScalerOf(context).scale(12) > 16;
                final columns = largeText || box.maxWidth < 252 ? 2 : 4;
                final width = (box.maxWidth - (columns - 1) * 6) / columns;
                return Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 8,
                  children: [
                    for (var i = 1; i <= 7; i++)
                      SizedBox(
                        width: columns == 4 && i == 7 ? 2 * width + 6 : width,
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
            const SizedBox(height: 10),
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
        KeyedSubtree(
          key: const ValueKey('art23-current-reward'),
          child: _Paper(
            highlight: !reward.claimed && login.claimable,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _t('Mevcut giriş ödülü', 'Current login reward'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                _RewardBundleView(bundle: reward.bundle, tr: _tr),
                const SizedBox(height: 8),
                HarborFinalButton(
                  actionKey:
                      !reward.claimed &&
                          login.claimable &&
                          reward.mode == RewardClaimMode.manual
                      ? ValueKey('claim-${reward.claimId}')
                      : null,
                  label: reward.claimed ? l.dailyClaimed : l.dailyClaim,
                  icon: reward.claimed
                      ? Icons.check_circle_rounded
                      : Icons.card_giftcard_rounded,
                  colors: HarborFinalPalette.yellow,
                  foreground: _ink,
                  onPressed:
                      !busy &&
                          !reward.claimed &&
                          login.claimable &&
                          reward.mode == RewardClaimMode.manual
                      ? () => _claim(reward)
                      : null,
                ),
              ],
            ),
          ),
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
          HarborFinalCircle(
            icon: Icons.arrow_back_rounded,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: onBack,
          ),
          const Expanded(child: Center(child: HarborPageLogo(height: 56))),
          HarborFinalCircle(
            icon: Icons.refresh_rounded,
            tooltip: tr ? 'Yenile' : 'Refresh',
            onPressed: onRefresh,
          ),
        ],
      ),
      Align(
        alignment: Alignment.centerRight,
        child: HarborFinalFrame(
          radius: 22,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Wrap(
            spacing: 5,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Icon(
                Icons.monetization_on_rounded,
                color: HarborFinalPalette.gold,
                size: 21,
              ),
              Text(
                wallet == null ? '—' : '$wallet',
                key: const ValueKey('art21-23-wallet'),
                style: const TextStyle(
                  color: _cream,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
      Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 42),
            child: SizedBox(
              width: double.infinity,
              child: HarborFinalFrame(
                radius: 27,
                padding: const EdgeInsets.fromLTRB(10, 28, 10, 8),
                child: Column(
                  children: [
                    Text(
                      title,
                      key: const ValueKey('art21-23-title'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _cream,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        height: 1.12,
                        shadows: [
                          Shadow(
                            color: Color(0xAA001A2B),
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Divider(
                            color: HarborFinalPalette.gold,
                            thickness: 2,
                            indent: 28,
                            endIndent: 8,
                          ),
                        ),
                        Icon(
                          Icons.anchor_rounded,
                          color: HarborFinalPalette.gold,
                          size: 22,
                        ),
                        Flexible(
                          child: Divider(
                            color: HarborFinalPalette.gold,
                            thickness: 2,
                            indent: 8,
                            endIndent: 28,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox(
                width: 176,
                height: 78,
                child: Image.asset(
                  'assets/art/final_rewards_$emblem.webp',
                  fit: BoxFit.contain,
                  cacheWidth: 350,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) =>
                      Center(child: _Medallion(icon: icon, size: 66)),
                ),
              ),
            ),
          ),
        ],
      ),
    ],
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
    child: HarborFinalFrame(
      colors: highlight
          ? const [Color(0xFFFFF8DF), Color(0xFFFFEBC0), Color(0xFFF4D290)]
          : HarborFinalPalette.paper,
      radius: 18,
      padding: const EdgeInsets.all(8),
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
      const SizedBox(height: 6),
      HarborFinalProgress(
        value: target <= 0 ? 0 : (value / target).clamp(0.0, 1.0).toDouble(),
        complete: target > 0 && value >= target,
      ),
      const SizedBox(height: 3),
      Text(
        '$value / $target',
        textAlign: TextAlign.right,
        style: const TextStyle(
          color: _ink,
          fontSize: 12,
          fontWeight: FontWeight.w900,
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
    this.showUnavailableClaim = false,
    super.key,
  });
  final IconData icon;
  final String title, status, claimLabel;
  final String? asset, detail;
  final int? value, target;
  final bool completed, muted, tr, showUnavailableClaim;
  final RewardBundle? reward;
  final VoidCallback? onClaim;
  final Key? claimKey;
  @override
  Widget build(BuildContext context) {
    final showClaim = onClaim != null || (showUnavailableClaim && !completed);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _ink,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        if (detail != null) ...[
          const SizedBox(height: 3),
          Text(detail!, style: const TextStyle(color: _ink, fontSize: 13)),
        ],
        if (value != null && target != null)
          _ProgressTrack(value: value!, target: target!),
        const SizedBox(height: 3),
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
        if (showClaim) ...[
          const SizedBox(height: 5),
          HarborFinalButton(
            actionKey: onClaim == null ? null : claimKey,
            label: claimLabel,
            onPressed: onClaim,
            colors: HarborFinalPalette.green,
            fontSize: 12,
            height: 42,
          ),
        ],
      ],
    );
    return _Paper(
      highlight: onClaim != null,
      child: LayoutBuilder(
        builder: (context, box) {
          final split =
              box.maxWidth >= 310 &&
              MediaQuery.textScalerOf(context).scale(12) <= 15;
          final main = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Medallion(icon: icon, asset: asset, muted: muted, size: 56),
              const SizedBox(width: 9),
              Expanded(child: body),
            ],
          );
          return split && (reward != null || showClaim)
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: main),
                    const SizedBox(width: 8),
                    SizedBox(width: 106, child: award),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    main,
                    if (reward != null || showClaim) ...[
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(3),
    child: Wrap(
      alignment: WrapAlignment.center,
      spacing: 5,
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
  );
}

class _RewardAmount extends StatelessWidget {
  const _RewardAmount({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: HarborFinalPalette.frame(
      HarborFinalPalette.yellow,
      radius: 15,
      shadow: false,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: const Color(0xFF9D6815), size: 18),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _ink,
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _LoginStat extends StatelessWidget {
  const _LoginStat({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Column(
      children: [
        Icon(icon, color: _navy, size: 30),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _ink,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          value,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _navy,
            fontSize: 29,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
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
    padding: const EdgeInsets.all(3),
    decoration: HarborFinalPalette.frame(
      reached
          ? const [Color(0xFFF4FFE2), Color(0xFFD9EFB5)]
          : next
          ? HarborFinalPalette.yellow
          : HarborFinalPalette.paper,
      radius: 14,
      shadow: next,
      edge: reached
          ? const Color(0xFF238448)
          : next
          ? HarborFinalPalette.gold
          : const Color(0xFFC7AB7C),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xAAFFFFFF)),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
        child: Column(
          children: [
            Text(
              tr ? '$day. Gün' : 'Day $day',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _ink,
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 7),
            Icon(
              reached
                  ? Icons.check_circle_rounded
                  : next
                  ? Icons.calendar_today_rounded
                  : Icons.lock_outline_rounded,
              size: 31,
              color: reached
                  ? const Color(0xFF157642)
                  : next
                  ? _navy
                  : const Color(0xFF737D82),
            ),
            const SizedBox(height: 6),
            Text(
              reached
                  ? (tr ? 'Giriş yapıldı' : 'Logged in')
                  : next
                  ? (tr ? 'Sıradaki' : 'Next')
                  : (tr ? 'Kilitli' : 'Locked'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _ink,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(7, 3, 7, 5),
      child: Material(
        type: MaterialType.transparency,
        child: HarborFinalFrame(
          colors: const [
            Color(0xFFD7A35B),
            Color(0xFF946137),
            Color(0xFF6B442D),
          ],
          radius: 20,
          padding: const EdgeInsets.all(3),
          child: Row(
            children: [
              for (final value in PlayerRewardsTab.values)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Semantics(
                      selected: tab == value,
                      child: DecoratedBox(
                        decoration: HarborFinalPalette.frame(
                          tab == value
                              ? const [
                                  Color(0xFF168DB7),
                                  Color(0xFF075978),
                                  Color(0xFF034360),
                                ]
                              : HarborFinalPalette.blue,
                          radius: 15,
                          shadow: tab == value,
                          edge: tab == value
                              ? HarborFinalPalette.gold
                              : const Color(0xFFB99157),
                        ),
                        child: OutlinedButton(
                          key: ValueKey('art21-23-tab-${value.name}'),
                          onPressed: () => onSelect(value),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            foregroundColor: _cream,
                            side: const BorderSide(color: Color(0x66FFF1C8)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 3,
                              vertical: 7,
                            ),
                            minimumSize: const Size(44, 56),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                icons[value.index],
                                color: tab == value
                                    ? HarborFinalPalette.gold
                                    : _cream,
                                size: 25,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                labels[value.index],
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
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
    );
  }
}
