import 'dart:convert';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import 'audio_service.dart';
import 'form_rules.dart';
import 'harbor_session.dart';
import 'local_app_data.dart';
import 'local_app_store.dart';

part 'online_local_data.dart';
part 'store_local_data.dart';
part 'player_feature_data.dart';

class AppSession extends ChangeNotifier {
  AppSession({
    required LocalAppStore store,
    this.audio,
    ProgressionPolicy? progressionPolicy,
    DailyPolicy? dailyPolicy,
    this.dailyClock = const SystemDailyClock(),
  }) : _store = store,
       progressionPolicy = progressionPolicy ?? ProgressionPolicy.development(),
       _fixedDailyPolicy = dailyPolicy;
  final GameAudioService? audio;
  final ProgressionPolicy progressionPolicy;
  final DailyPolicy? _fixedDailyPolicy;
  DailyPolicy _defaultDailyPolicy = DailyPolicy();
  DailyPolicy get dailyPolicy => _fixedDailyPolicy ?? _defaultDailyPolicy;
  RemoteConfig _remoteConfig = RemoteConfig.bundled;
  RemoteConfig get remoteConfig => _remoteConfig;

  // Only the next daily period uses the new count; the saved mission templates,
  // reward identities, UTC epoch and policy version are never rewritten.
  void setRemoteConfig(RemoteConfig next) {
    if (_disposed || identical(next, _remoteConfig)) return;
    _remoteConfig = next;
    if (_fixedDailyPolicy == null &&
        _defaultDailyPolicy.count != next.dailyCount) {
      _defaultDailyPolicy = DailyPolicy(count: next.dailyCount);
    }
    notifyListeners();
  }

  final DailyClock dailyClock;
  DailyProgress get dailyProgress {
    final owner = journeyOwnerKey;
    if (owner == null || _data.dailyProfiles.containsKey('_unreadable'))
      throw StateError('Daily data unavailable');
    return DailyProgress.fromJson(_data.dailyProfiles[owner], owner);
  }

  LocalAppData _withDaily(LocalAppData data, DailySettlement value) =>
      _withPlayer(
        data.copyWith(
          dailyProfiles: Map.unmodifiable({
            ...data.dailyProfiles,
            value.daily.owner: value.daily.toJson(),
          }),
        ),
        value.player,
      );
  Future<void> refreshDaily() {
    final owner = journeyOwnerKey,
        epoch = _identityEpoch,
        now = dailyClock.now();
    return _update((data) {
      if (owner == null || owner != journeyOwnerKey || epoch != _identityEpoch)
        throw StateError('Daily owner changed');
      final next = DailyMissionEngine(
        dailyPolicy,
        progressionPolicy,
      ).refresh(dailyProgress, playerProgression, now);
      if (identical(next.daily, dailyProgress) &&
          identical(next.player, playerProgression))
        return data;
      return _withDaily(data, next);
    });
  }

  LocalAppData _settleDaily(
    LocalAppData data,
    PlayerSettlement result,
    DateTime now, {
    required void Function(PlayerSettlement) onSettled,
  }) {
    if (result.duplicate) {
      onSettled(result);
      return data;
    }
    final daily = DailyMissionEngine(
      dailyPolicy,
      progressionPolicy,
    ).settle(dailyProgress, result, result.before, now);
    final after = daily.player;
    // Result presentation must describe the entire atomic commit, including
    // automatic daily rewards and levels unlocked by their XP.
    onSettled(
      PlayerSettlement(
        result.before,
        after,
        progressionPolicy.curve.award(
          transactionId: result.xpAward.transactionId,
          profileId: after.profileId,
          source: result.xpAward.source,
          previous: result.before.xp,
          amount: after.xp - result.before.xp,
        ),
        List.unmodifiable(
          after.achievements.entries
              .where(
                (e) =>
                    e.value.unlocked &&
                    result.before.achievements[e.key]?.unlocked != true,
              )
              .map((e) => e.key),
        ),
        List.unmodifiable(
          after.rewards.keys.where(
            (id) => !result.before.rewards.containsKey(id),
          ),
        ),
        result.newRecords,
        endlessResult: result.endlessResult,
      ),
    );
    return _withDaily(data, daily);
  }

  Object? _progressionRaw;
  String? _progressionOwner;
  PlayerProgression? _progressionCache;
  XpView? _xpCache;
  final Expando<PlayerProgression> _playerModels = Expando<PlayerProgression>();
  XpView get playerXp {
    playerProgression;
    return _xpCache!;
  }

