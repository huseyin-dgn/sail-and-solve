part of 'player_progression.dart';

abstract interface class DailyClock {
  DateTime now();
}

final class SystemDailyClock implements DailyClock {
  const SystemDailyClock();
  @override
  DateTime now() => DateTime.now().toUtc();
}

/// UTC is the development policy. The injected offset belongs to policy, never
/// to the host timezone. Changing it requires an explicit policy version.
final class DailyPolicy {
  DailyPolicy({
    this.version = 1,
    this.seed = 0,
    this.count = 3,
    this.offsetMinutes = 0,
    this.loginEnabled = false,
    this.resetStreakOnMiss = true,
    this.mode = RewardClaimMode.manual,
    Iterable<DailyTemplate>? catalog,
    RewardBundle? loginReward,
    Set<GameMode> modes = const {GameMode.journey, GameMode.endless},
  }) : modes = Set.unmodifiable(modes),
       catalog = List.unmodifiable(catalog ?? developmentCatalog),
       loginReward = loginReward ?? RewardBundle() {
    if (version < 1 ||
        seed < 0 ||
        seed > progressionMaximum ||
        count < 1 ||
        count > 12 ||
        offsetMinutes.abs() > 840 ||
        this.catalog.length > 128 ||
        this.catalog.map((e) => e.id).toSet().length != this.catalog.length) {
      throw ArgumentError('Invalid daily policy');
    }
  }
  final int version, count, offsetMinutes, seed;
  final bool loginEnabled, resetStreakOnMiss;
  final RewardClaimMode mode;
  final List<DailyTemplate> catalog;
  final Set<GameMode> modes;
  final RewardBundle loginReward;
  int period(DateTime time) =>
      (time.toUtc().millisecondsSinceEpoch + offsetMinutes * 60000) ~/ 86400000;
  DateTime end(int period) => DateTime.fromMillisecondsSinceEpoch(
    (period + 1) * 86400000 - offsetMinutes * 60000,
    isUtc: true,
  );
  static List<DailyTemplate> get developmentCatalog => [
    DailyTemplate('journey', PlayerMetric.journeyWins, 1),
    DailyTemplate('stars', PlayerMetric.stars, 3),
    DailyTemplate('unassisted', PlayerMetric.unassistedWins, 1),
    DailyTemplate('ships', PlayerMetric.ships, 3),
    DailyTemplate('obligations', PlayerMetric.obligations, 6),
    DailyTemplate(
      'waves',
      PlayerMetric.waves,
      2,
      endless: true,
      singleResult: true,
    ),
    DailyTemplate('score', null, 100, endless: true, singleResult: true),
    for (final m in [
      PlayerMetric.future,
      PlayerMetric.linked,
      PlayerMetric.consequence,
      PlayerMetric.balance,
      PlayerMetric.transformation,
    ])
      DailyTemplate(m.name, m, 1, mechanic: m),
  ];
}

final class DailyTemplate {
  DailyTemplate(
    this.id,
    this.metric,
    this.target, {
    this.version = 1,
    this.mechanic,
    this.endless = false,
    this.singleResult = false,
    RewardBundle? reward,
  }) : reward = reward ?? RewardBundle(xp: 10, currency: 3) {
    progressionId(id);
    if (target <= 0 || version <= 0) throw ArgumentError('Invalid mission');
    progressionNumber(target);
  }
  final String id;
  final PlayerMetric? metric, mechanic;
  final int version, target;
  final bool endless, singleResult;
  final RewardBundle reward;
  Map<String, Object?> toJson() => {
    'id': id,
    'version': version,
    'metric': metric?.name,
    'target': target,
    'mechanic': mechanic?.name,
    'endless': endless,
    'single': singleResult,
    'reward': reward.toJson(),
  };
  factory DailyTemplate.fromJson(Map m) => DailyTemplate(
    progressionId(m['id']),
    m['metric'] == null
        ? null
        : PlayerMetric.values.byName(m['metric'] as String),
    progressionNumber(m['target']),
    version: progressionNumber(m['version']),
    mechanic: m['mechanic'] == null
        ? null
        : PlayerMetric.values.byName(m['mechanic'] as String),
    endless: m['endless'] as bool,
    singleResult: m['single'] as bool,
    reward: RewardBundle.fromJson(m['reward'] as Map),
  );
}

final class DailyMission {
  const DailyMission(this.template, this.value);
  final DailyTemplate template;
  final int value;
  bool get complete => value >= template.target;
  double get ratio => value / template.target;
  String claimId(String owner, int period) =>
      '$owner/dailyMission/$period/${template.id}/${template.version}';
  Map<String, Object?> toJson() => {
    'template': template.toJson(),
    'value': value,
  };
  factory DailyMission.fromJson(Map m) {
    final t = DailyTemplate.fromJson(m['template'] as Map),
        v = progressionNumber(m['value']);
    if (v > t.target) throw ArgumentError('Mission progress');
    return DailyMission(t, v);
  }
}

