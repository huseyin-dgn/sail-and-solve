import 'dart:convert';

import '../entities/journey.dart';
import '../modes/game_mode.dart';
import '../rules/game_engine.dart';
import 'achievements.dart';
import 'economy.dart';
import 'scoring.dart';
import 'xp.dart';

part 'progression_policy.dart';
part 'progression_engine.dart';
part 'daily_missions.dart';
part 'mode_statistics.dart';

enum RewardClaimMode { automatic, manual }

enum RewardSource {
  firstCompletion,
  starImprovement,
  replay,
  port,
  playerLevel,
  achievement,
  endless,
  personalRecord,
  dailyMission,
  dailyLogin,
}

final class RewardBundle {
  RewardBundle({
    this.xp = 0,
    this.currency = 0,
    Map<AssistanceKind, int> rights = const {},
    Iterable<String> references = const [],
  }) : rights = Map.unmodifiable(rights),
       references = List.unmodifiable(references) {
    progressionNumber(xp);
    progressionNumber(currency);
    for (final n in this.rights.values) {
      progressionNumber(n);
    }
    for (final ref in this.references) {
      progressionId(ref);
    }
    if (this.references.length > 16) throw ArgumentError('Reward references');
  }
  final int xp, currency;
  final Map<AssistanceKind, int> rights;
  final List<String> references;
  Map<String, Object?> toJson() => {
    'xp': xp,
    'currency': currency,
    'rights': {for (final e in rights.entries) e.key.name: e.value},
    'references': references,
  };
  factory RewardBundle.fromJson(Map m) => RewardBundle(
    xp: progressionNumber(m['xp']),
    currency: progressionNumber(m['currency']),
    rights: {
      for (final e in (m['rights'] as Map).entries)
        AssistanceKind.values.byName(e.key as String): progressionNumber(
          e.value,
        ),
    },
    references: (m['references'] as List).map(progressionId),
  );
}

final class RewardDefinition {
  RewardDefinition(
    this.id,
    this.bundle, {
    this.mode = RewardClaimMode.automatic,
  }) {
    progressionId(id);
  }
  final String id;
  final RewardBundle bundle;
  final RewardClaimMode mode;
}

final class PlayerReward {
  const PlayerReward(
    this.claimId,
    this.definitionId,
    this.source,
    this.sourceId,
    this.bundle,
    this.mode,
    this.claimed,
    this.policyVersion,
  );
  final String claimId, definitionId, sourceId;
  final RewardSource source;
  final RewardBundle bundle;
  final RewardClaimMode mode;
  final bool claimed;
  final int policyVersion;
  PlayerReward claim() => PlayerReward(
    claimId,
    definitionId,
    source,
    sourceId,
    bundle,
    mode,
    true,
    policyVersion,
  );
  Map<String, Object?> toJson() => {
    'id': claimId,
    'definition': definitionId,
    'source': source.name,
    'sourceId': sourceId,
    'bundle': bundle.toJson(),
    'mode': mode.name,
    'claimed': claimed,
    'policy': policyVersion,
  };
  factory PlayerReward.fromJson(Map m) {
    if (m['claimed'] is! bool) throw ArgumentError('Invalid claim');
    return PlayerReward(
      progressionId(m['id']),
      progressionId(m['definition']),
      RewardSource.values.byName(m['source'] as String),
      progressionId(m['sourceId']),
      RewardBundle.fromJson(m['bundle'] as Map),
      RewardClaimMode.values.byName(m['mode'] as String),
      m['claimed'] as bool,
      progressionNumber(m['policy']),
    );
  }
}