  PlayerProgression get playerProgression {
    final owner = journeyOwnerKey;
    if (owner == null) throw StateError('No progression owner');
    if (_data.playerProfiles.containsKey('_unreadable'))
      throw StateError('Unreadable progression data');
    final raw = _data.playerProfiles[owner];
    if (_progressionOwner == owner &&
        identical(raw, _progressionRaw) &&
        _progressionCache != null)
      return _progressionCache!;
    final value = raw == null
        ? PlayerProgression.initial(
            owner,
            progressionPolicy,
            completeHistory:
                _data.journeyProfiles[owner] == null &&
                (_data.endlessProfiles[owner] == null ||
                    _data.endlessProfiles[owner] is Map &&
                        (_data.endlessProfiles[owner]
                                as Map)['playerProgression'] ==
                            true),
          )
        : (raw is Map ? _playerModels[raw] : null) ??
              PlayerProgression.fromJson(raw, owner, progressionPolicy);
    _progressionOwner = owner;
    _progressionRaw = raw;
    _progressionCache = value;
    _xpCache = progressionPolicy.curve.view(value.xp);
    return value;
  }

  LocalAppData _withPlayer(LocalAppData data, PlayerProgression value) {
    data = _trackLevelNotice(data, value);
    final encoded = Map<String, Object?>.unmodifiable(value.toJson());
    _playerModels[encoded] = value;
    return data.copyWith(
      playerProfiles: Map.unmodifiable({
        ...data.playerProfiles,
        value.profileId: encoded,
      }),
    );
  }

  final LocalAppStore _store;
  LocalAppData _data = const LocalAppData();
  bool _firstInstallation = false;
  bool get introductionRequired {
    final marker = _data.extraFields['introduction'];
    return !_data.onboardingComplete &&
        (_firstInstallation ||
            marker is Map &&
                marker['version'] == 1 &&
                marker['completed'] == false);
  }

  Future<void> beginIntroduction() => _update(
    (data) => data.copyWith(
      extraFields: {
        ...data.extraFields,
        'introduction': {'version': 1, 'completed': false},
      },
    ),
  );
  Future<void> _tail = Future.value();
  bool _disposed = false;
  int _identityEpoch = 0;
  int _endlessGeneration = 0;
  int _journeyGeneration = 0;
  bool _readBlocked = false;
  String? get journeyOwnerKey =>
      profile == null ? null : '${isGuest ? "guest" : "local"}/${profile!.id}';
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  bool get isGuest => _data.isGuest;
  PlayerProfile? get profile => _data.profile;
  AppPreferences get preferences => _data.preferences;
  bool get onboardingComplete => _data.onboardingComplete;