/// Only current details are retained. Monotonic period high-water prevents old
/// days reopening. Earned rewards live in the existing durable reward ledger.
final class DailyProgress {
  DailyProgress({
    required this.owner,
    this.period = -1,
    this.policyVersion = 1,
    Iterable<DailyMission> missions = const [],
    this.lastLogin = -1,
    this.streak = 0,
    this.bestStreak = 0,
  }) : missions = List.unmodifiable(missions) {
    progressionId(owner);
    if (period < -1 ||
        period > 3650000 ||
        policyVersion <= 0 ||
        lastLogin > period ||
        lastLogin < -1 ||
        streak < 0 ||
        bestStreak < streak ||
        this.missions.length > 12 ||
        this.missions.map((m) => m.template.id).toSet().length !=
            this.missions.length) {
      throw ArgumentError('Invalid daily progress');
    }
  }
  final String owner;
  final int period, policyVersion, lastLogin, streak, bestStreak;
  final List<DailyMission> missions;
  DailyProgress copy({
    int? period,
    int? policyVersion,
    Iterable<DailyMission>? missions,
    int? lastLogin,
    int? streak,
    int? bestStreak,
  }) => DailyProgress(
    owner: owner,
    period: period ?? this.period,
    policyVersion: policyVersion ?? this.policyVersion,
    missions: missions ?? this.missions,
    lastLogin: lastLogin ?? this.lastLogin,
    streak: streak ?? this.streak,
    bestStreak: bestStreak ?? this.bestStreak,
  );
  Map<String, Object?> toJson() => {
    'schema': 1,
    'owner': owner,
    'period': period,
    'policy': policyVersion,
    'missions': missions.map((m) => m.toJson()).toList(),
    'login': lastLogin,
    'streak': streak,
    'best': bestStreak,
  };
  factory DailyProgress.fromJson(Object? value, String owner) {
    if (value == null) return DailyProgress(owner: owner);
    if (value is! Map || value['schema'] != 1 || value['owner'] != owner) {
      throw ArgumentError('Unreadable daily data');
    }
    return DailyProgress(
      owner: owner,
      period: value['period'] as int,
      policyVersion: value['policy'] as int,
      lastLogin: value['login'] as int,
      streak: progressionNumber(value['streak']),
      bestStreak: progressionNumber(value['best']),
      missions: (value['missions'] as List).map(
        (m) => DailyMission.fromJson(m as Map),
      ),
    );
  }
}

final class DailySettlement {
  const DailySettlement(this.daily, this.player);
  final DailyProgress daily;
  final PlayerProgression player;
}

final class DailyMissionEngine {
  const DailyMissionEngine(this.policy, this.progression);
  final DailyPolicy policy;
  final ProgressionPolicy progression;
  DailySettlement refresh(
    DailyProgress before,
    PlayerProgression player,
    DateTime now,
  ) {
    progression.validate(player);
    if (before.owner != player.profileId ||
        before.policyVersion > policy.version) {
      throw StateError('Daily owner/policy mismatch');
    }
    var next = before;
    // A stale daily fragment cannot reopen periods already represented by the
    // durable reward ledger. Whole-device backup rollback needs server trust.
    var highWater = before.period, lastLogin = before.lastLogin;
    final loginDays = <int>{};
    for (final reward in player.rewards.values) {
      if (reward.source != RewardSource.dailyLogin &&
          reward.source != RewardSource.dailyMission)
        continue;
      final day = int.tryParse(reward.sourceId.split('/').first);
      if (day == null || day < 0 || day > 3650000)
        throw StateError('Invalid daily reward period');
      if (day > highWater) highWater = day;
      if (reward.source == RewardSource.dailyLogin) {
        loginDays.add(day);
        if (day > lastLogin) lastLogin = day;
      }
    }
    if (highWater > before.period || lastLogin > before.lastLogin) {
      var streak = before.streak;
      if (lastLogin > before.lastLogin) {
        streak = policy.resetStreakOnMiss ? 0 : loginDays.length;
        if (policy.resetStreakOnMiss) {
          for (var day = lastLogin; loginDays.contains(day); day--) {
            streak++;
          }
        }
      }
      next = before.copy(
        period: highWater,
        lastLogin: lastLogin,
        streak: streak,
        bestStreak: streak > before.bestStreak ? streak : before.bestStreak,
        missions: highWater > before.period ? const [] : before.missions,
      );
    }
    final observed = policy.period(now);
    if (observed < 0 || observed > 3650000)
      throw ArgumentError('Unsupported daily date');
    if (observed > next.period) {
      final eligible = policy.catalog
          .where(
            (t) =>
                (t.endless
                    ? policy.modes.contains(GameMode.endless)
                    : [
                        PlayerMetric.journeyWins,
                        PlayerMetric.stars,
                        PlayerMetric.unassistedWins,
                      ].contains(t.metric)
                    ? policy.modes.contains(GameMode.journey)
                    : policy.modes.isNotEmpty) &&
                (t.mechanic == null ||
                    (player.statistics[t.mechanic] ?? 0) > 0),
          )
          .toList();
      int hash(String s) {
        var h = 17;
        for (final c in s.codeUnits) {
          h = (h * 31 + c) % 1000000007;
        }
        return h;
      }

      final seed =
          '${player.profileId}/$observed/${policy.version}/${policy.seed}';
      eligible.sort((a, b) {
        final d = hash('$seed/${a.id}').compareTo(hash('$seed/${b.id}'));
        return d == 0 ? a.id.compareTo(b.id) : d;
      });
      next = next.copy(
        period: observed,
        policyVersion: policy.version,
        missions: eligible.take(policy.count).map((t) => DailyMission(t, 0)),
      );
    }
    if (policy.loginEnabled &&
        observed >= next.period &&
        next.lastLogin < next.period) {
      final streak =
          next.lastLogin == next.period - 1 || !policy.resetStreakOnMiss
          ? next.streak + 1
          : 1;
      next = next.copy(
        lastLogin: next.period,
        streak: streak,
        bestStreak: streak > next.bestStreak ? streak : next.bestStreak,
      );
      final d = _ProgressionDraft(player, progression);
      _grant(
        d,
        RewardSource.dailyLogin,
        '${next.period}',
        progression
                .rewards[progression.sourceRewards[RewardSource.dailyLogin]]
                ?.bundle ??
            policy.loginReward,
        progression
                .rewards[progression.sourceRewards[RewardSource.dailyLogin]]
                ?.mode ??
            policy.mode,
      );
      d.chain(const {});
      player = d.finish('daily-login/${next.period}').after;
    }
    return DailySettlement(next, player);
  }

