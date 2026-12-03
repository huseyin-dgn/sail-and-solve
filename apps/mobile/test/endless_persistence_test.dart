import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/cargo_balance_level.dart';
import 'package:mobile/development/consequence_level.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/future_move_level.dart';
import 'package:mobile/development/linked_cargo_level.dart';
import 'package:mobile/development/spatial_arena_levels.dart';
import 'package:mobile/development/transformation_level.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

List<EndlessPlacement> positions(DenseArenaLevel level) => [
  for (final p in level.layout.placements)
    EndlessPlacement(
      cargoId: p.cargoId,
      column: p.anchor.column,
      row: p.anchor.row,
      layer: p.layer,
      width: p.footprint.width,
      length: p.footprint.height,
      vertical: p.rotation.swapsAxes,
      height: p.visualHeight,
    ),
];
void next(HarborSession s) {
  final hint = const AssistanceQueries().hint(
    s.state,
    areaId: s.interactionAreaId,
  )!;
  expect(hint.kind, GameHintKind.transfer);
  proof.apply(s, s.move(s.select(hint.cargoId!)!, hint.destination!));
}

void main() {
  test(
    'real application data reload resumes the current wave, rights and clock',
    () async {
      final store = TestStore();
      final owner = await proof.owner(store);
      addTearDown(owner.dispose);
      final c = EndlessController(
        app: owner,
        configuration: EndlessDevelopment.configuration(
          assistance: EndlessDevelopment.assistance(),
        ),
        sessionId: EntityId('run'),
        clock: proof.FakeClock(),
        autoTick: false,
      );
      for (var i = 0; i < 15; i++) {
        next(c.harbor);
      }
      proof.apply(
        c.harbor,
        c.harbor.useAssistance(AssistanceKind.storageCapacity),
      );
      final savedMoves = c.harbor.state.movesUsed;
      await c.pauseAndSave();
      expect(c.saveStatus, EndlessSaveStatus.saved);
      final raw = store.value;
      c.dispose();
      final reopened = await proof.owner(store);
      addTearDown(reopened.dispose);
      final resumed = EndlessController(
        app: reopened,
        configuration: EndlessDevelopment.configuration(
          assistance: EndlessDevelopment.assistance(),
        ),
        sessionId: EntityId('resume'),
        resume: true,
        clock: proof.FakeClock(),
        autoTick: false,
      );
      addTearDown(resumed.dispose);
      expect(resumed.harbor.state.status, GameSessionStatus.paused);
      expect(resumed.harbor.state.movesUsed, savedMoves);
      expect(resumed.harbor.state.transfer.storage.capacity, 4);
      expect(
        resumed.harbor.state.runtime.used[AssistanceKind.storageCapacity],
        1,
      );
      expect(store.value, raw);
      proof.apply(resumed.harbor, resumed.harbor.resume());
      next(resumed.harbor);
      expect(resumed.harbor.state.movesUsed, savedMoves + 1);
      expect(resumed.level.layout.placements, isNotEmpty);
    },
  );
  test('failed save retains old record; retry succeeds; old profile cannot overwrite a new owner', () async {
    final store = TestStore();
    final owner = await proof.owner(store);
    addTearDown(owner.dispose);
    final c = EndlessController(
      app: owner,
      configuration: EndlessDevelopment.configuration(),
      sessionId: EntityId('run'),
      autoTick: false,
    );
    addTearDown(c.dispose);
    await c.save();
    final first = store.value;
    next(c.harbor);
    store.failWrite = true;
    await c.pauseAndSave();
    expect(c.saveStatus, EndlessSaveStatus.failed);
    expect(store.value, first);
    store.failWrite = false;
    await c.save();
    expect(c.saveStatus, EndlessSaveStatus.saved);
    final lease = c.lease;
    await owner.endGuest();
    final after = store.value;
    await expectLater(owner.saveEndless(lease, c.journal), throwsStateError);
    expect(store.value, after);
    expect(c.harbor.canInteract, isFalse);
  });
  test('same-profile new run revokes the old save lease', () async {
    final owner = await proof.owner(TestStore());
    addTearDown(owner.dispose);
    final a = EndlessController(
      app: owner,
      configuration: EndlessDevelopment.configuration(),
      sessionId: EntityId('first'),
      autoTick: false,
    );
    final b = EndlessController(
      app: owner,
      configuration: EndlessDevelopment.configuration(),
      sessionId: EntityId('second'),
      autoTick: false,
    );
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    await b.save();
    final current = jsonEncode(owner.endlessSnapshot);
    await expectLater(owner.saveEndless(a.lease, a.journal), throwsStateError);
    expect(jsonEncode(owner.endlessSnapshot), current);
  });
  test('tactical Endless accepts the bad red move and reports a real loss', () {
    final level = SpatialArenaExamples.tactical();
    final c = EndlessDevelopment.configuration(
      initial: level.configuration,
      placements: positions(level),
    );
    final journal = EndlessJournal(
      initialConfiguration: c,
      sessionId: EntityId('run'),
    );
    final s = HarborSession(endlessJournal: journal, autoTick: false);
    addTearDown(s.dispose);
    proof.apply(
      s,
      s.move(
        s.select(EntityId('tactical-red-b'))!,
        CargoDestination.ship(EntityId('tactical-red')),
      ),
    );
    expect(s.state.status, GameSessionStatus.lost);
    final restored = EndlessJournal.restore(
      journal.snapshot('owner'),
      configuration: c,
      owner: 'owner',
      resumedSessionId: EntityId('lost-resume'),
    );
    expect(restored.state.status, GameSessionStatus.lost);
    expect(restored.state.outcome!.kind, GameOutcomeKind.lost);
    expect(restored.state.outcome!.sessionId, EntityId('lost-resume'));
  });
  for (final build in [
    FutureMoveDevelopmentLevel.build,
    () => ConsequenceDevelopmentLevel.build(),
    () => LinkedCargoDevelopmentLevel.build(),
    () => CargoBalanceDevelopmentLevel.build(combined: true),
    () => TransformationDevelopmentLevel.build(combined: true),
  ]) {
    final level = build();
    test(
      'Endless genuine commands and full JSON replay: ${level.configuration.id}',
      () {
        final config = EndlessDevelopment.configuration(
          initial: level.configuration,
          placements: positions(level),
        );
        final journal = EndlessJournal(
          initialConfiguration: config,
          sessionId: EntityId('run'),
        );
        final s = HarborSession(endlessJournal: journal, autoTick: false);
        addTearDown(s.dispose);
        proof.solve(s, level);
        expect(s.state.isTerminal, isFalse);
        expect(s.state.runtime.endlessIssue, isNull);
        expect(s.state.runtime.waveRoots.length, greaterThan(1));
        final saved = jsonDecode(jsonEncode(journal.snapshot('owner')));
        final resumed = EndlessJournal.restore(
          saved,
          configuration: config,
          owner: 'owner',
          resumedSessionId: EntityId('new'),
        );
        expect(resumed.state.transfer.cargoIds, s.state.transfer.cargoIds);
        expect(
          resumed.state.futureMoves.pending.length,
          s.state.futureMoves.pending.length,
        );
        expect(resumed.state.runtime.mechanics, s.state.runtime.mechanics);
        expect(
          resumed.state.configuration.initialCargoIds,
          s.state.configuration.initialCargoIds,
        );
      },
    );
  }
  test('96-cargo arena starts, transfers, saves and reloads through the Endless engine', () {
    final level = SpatialArenaExamples.build(SpatialArenaExample.dense);
    final config = EndlessDevelopment.configuration(
      initial: level.configuration,
      placements: positions(level),
    );
    final run = EndlessJournal(
      initialConfiguration: config,
      sessionId: EntityId('capacity'),
    );
    final s = HarborSession(endlessJournal: run, autoTick: false);
    addTearDown(s.dispose);
    expect(s.state.transfer.yard.activeCargoCount, 96);
    next(s);
    final restored = EndlessJournal.restore(
      run.snapshot('owner'),
      configuration: config,
      owner: 'owner',
      resumedSessionId: EntityId('resume-capacity'),
    );
    expect(restored.state.transfer.yard.activeCargoCount, 95);
    expect(restored.state.movesUsed, 1);
  });
}