  Future<void> load() {
    final operation = _tail.then((_) async {
      try {
        final raw = await _store.read();
        _firstInstallation = raw == null || raw.isEmpty;
        if (raw != null && raw.isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is! Map || decoded['version'] != 1)
            throw const JourneyDataException('unsupportedAppSchema');
        }
        _data = LocalAppData.decode(raw);
        _readBlocked = false;
        _identityEpoch++;
      } catch (_) {
        _readBlocked = true;
        rethrow;
      }
      audio?.configure(_data.preferences);
      if (!_disposed) notifyListeners();
    });
    _tail = operation.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return operation.then((_) async {
      if (journeyOwnerKey != null && dailyPolicy.loginEnabled)
        await refreshDaily();
    });
  }

  // Serialize mutations, calculate from the latest state, and publish only
  // after storage succeeds. Failed writes never claim a successful save.
  Future<void> _update(
    LocalAppData Function(LocalAppData) change, {
    bool remove = false,
    VoidCallback? onCommitted,
  }) {
    final operation = _tail.then((_) async {
      if (_readBlocked && !remove)
        throw StateError('Unreadable local data is write protected');
      final next = change(_data);
      if (identical(next, _data) && !remove) return;
      if (remove) {
        await _store.remove();
      } else {
        await _store.write(next.encode());
      }
      if (next.profile?.id != _data.profile?.id ||
          next.isGuest != _data.isGuest)
        _identityEpoch++;
      if (remove) _readBlocked = false;
      final previousOwner = journeyOwnerKey;
      PlayerProgression? previous;
      if (audio != null && previousOwner != null) {
        try {
          previous = playerProgression;
        } catch (_) {
          /* Audio never blocks a committed save. */
        }
      }
      _data = next;
      audio?.configure(next.preferences);
      try {
        if (previousOwner != journeyOwnerKey) {
          audio?.endSession();
        } else if (previous != null && journeyOwnerKey != null) {
          final current = playerProgression;
          if (current.highestLevel > previous.highestLevel)
            audio?.play(AudioCue.levelUp, haptic: HapticCue.success);
          if (current.achievements.entries.any(
            (e) =>
                e.value.unlocked &&
                previous!.achievements[e.key]?.unlocked != true,
          ))
            audio?.play(AudioCue.achievement);
          if (current.rewards.entries.any(
            (e) => e.value.claimed && previous!.rewards[e.key]?.claimed != true,
          ))
            audio?.play(AudioCue.reward);
          if (current.rewards.entries.any(
            (e) =>
                e.value.source == RewardSource.dailyMission &&
                !previous!.rewards.containsKey(e.key),
          ))
            audio?.play(AudioCue.daily);
          if ((current.statistics[PlayerMetric.stars] ?? 0) >
              (previous.statistics[PlayerMetric.stars] ?? 0))
            audio?.play(AudioCue.stars);
          if (current.records.toString() != previous.records.toString())
            audio?.play(AudioCue.record);
        }
      } catch (_) {
        /* Presentation feedback cannot invalidate persistence. */
      }
      onCommitted?.call();
      if (!_disposed) notifyListeners();
    });
    _tail = operation.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return operation;
  }

  Future<void> startGuest() =>
      _update(
        (data) => data.copyWith(
          isGuest: true,
          profile: data.profile ?? PlayerProfile.create(),
        ),
      ).then((_) async {
        if (dailyPolicy.loginEnabled) await refreshDaily();
      });
  Future<void> endGuest() => _update((data) => data.copyWith(isGuest: false));
  Future<void> updateName(String name) {
    if (FormRules.name(name) != null)
      throw ArgumentError('Geçersiz kullanıcı adı');
    return _update(
      (data) =>
          data.copyWith(profile: data.profile!.copyWith(name: name.trim())),
    );
  }

  Future<void> updateAvatar(PlayerAvatar avatar) => _update(
    (data) => data.copyWith(profile: data.profile!.copyWith(avatar: avatar)),
  );
  Future<void> updatePreferences(
    AppPreferences Function(AppPreferences) change,
  ) => _update((data) => data.copyWith(preferences: change(data.preferences)));
  Future<void> completeOnboarding() => _update(
    (data) => data.copyWith(
      onboardingComplete: true,
      extraFields: {
        ...data.extraFields,
        'introduction': {'version': 1, 'completed': true},
      },
    ),
  );
  Future<void> resetSettings() =>
      _update((data) => data.copyWith(preferences: const AppPreferences()));
  Future<void> resetProfile() => _update((data) {
    _requireNoPendingHints(data);
    return LocalAppData(
      profile: data.isGuest ? PlayerProfile.create() : null,
      isGuest: data.isGuest,
      preferences: data.preferences,
      onboardingComplete: data.onboardingComplete,
      journeyProfiles: data.journeyProfiles,
      endlessProfiles: data.endlessProfiles,
      playerProfiles: data.playerProfiles,
      dailyProfiles: data.dailyProfiles,
      extraFields: data.extraFields,
    );
  });
  JourneyProgress journeyProgress(JourneyCampaign campaign) {
    if (_data.journeyProfiles.containsKey('_unreadable'))
      throw const JourneyDataException('corruptProgress');
    final owner = journeyOwnerKey;
    final profiles = _data.journeyProfiles[owner];
    final raw = profiles is Map ? profiles[campaign.id.value] : null;
    if (profiles != null && profiles is! Map)
      throw const JourneyDataException('corruptProfileProgress');
    final progress = raw == null
        ? JourneyProgress(
            campaignId: campaign.id,
            campaignVersion: campaign.version,
          )
        : JourneyProgress.fromJson(raw);
    campaign.validateProgress(progress);
    return progress;
  }

  JourneyLaunch beginJourney(JourneyCampaign campaign, EntityId levelId) {
    if (journeyOwnerKey == null) throw StateError('No local Journey owner');
    final attempt = campaign.begin(
      journeyProgress(campaign),
      levelId,
      EntityId('journey-${PlayerProfile.create().id}'),
    );
    return JourneyLaunch._(
      journeyOwnerKey!,
      _identityEpoch,
      ++_journeyGeneration,
      attempt,
    );
  }

  bool ownsJourney(JourneyLaunch launch) =>
      !_disposed &&
      launch.ownerKey == journeyOwnerKey &&
      launch.epoch == _identityEpoch &&
      launch.generation == _journeyGeneration;
  Future<PlayerSettlement> saveJourney(
    JourneyLaunch launch,
    GameState terminal,
  ) async {
    final result = launch.attempt.finish(terminal);
    final dailyTime = launch.settlementTime ??= dailyClock.now();
    late PlayerSettlement settlement;
    await _update((data) {
      if (!ownsJourney(launch))
        throw StateError('Journey profile/session owner changed');
      final campaign = launch.attempt.campaign;
      final progress = journeyProgress(campaign);
      final next = progress.record(campaign, result);
      settlement = PlayerProgressionEngine(progressionPolicy)
          .journey(playerProgression, launch.attempt, terminal, progress);
      if (identical(next, progress) && settlement.duplicate) return data;
      final old = data.journeyProfiles[launch.ownerKey];
      final campaigns = old is Map
          ? Map<String, Object?>.from(old)
          : <String, Object?>{};
      return _settleDaily(
        _withPlayer(
          data.copyWith(
            journeyProfiles: Map.unmodifiable({
              ...data.journeyProfiles,
              launch.ownerKey: Map.unmodifiable({
                ...campaigns,
                campaign.id.value: next.toJson(),
              }),
            }),
          ),
          settlement.after,
        ),
        settlement,
        dailyTime,
        onSettled: (value) => settlement = value,
      );
    });
    return settlement;
  }

  EndlessOwnerLease beginEndless({bool resume = false}) {
    final owner = journeyOwnerKey;
    if (owner == null) throw StateError('No local Endless owner');
    final old = _data.endlessProfiles[owner];
    final eligible = !resume || old is Map && old['playerProgression'] == true;
    return EndlessOwnerLease._(
      owner,
      _identityEpoch,
      ++_endlessGeneration,
      eligible,
    );
  }

  bool ownsEndless(EndlessOwnerLease lease) =>
      !_disposed &&
      journeyOwnerKey == lease.ownerKey &&
      _identityEpoch == lease.epoch &&
      lease.generation == _endlessGeneration;
  Object? get endlessSnapshot {
    if (_data.endlessProfiles.containsKey('_unreadable'))
      throw const EndlessSnapshotException('corruptProfiles');
    return _data.endlessProfiles[journeyOwnerKey];
  }

  Map<String, Object?> _playerEndlessSnapshot(
    EndlessOwnerLease lease,
    EndlessJournal journal,
  ) => Map.unmodifiable({
    ...journal.snapshot(lease.ownerKey),
    'playerProgression': lease.progressionEligible,
  });

  bool stagedTerminal(EndlessJournal journal) =>
      journal.state.runtime.ended ||
      journal.state.status == GameSessionStatus.lost;

  Future<PlayerSettlement?> saveEndless(
    EndlessOwnerLease lease,
    EndlessJournal journal,
  ) async {
    if (journal.transactionPending)
      throw StateError('Retry save after purchase');
    // Freeze the snapshot and facts together before the queued asynchronous write.
    final dailyTime = stagedTerminal(journal)
        ? lease.settlementTime ??= dailyClock.now()
        : dailyClock.now();
    final staged = journal.fork(),
        snapshot = _playerEndlessSnapshot(lease, staged);
    PlayerSettlement? settlement;
    await _update((data) {
      if (!ownsEndless(lease)) throw StateError('Endless owner changed');
      var next = data.copyWith(
        endlessProfiles: Map.unmodifiable({
          ...data.endlessProfiles,
          lease.ownerKey: snapshot,
        }),
      );
      if (lease.progressionEligible &&
          staged.state.runtime.endlessIssue == null &&
          (staged.state.runtime.ended ||
              staged.state.status == GameSessionStatus.lost)) {
        settlement = PlayerProgressionEngine(progressionPolicy)
            .endless(playerProgression, staged);
        next = _settleDaily(
          _withPlayer(next, settlement!.after),
          settlement!,
          dailyTime,
          onSettled: (value) => settlement = value,
        );
      }
      return next;
    });
    return settlement;
  }

  Future<PlayerSettlement> claimPlayerReward(String claimId) async {
    final owner = journeyOwnerKey, epoch = _identityEpoch;
    late PlayerSettlement result;
    await _update((data) {
      if (owner == null || owner != journeyOwnerKey || epoch != _identityEpoch)
        throw StateError('Reward owner changed');
      result = PlayerProgressionEngine(progressionPolicy)
          .claim(playerProgression, claimId);
      return result.duplicate ? data : _withPlayer(data, result.after);
    });
    return result;
  }

  Future<void> purchaseEndlessService(
    EndlessOwnerLease lease,
    HarborSession harbor,
    String serviceId,
  ) async {
    final service = progressionPolicy.services[serviceId],
        journal = harbor.endlessJournal;
    if (service == null ||
        !service.enabled ||
        journal == null ||
        !service.modes.contains(harbor.state.mode) ||
        service.kind != AssistanceKind.hint ||
        !ownsEndless(lease) ||
        !harbor.beginEconomy())
      throw StateError('Service unavailable');
    Object token;
    try {
      token = journal.beginTransaction();
    } catch (_) {
      harbor.endEconomy();
      rethrow;
    }
    final before = harbor.state, staged = journal.fork();
    try {
      if (before.runtime.paidHints >= service.purchaseLimit)
        throw StateError('Service purchase limit');
      final applied = staged.execute(
        UseAssistance(
          sessionId: before.sessionId,
          expectedVersion: before.version,
          kind: service.kind,
          purchased: true,
          areaId: harbor.interactionAreaId,
        ),
        activeElapsedMilliseconds: harbor.economyElapsed,
      );
      if (!applied.isApplied) throw StateError('Service domain grant rejected');
      final id = 'purchase/${journal.runId}/${before.runtime.paidHints + 1}';
      await _update(
        (data) {
          if (!ownsEndless(lease) || !identical(harbor.state, before))
            throw StateError('Stale service owner/session');
          final p = playerProgression;
          if (p.processedResults.contains(id))
            throw StateError('Service already processed');
          final draft = _stagePurchase(p, service, id);
          return _withPlayer(
            data.copyWith(
              endlessProfiles: Map.unmodifiable({
                ...data.endlessProfiles,
                lease.ownerKey: _playerEndlessSnapshot(lease, staged),
              }),
            ),
            draft,
          );
        },
        onCommitted: () {
          journal.adopt(staged, before, transaction: token);
          harbor.commitEconomy(applied);
        },
      );
    } finally {
      journal.endTransaction(token);
      harbor.endEconomy();
    }
  }

  PlayerProgression _stagePurchase(
    PlayerProgression p,
    EconomyService service,
    String id,
  ) {
    // The pure Core transaction keeps the wallet/entitlement authority centralized.
    return PlayerProgressionEngine(progressionPolicy)
        .purchase(p, service.id, id);
  }

  Future<void> migratePlayerPolicy(ProgressionPolicy previousPolicy) {
    final owner = journeyOwnerKey, epoch = _identityEpoch;
    return _update((data) {
      if (owner == null || owner != journeyOwnerKey || epoch != _identityEpoch)
        throw StateError('Migration owner changed');
      final old = PlayerProgression.fromJson(
        data.playerProfiles[owner],
        owner,
        previousPolicy,
      );
      return _withPlayer(
        data,
        PlayerProgressionEngine(progressionPolicy).migrate(old, previousPolicy),
      );
    });
  }

  void _requireNoPendingHints(LocalAppData data) {
    final online = data.extraFields['online'];
    if (online is Map &&
        online['hintPending'] is Map &&
        (online['hintPending'] as Map).isNotEmpty) {
      throw StateError(
        'Recover pending server hints before clearing local data',
      );
    }
  }

  Future<void> clearAll() => _update((data) {
    _requireNoPendingHints(data);
    return const LocalAppData();
  }, remove: true);
}

final class JourneyLaunch {
  JourneyLaunch._(this.ownerKey, this.epoch, this.generation, this.attempt);
  final String ownerKey;
  final int epoch, generation;
  final JourneyAttempt attempt;
  DateTime? settlementTime;
}

final class EndlessOwnerLease {
  EndlessOwnerLease._(
    this.ownerKey,
    this.epoch,
    this.generation,
    this.progressionEligible,
  );
  final String ownerKey;
  final int epoch, generation;
  final bool progressionEligible;
  DateTime? settlementTime;
}
