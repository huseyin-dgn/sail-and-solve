import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import 'app_session.dart';
import 'audio_service.dart';
import 'harbor_session.dart';

enum JourneySaveStatus { idle, saving, saved, failed }

/// One authorized attempt and one HarborSession; no duplicate gameplay state.
final class JourneyController extends ChangeNotifier {
  JourneyController({
    required this.app,
    required this.campaign,
    required EntityId levelId,
    this.clock,
    this.autoTick = true,
  }) {
    _open(levelId);
    app.addListener(_ownerChanged);
  }
  final AppSession app;
  final JourneyCampaign campaign;
  final GameClock? clock;
  final bool autoTick;
  late JourneyLaunch launch;
  late HarborSession harbor;
  JourneySaveStatus saveStatus = JourneySaveStatus.idle;
  Object? saveError;
  PlayerSettlement? settlement;
  bool _disposed = false, _processing = false;
  int _generation = 0;
  Future<void>? pendingSave;
  int? _previousBestStars;
  JourneyStarPresentation? get starPresentation {
    if (!harbor.state.isTerminal) return null;
    final result = launch.attempt.finish(harbor.state);
    return JourneyStarPresentation(
      result.stars,
      _previousBestStars,
      result.stars != null && result.stars!.count > (_previousBestStars ?? 0),
      saveStatus == JourneySaveStatus.saved,
    );
  }

  bool get validOwner => app.ownsJourney(launch);
  void _ownerChanged() {
    if (!_disposed && !validOwner) {
      harbor.invalidateOwner();
      notifyListeners();
    }
  }

  JourneyProgress get progress => app.journeyProgress(campaign);
  JourneyLevel? get next {
    if (!validOwner ||
        saveStatus != JourneySaveStatus.saved ||
        harbor.state.status != GameSessionStatus.won)
      return null;
    final entry = campaign.next(launch.attempt.level.id);
    return entry != null && campaign.unlocked(progress, entry.id)
        ? entry
        : null;
  }

  void _open(EntityId level) {
    app.audio?.pause(false);
    app.audio?.music(MusicProfile.gameplay);
    launch = app.beginJourney(campaign, level);
    _previousBestStars = progress.bestStars(launch.attempt.level);
    _generation++;
    harbor = HarborSession(
      audio: app.audio,
      configuration: launch.attempt.configuration,
      firstSessionId: launch.attempt.sessionId,
      clock: clock,
      autoTick: autoTick,
    );
    saveStatus = JourneySaveStatus.idle;
    saveError = null;
    settlement = null;
    _processing = false;
    pendingSave = null;
    harbor.addListener(_changed);
    if (harbor.state.isTerminal) _changed();
  }

  void _changed() {
    if (_disposed) return;
    if (harbor.state.isTerminal &&
        !_processing &&
        saveStatus == JourneySaveStatus.idle) {
      _processing = true;
      pendingSave = _save();
    }
    notifyListeners();
  }

  Future<void> _save() async {
    final generation = _generation, current = launch, terminal = harbor.state;
    saveStatus = JourneySaveStatus.saving;
    saveError = null;
    try {
      final result = await app.saveJourney(current, terminal);
      if (!_disposed && generation == _generation) settlement = result;
      if (!_disposed && generation == _generation)
        saveStatus = JourneySaveStatus.saved;
    } catch (error) {
      if (!_disposed && generation == _generation) {
        saveStatus = JourneySaveStatus.failed;
        saveError = error;
      }
    }
    if (!_disposed && generation == _generation) notifyListeners();
  }

  Future<void> retrySave() async {
    if (saveStatus != JourneySaveStatus.failed || _disposed) return;
    pendingSave = _save();
    notifyListeners();
    await pendingSave;
  }

  void restart() => _replace(launch.attempt.level.id);
  void advance() {
    final entry = next;
    if (entry == null) throw StateError('Next Journey level unavailable');
    _replace(entry.id);
  }

  void _replace(EntityId id) {
    if (!validOwner) throw StateError("Journey profile changed");
    if (saveStatus == JourneySaveStatus.saving ||
        saveStatus == JourneySaveStatus.failed)
      throw StateError('Unresolved Journey result');
    harbor.removeListener(_changed);
    harbor.dispose();
    _open(id);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    app.removeListener(_ownerChanged);
    _generation++;
    harbor.removeListener(_changed);
    harbor.dispose();
    super.dispose();
  }
}

final class JourneyStarPresentation {
  const JourneyStarPresentation(
    this.award,
    this.previousBest,
    this.isNewBest,
    this.saved,
  );
  final JourneyStarAward? award;
  final int? previousBest;
  final bool isNewBest, saved;
  int get maximum => JourneyStarAward.maximum;
}
