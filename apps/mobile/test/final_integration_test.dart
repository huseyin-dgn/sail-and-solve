import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/application/local_app_data.dart';

import 'journey_progress_test.dart' as proof;
import 'support/limit_fixture.dart' as f;
import 'test_store.dart';

void main() {
  test('compacted schema 2 saves atomically and resumes with spent rights after write failure', () async {
    final store = TestStore();
    final app = await proof.owner(store);
    addTearDown(app.dispose);
    final config = EndlessDevelopment.configuration(
      checkpointInterval: 4,
      assistance: EndlessDevelopment.assistance(),
    );
    final clock = proof.FakeClock();
    final c = EndlessController(
      app: app,
      configuration: config,
      sessionId: EntityId('compacted'),
      clock: clock,
      autoTick: false,
    );
    addTearDown(c.dispose);
    await c.save();
    final previous = store.value;
    proof.apply(
      c.harbor,
      c.harbor.useAssistance(AssistanceKind.storageCapacity),
    );
    for (var i = 0; i < 12; i++) {
      clock.now += 100;
      c.harbor.pulseTime();
    }
    expect(c.journal.compactionCount, greaterThan(1));
    expect(identical(c.harbor.state, c.journal.state), isTrue);
    store.failWrite = true;
    await c.pauseAndSave();
    expect(c.saveStatus, EndlessSaveStatus.failed);
    expect(store.value, previous);
    store.failWrite = false;
    await c.save();
    final saved = LocalAppData.decode(store.value);
    expect(saved.endlessProfiles, isNotEmpty);
    final reopened = await proof.owner(store);
    addTearDown(reopened.dispose);
    final loaded = EndlessController(
      app: reopened,
      configuration: config,
      sessionId: EntityId('restored'),
      resume: true,
      autoTick: false,
    );
    addTearDown(loaded.dispose);
    expect(loaded.harbor.state.status, GameSessionStatus.paused);
    expect(loaded.harbor.state.runtime.used[AssistanceKind.storageCapacity], 1);
    expect(
      loaded.harbor.state.transfer.storage.capacity,
      c.harbor.state.transfer.storage.capacity,
    );
    expect(loaded.harbor.state.activeElapsedMilliseconds, 1200);
  });
  test('Journey controller accepts an exact solver hint without moving cargo or charging stale proof', () {
    final state = f.initial(
      f.transfer(items: [f.cargo('a'), f.cargo('b')], a: f.ship('s', units: 2)),
      assistance: f.policy({
        AssistanceKind.hint: AssistanceGrant(uses: 2, amount: 0, maximum: 0),
      }),
    );
    final session = HarborSession(
      configuration: state.configuration,
      autoTick: false,
    );
    addTearDown(session.dispose);
    final certificate = const PuzzleSolver().solve(session.state).certificate!;
    final result = session.useProvenHint(certificate)!;
    expect(result.isApplied, isTrue);
    expect(session.state.runtime.hint!.hasSolutionProof, isTrue);
    expect(session.state.movesUsed, 0);
    expect(session.state.runtime.used[AssistanceKind.hint], 1);
    expect(session.useProvenHint(certificate)!.isApplied, isFalse);
    expect(session.state.runtime.used[AssistanceKind.hint], 1);
  });
}
