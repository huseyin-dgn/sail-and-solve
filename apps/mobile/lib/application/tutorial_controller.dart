import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import 'app_session.dart';
import 'harbor_selection_controller.dart';
import 'harbor_session.dart';
import 'local_app_data.dart';

part 'contextual_tutorials.dart';

/// Optional practice uses an isolated engine session. This controller has no
/// Journey lease, Endless lease, purchase API or result settlement path.
final class TutorialController extends ChangeNotifier {
  TutorialController({
    required this.app,
    required this.topic,
    GameConfiguration? practice,
    bool autoTick = true,
  }) : owner = app.journeyOwnerKey,
       epoch = app.ownerEpoch {
    if (owner == null) throw StateError('No tutorial owner');
    if (practice != null) {
      harbor = HarborSession(
        configuration: practice,
        firstSessionId: EntityId('tutorial-${PlayerProfile.create().id}'),
        autoTick: autoTick,
      );
    }
    app.addListener(_changed);
  }
  final AppSession app;
  final TutorialTopic topic;
  final String? owner;
  final int epoch;
  HarborSession? harbor;
  bool _disposed = false, busy = false;
  bool get validOwner =>
      !_disposed && app.journeyOwnerKey == owner && app.ownerEpoch == epoch;
  TutorialDefinition get definition => TutorialDefinition.forTopic(topic);
  TutorialProgress get progress {
    if (!validOwner) throw StateError('Tutorial owner changed');
    return app.tutorials.forTopic(topic);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (!validOwner || busy) throw StateError('Tutorial unavailable');
    busy = true;
    notifyListeners();
    try {
      await action();
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> start({bool replay = false}) =>
      _run(() => app.startTutorial(topic, replay: replay));
  Future<void> next() => _run(() => app.advanceTutorial(topic));
  Future<void> skip() => _run(() => app.skipTutorial(topic));
  void _changed() {
    if (!validOwner) harbor?.invalidateOwner();
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    app.removeListener(_changed);
    harbor?.dispose();
    super.dispose();
  }
}
