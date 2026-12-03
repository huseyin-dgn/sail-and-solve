import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import 'form_rules.dart';
import 'local_app_data.dart';
import 'local_app_store.dart';

class AppSession extends ChangeNotifier {
  AppSession({required LocalAppStore store}) : _store = store;
  final LocalAppStore _store;
  LocalAppData _data = const LocalAppData();
  Future<void> _tail = Future.value();
  bool _disposed = false;
  int _identityEpoch = 0;
  int _endlessGeneration = 0;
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
      if (!_disposed) notifyListeners();
    });
    _tail = operation.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return operation;
  }

  // Serialize mutations, calculate from the latest state, and publish only
  // after storage succeeds. Failed writes never claim a successful save.
  Future<void> _update(
    LocalAppData Function(LocalAppData) change, {
    bool remove = false,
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
      _data = next;
      if (!_disposed) notifyListeners();
    });
    _tail = operation.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return operation;
  }

  Future<void> startGuest() => _update(
    (data) => data.copyWith(
      isGuest: true,
      profile: data.profile ?? PlayerProfile.create(),
    ),
  );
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
  Future<void> completeOnboarding() =>
      _update((data) => data.copyWith(onboardingComplete: true));
  Future<void> resetSettings() =>
      _update((data) => data.copyWith(preferences: const AppPreferences()));
  Future<void> resetProfile() => _update(
    (data) => LocalAppData(
      profile: data.isGuest ? PlayerProfile.create() : null,
      isGuest: data.isGuest,
      preferences: data.preferences,
      onboardingComplete: data.onboardingComplete,
      journeyProfiles: data.journeyProfiles,
      endlessProfiles: data.endlessProfiles,
      extraFields: data.extraFields,
    ),
  );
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
    return JourneyLaunch._(journeyOwnerKey!, _identityEpoch, attempt);
  }

  bool ownsJourney(JourneyLaunch launch) =>
      !_disposed &&
      launch.ownerKey == journeyOwnerKey &&
      launch.epoch == _identityEpoch;
  Future<void> saveJourney(JourneyLaunch launch, GameState terminal) {
    final result = launch.attempt.finish(terminal);
    return _update((data) {
      if (!ownsJourney(launch))
        throw StateError('Journey profile/session owner changed');
      final campaign = launch.attempt.campaign;
      final progress = journeyProgress(campaign);
      final next = progress.record(campaign, result);
      if (identical(next, progress)) return data;
      final old = data.journeyProfiles[launch.ownerKey];
      final campaigns = old is Map
          ? Map<String, Object?>.from(old)
          : <String, Object?>{};
      return data.copyWith(
        journeyProfiles: Map.unmodifiable({
          ...data.journeyProfiles,
          launch.ownerKey: Map.unmodifiable({
            ...campaigns,
            campaign.id.value: next.toJson(),
          }),
        }),
      );
    });
  }

  EndlessOwnerLease beginEndless() {
    final owner = journeyOwnerKey;
    if (owner == null) throw StateError('No local Endless owner');
    return EndlessOwnerLease._(owner, _identityEpoch, ++_endlessGeneration);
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

  Future<void> saveEndless(EndlessOwnerLease lease, EndlessJournal journal) {
    final snapshot = journal.snapshot(lease.ownerKey);
    return _update((data) {
      if (!ownsEndless(lease)) throw StateError('Endless owner changed');
      return data.copyWith(
        endlessProfiles: Map.unmodifiable({
          ...data.endlessProfiles,
          lease.ownerKey: snapshot,
        }),
      );
    });
  }

  Future<void> clearAll() => _update((_) => const LocalAppData(), remove: true);
}

final class JourneyLaunch {
  const JourneyLaunch._(this.ownerKey, this.epoch, this.attempt);
  final String ownerKey;
  final int epoch;
  final JourneyAttempt attempt;
}

final class EndlessOwnerLease {
  const EndlessOwnerLease._(this.ownerKey, this.epoch, this.generation);
  final String ownerKey;
  final int epoch, generation;
}