  /// Called only after an authorized nonduplicate terminal settlement. The
  /// delta is the existing engine's verified statistics, including lineage,
  /// undo barriers and compacted Endless metrics. No temporary taps count.
  DailySettlement settle(
    DailyProgress before,
    PlayerSettlement result,
    PlayerProgression previous,
    DateTime now,
  ) {
    if (result.duplicate) return DailySettlement(before, result.after);
    // A previously staged result never leaks into a later persisted day.
    if (policy.period(now) < before.period)
      return DailySettlement(before, result.after);
    final refreshed = refresh(before, result.after, now);
    final facts = <PlayerMetric, int>{};
    for (final m in PlayerMetric.values) {
      final a = result.after.statistics[m] ?? 0,
          b = previous.statistics[m] ?? 0;
      facts[m] = a > b ? a - b : 0;
    }
    final d = _ProgressionDraft(refreshed.player, progression);
    final missions = <DailyMission>[];
    for (final old in refreshed.daily.missions) {
      final t = old.template;
      final measured = t.endless && result.endlessResult == null
          ? 0
          : t.metric == null
          ? result.endlessResult?.score ?? 0
          : (t.singleResult
                ? result.endlessResult?.metrics[t.metric] ??
                      facts[t.metric] ??
                      0
                : facts[t.metric] ?? 0);
      final raw = t.singleResult
          ? (measured > old.value ? measured : old.value)
          : progressionAdd(old.value, measured);
      final next = DailyMission(t, raw > t.target ? t.target : raw);
      missions.add(next);
      if (next.complete)
        _grant(
          d,
          RewardSource.dailyMission,
          '${refreshed.daily.period}/${t.id}/${t.version}',
          t.reward,
          policy.mode,
        );
    }
    d.chain(const {});
    return DailySettlement(
      refreshed.daily.copy(missions: missions),
      d.finish('daily-settlement').after,
    );
  }

  void _grant(
    _ProgressionDraft d,
    RewardSource source,
    String sourceId,
    RewardBundle bundle,
    RewardClaimMode mode,
  ) {
    final key = d.claimKey(source, sourceId);
    if (d.rewards.containsKey(key)) return;
    if (d.rewards.length >= 4096) throw StateError('Reward ledger limit');
    final reward = PlayerReward(
      key,
      'daily-v${policy.version}',
      source,
      sourceId,
      bundle,
      mode,
      false,
      progression.version,
    );
    d.rewards[key] = reward;
    if (mode == RewardClaimMode.automatic) d.applyReward(reward);
  }
}

/// Projection of the existing daily ledger; dates use the configured offset.
final class DailyLoginView {
  DailyLoginView(
    DailyProgress daily,
    PlayerProgression player,
    DailyPolicy policy,
    DateTime now,
  ) : enabled = policy.loginEnabled,
      streak = daily.streak,
      lastRewardDate = daily.lastLogin < 0
          ? null
          : policy.end(daily.lastLogin - 1),
      nextEligibleDate = policy.end(
        daily.period < 0
            ? policy.period(now) - 1
            : daily.lastLogin < daily.period
            ? daily.period - 1
            : daily.lastLogin,
      ),
      clockRegressed = policy.period(now) < daily.period,
      reward = daily.lastLogin < 0
          ? null
          : player.rewards['${daily.owner}/dailyLogin/${daily.lastLogin}'];
  final bool enabled, clockRegressed;
  final int streak;
  final DateTime? lastRewardDate;
  final DateTime nextEligibleDate;
  final PlayerReward? reward;
  bool get claimable => enabled && reward != null && !reward!.claimed;
}