/// Immutable per-owner aggregate, published only by the application's queued
/// durable-write boundary. Level itself is always derived from XP and policy.
final class PlayerProgression {
  PlayerProgression({
    required this.profileId,
    required this.policyId,
    required this.policyVersion,
    required this.policySignature,
    required this.xpPolicyId,
    required this.xpPolicyVersion,
    this.xp = 0,
    this.highestLevel = 1,
    required this.wallet,
    Map<PlayerMetric, int> statistics = const {},
    Map<String, AchievementProgress> achievements = const {},
    Map<String, PlayerReward> rewards = const {},
    Iterable<String> processedResults = const [],
    Map<AssistanceKind, int> rights = const {},
    Iterable<EndlessPlayerResult> recent = const [],
    Iterable<EndlessPlayerResult> best = const [],
    Map<String, Map<PersonalRecordKind, EndlessPlayerResult>> records =
        const {},
    this.journeyStatistics = const ModeStatistics(),
    this.endlessStatistics = const ModeStatistics(),
    this.sequence = 0,
  }) : statistics = Map.unmodifiable(statistics),
       achievements = Map.unmodifiable(achievements),
       rewards = Map.unmodifiable(rewards),
       processedResults = Set.unmodifiable(processedResults),
       rights = Map.unmodifiable(rights),
       recent = List.unmodifiable(recent),
       best = List.unmodifiable(best),
       records = Map.unmodifiable({
         for (final e in records.entries)
           e.key: Map<PersonalRecordKind, EndlessPlayerResult>.unmodifiable(
             e.value,
           ),
       }) {
    progressionId(profileId);
    progressionId(policyId);
    progressionId(xpPolicyId);
    for (final n in [
      policyVersion,
      xpPolicyVersion,
      xp,
      highestLevel,
      sequence,
      ...this.statistics.values,
      ...this.rights.values,
    ]) {
      progressionNumber(n);
    }
    if (policySignature.isEmpty ||
        policySignature.length > 128000 ||
        highestLevel < 1 ||
        highestLevel > 4096 ||
        policyVersion == 0 ||
        xpPolicyVersion == 0 ||
        wallet.profileId != profileId ||
        this.processedResults.length > 4096 ||
        this.rewards.length > 4096 ||
        this.achievements.length > 512 ||
        this.recent.length > 100 ||
        this.best.length > 100 ||
        this.records.length > 32)
      throw ArgumentError('Progression limits');
    for (final id in this.processedResults) {
      progressionId(id);
    }
    for (final r in [
      ...this.recent,
      ...this.best,
      ...this.records.values.expand((e) => e.values),
    ]) {
      if (r.profileId != profileId) throw ArgumentError('Cross-profile result');
    }
  }
  factory PlayerProgression.initial(
    String profileId,
    ProgressionPolicy policy, {
    bool completeHistory = true,
  }) => PlayerProgression(
    profileId: profileId,
    journeyStatistics: ModeStatistics(completeHistory: completeHistory),
    endlessStatistics: ModeStatistics(completeHistory: completeHistory),
    policyId: policy.id,
    policyVersion: policy.version,
    policySignature: policy.signature,
    xpPolicyId: policy.curve.id,
    xpPolicyVersion: policy.curve.version,
    wallet: PlayerWallet(
      profileId: profileId,
      balance: policy.startingCurrency,
      earned: policy.startingCurrency,
      policyVersion: policy.economyVersion,
    ),
  );
  final String profileId, policyId, xpPolicyId, policySignature;
  final int policyVersion, xpPolicyVersion, xp, highestLevel, sequence;
  final PlayerWallet wallet;
  final ModeStatistics journeyStatistics, endlessStatistics;
  final Map<PlayerMetric, int> statistics;
  final Map<String, AchievementProgress> achievements;
  final Map<String, PlayerReward> rewards;
  final Set<String> processedResults;
  final Map<AssistanceKind, int> rights;
  final List<EndlessPlayerResult> recent, best;
  final Map<String, Map<PersonalRecordKind, EndlessPlayerResult>> records;
  List<AchievementView> achievementViews(ProgressionPolicy policy) =>
      List.unmodifiable([
        for (final d in policy.catalog.definitions)
          AchievementView(
            d,
            achievements[d.id] ?? const AchievementProgress(0, null),
            dependenciesMet:
                d.enabled &&
                d.dependencies.every(
                  (id) => achievements[id]?.unlocked == true,
                ),
            claimable: rewards.values.any(
              (r) =>
                  r.source == RewardSource.achievement &&
                  r.sourceId == d.id &&
                  !r.claimed,
            ),
            claimed: rewards.values.any(
              (r) =>
                  r.source == RewardSource.achievement &&
                  r.sourceId == d.id &&
                  r.claimed,
            ),
          ),
      ]);
  List<EndlessPlayerResult> recentFor({
    String? comparisonKey,
    int? scoreVersion,
  }) => List.unmodifiable(
    recent.where(
      (r) =>
          (comparisonKey == null || r.comparisonKey == comparisonKey) &&
          (scoreVersion == null || r.policyVersion == scoreVersion),
    ),
  );
  List<EndlessPlayerResult> bestFor(String comparisonKey) => List.unmodifiable(
    {
      for (final r in best.where((r) => r.comparisonKey == comparisonKey))
        r.id: r,
      if (records[comparisonKey]?[PersonalRecordKind.score] case final r?)
        r.id: r,
    }.values.toList()..sort(
      (a, b) => a.score != b.score
          ? b.score.compareTo(a.score)
          : a.id.compareTo(b.id),
    ),
  );
  Map<String, Object?> toJson() => {
    'schema': 1,
    'profile': profileId,
    'policy': policyId,
    'policyVersion': policyVersion,
    'policySignature': policySignature,
    'xpPolicy': xpPolicyId,
    'xpVersion': xpPolicyVersion,
    'xp': xp,
    'highestLevel': highestLevel,
    'sequence': sequence,
    'wallet': wallet.toJson(),
    'journeyStatistics': journeyStatistics.toJson(),
    'endlessStatistics': endlessStatistics.toJson(),
    'statistics': {for (final e in statistics.entries) e.key.name: e.value},
    'achievements': {
      for (final e in achievements.entries) e.key: e.value.toJson(),
    },
    'rewards': {for (final e in rewards.entries) e.key: e.value.toJson()},
    'processed': processedResults.toList(),
    'rights': {for (final e in rights.entries) e.key.name: e.value},
    'recent': recent.map((r) => r.toJson()).toList(),
    'best': best.map((r) => r.toJson()).toList(),
    'records': {
      for (final e in records.entries)
        e.key: {for (final r in e.value.entries) r.key.name: r.value.toJson()},
    },
  };
  factory PlayerProgression.fromJson(
    Object? value,
    String profileId,
    ProgressionPolicy policy,
  ) {
    if (value is! Map || value['schema'] != 1 || value['profile'] != profileId)
      throw ArgumentError('Invalid progression schema/owner');
    final p = PlayerProgression(
      profileId: profileId,
      policyId: progressionId(value['policy']),
      policyVersion: progressionNumber(value['policyVersion']),
      policySignature: value['policySignature'] as String,
      xpPolicyId: progressionId(value['xpPolicy']),
      xpPolicyVersion: progressionNumber(value['xpVersion']),
      xp: progressionNumber(value['xp']),
      highestLevel: progressionNumber(value['highestLevel']),
      sequence: progressionNumber(value['sequence']),
      wallet: PlayerWallet.fromJson(value['wallet'] as Map),
      journeyStatistics: ModeStatistics.fromJson(value['journeyStatistics']),
      endlessStatistics: ModeStatistics.fromJson(value['endlessStatistics']),
      statistics: {
        for (final e in (value['statistics'] as Map).entries)
          PlayerMetric.values.byName(e.key as String): progressionNumber(
            e.value,
          ),
      },
      achievements: {
        for (final e in (value['achievements'] as Map).entries)
          progressionId(e.key): AchievementProgress.fromJson(e.value as Map),
      },
      rewards: {
        for (final e in (value['rewards'] as Map).entries)
          progressionId(e.key): PlayerReward.fromJson(e.value as Map),
      },
      processedResults: (value['processed'] as List).map(progressionId),
      rights: {
        for (final e in (value['rights'] as Map).entries)
          AssistanceKind.values.byName(e.key as String): progressionNumber(
            e.value,
          ),
      },
      recent: (value['recent'] as List).map(
        (m) => EndlessPlayerResult.fromJson(m as Map),
      ),
      best: (value['best'] as List).map(
        (m) => EndlessPlayerResult.fromJson(m as Map),
      ),
      records: {
        for (final e in (value['records'] as Map).entries)
          progressionId(e.key): {
            for (final r in (e.value as Map).entries)
              PersonalRecordKind.values.byName(r.key as String):
                  EndlessPlayerResult.fromJson(r.value as Map),
          },
      },
    );
    policy.validate(p);
    return p;
  }
}

final class PlayerSettlement {
  const PlayerSettlement(
    this.before,
    this.after,
    this.xpAward,
    this.newAchievements,
    this.newClaims,
    this.newRecords, {
    this.endlessResult,
    this.duplicate = false,
  });
  final PlayerProgression before, after;
  final XpAward xpAward;
  final List<String> newAchievements, newClaims;
  final Set<PersonalRecordKind> newRecords;
  final EndlessPlayerResult? endlessResult;
  final bool duplicate;
  int get currency => after.wallet.balance - before.wallet.balance;
}
