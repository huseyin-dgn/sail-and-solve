import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;
import 'journey_test.dart' as j;
import 'undo_checkpoints_test.dart' as u;

AssistancePolicy policy(Map<AssistanceKind, AssistanceGrant> grants) =>
    AssistancePolicy(
      grants: grants,
      modes: [GameMode.journey, GameMode.endless],
      rewindPolicy: AssistanceRewindPolicy.preserveSpentAndBarrierOnGrant,
      includeUndo: true,
      includeCheckpoint: true,
    );
CargoTransferState defaultTransfer() {
  final old = f.transfer(
    items: [f.cargo('a'), f.cargo('b')],
    a: f.ship('ship'),
  );
  return CargoTransferState(
    yard: old.yard,
    fleet: old.fleet,
    storage: TemporaryStorage(id: old.storage.id, capacity: 5),
    remainingRetrievals: old.remainingRetrievals,
  );
}

GameState setup({
  AssistancePolicy? assistance,
  CargoTransferState? transfer,
  int? moves,
  GameTimePolicy? time,
  MatchingCatalog? catalog,
  int undo = 3,
}) => f.start(
  GameState.initial(
    sessionId: f.id('assisted'),
    configuration: GameConfiguration(
      id: f.id('assist-level'),
      mode: GameMode.journey,
      initialTransfer: transfer ?? defaultTransfer(),
      matchingCatalog: catalog ?? f.catalog(),
      assistance: assistance ?? EndlessDevelopment.assistance(),
      groups: f.independent,
      undoLimit: undo,
      checkpointPolicy: u.policy(),
      moveLimit: moves,
      timePolicy: time,
    ),
  ),
);
GameCommandResult help(GameState s, AssistanceKind kind) => f.engine.execute(
  s,
  UseAssistance(sessionId: s.sessionId, expectedVersion: s.version, kind: kind),
);
void main() {
  test('legal hint consumes only its configured right and expires on real mutation', () {
    final s = setup();
    final r = help(s, AssistanceKind.hint);
    expect(r.isApplied, isTrue);
    final hint = r.state.runtime.hint!;
    expect(hint.hasSolutionProof, isFalse);
    expect(hint.isCurrent(r.state), isTrue);
    expect(r.state.transfer, same(s.transfer));
    expect(r.state.movesUsed, s.movesUsed);
    expect(r.state.turn, s.turn);
    expect(r.state.historyLength, 0);
    expect(r.state.runtime.used[AssistanceKind.hint], 1);
    final moved = f.engine.execute(
      r.state,
      f.move(
        r.state,
        hint.cargoId!.value,
        hint.destination!,
        version: r.state.version,
      ),
    );
    expect(moved.isApplied, isTrue);
    expect(moved.state.runtime.hint, isNull);
    expect(hint.isCurrent(moved.state), isFalse);
    final undo = f.engine.execute(
      moved.state,
      UndoCommand(
        sessionId: moved.state.sessionId,
        expectedVersion: moved.state.version,
      ),
    );
    expect(undo.isApplied, isTrue);
    expect(undo.state.runtime.used[AssistanceKind.hint], 1);
    expect(undo.state.runtime.undoUsed, 1);
  });
  test('hidden matching has no disclosed hint and no hint right is spent', () {
    final s = setup(
      catalog: f.catalog(
        conditions: [
          MatchCondition(
            id: f.id('red-rule'),
            expression: ColorMatch(f.id('red')),
            visibility: MatchVisibility.hidden,
          ),
        ],
      ),
      undo: 0,
    );
    expect(const AssistanceQueries().hint(s), isNull);
    final r = help(s, AssistanceKind.hint);
    expect(r.isApplied, isFalse);
    expect(r.state, same(s));
    expect(s.runtime.used, isEmpty);
  });
  test('depot grant unlocks a real move and an exhausted grant cannot postpone loss', () {
    final old = f.transfer(
      items: [f.cargo('large', color: 'blue', units: 2)],
      a: f.ship('red'),
      rights: 0,
    );
    final transfer = CargoTransferState(
      yard: old.yard,
      fleet: old.fleet,
      storage: TemporaryStorage(id: old.storage.id, capacity: 1),
      remainingRetrievals: 0,
    );
    final s = setup(
      transfer: transfer,
      undo: 0,
      assistance: policy({
        AssistanceKind.storageCapacity: AssistanceGrant(
          uses: 1,
          amount: 1,
          maximum: 2,
        ),
      }),
    );
    expect(s.outcome!.kind, GameOutcomeKind.recoveryAvailable);
    final r = help(s, AssistanceKind.storageCapacity);
    expect(r.isApplied, isTrue);
    expect(r.state.transfer.storage.capacity, 2);
    expect(r.state.transfer.cargoIds, s.transfer.cargoIds);
    final stored = f.engine.execute(
      r.state,
      f.move(
        r.state,
        'large',
        CargoDestination.storage(f.id('storage')),
        confirm: true,
        version: r.state.version,
      ),
    );
    expect(stored.isApplied, isTrue);
    expect(stored.state.transfer.storage.top!.id, f.id('large'));
    expect(stored.state.outcome!.kind, GameOutcomeKind.lost);
    expect(
      help(stored.state, AssistanceKind.storageCapacity).isApplied,
      isFalse,
    );
  });
  test(
    'grant maximum and a useless retrieval grant do not manufacture recovery',
    () {
      final old = f.transfer(
        items: [f.cargo('large', color: 'blue', units: 2)],
        a: f.ship('red'),
        rights: 0,
      );
      final transfer = CargoTransferState(
        yard: old.yard,
        fleet: old.fleet,
        storage: TemporaryStorage(id: old.storage.id, capacity: 1),
        remainingRetrievals: 0,
      );
      final s = setup(
        transfer: transfer,
        undo: 0,
        assistance: policy({
          AssistanceKind.storageCapacity: AssistanceGrant(
            uses: 3,
            amount: 2,
            maximum: 2,
          ),
          AssistanceKind.retrieval: AssistanceGrant(
            uses: 3,
            amount: 1,
            maximum: 3,
          ),
        }),
      );
      expect(s.outcome!.kind, GameOutcomeKind.lost);
    },
  );
  test(
    'LIFO cargo survives a grant; grant barrier rejects stale undo/checkpoint',
    () {
      final s = setup();
      final checkpoint = f.engine
          .execute(
            s,
            CreateCheckpoint(
              sessionId: s.sessionId,
              expectedVersion: s.version,
            ),
          )
          .state;
      final moved = f.engine
          .execute(
            checkpoint,
            f.move(
              checkpoint,
              'a',
              CargoDestination.ship(f.id('ship')),
              version: checkpoint.version,
            ),
          )
          .state;
      final grant = help(moved, AssistanceKind.storageCapacity);
      expect(grant.isApplied, isTrue);
      expect(
        grant.state.transfer.storage.capacity,
        s.transfer.storage.capacity + 2,
      );
      expect(
        f.engine
            .execute(
              grant.state,
              RestoreCheckpoint(
                sessionId: grant.state.sessionId,
                expectedVersion: grant.state.version,
                checkpoint: checkpoint.checkpoint!,
              ),
            )
            .isApplied,
        isFalse,
      );
      expect(
        f.engine
            .execute(
              grant.state,
              UndoCommand(
                sessionId: grant.state.sessionId,
                expectedVersion: grant.state.version,
              ),
            )
            .isApplied,
        isFalse,
      );
      final b = f.engine
          .execute(
            grant.state,
            f.move(
              grant.state,
              'b',
              CargoDestination.ship(f.id('ship')),
              version: grant.state.version,
            ),
          )
          .state;
      final undone = f.engine.execute(
        b,
        UndoCommand(sessionId: b.sessionId, expectedVersion: b.version),
      );
      expect(undone.isApplied, isTrue);
      expect(
        undone.state.transfer.storage.capacity,
        grant.state.transfer.storage.capacity,
      );
      expect(undone.state.runtime.used[AssistanceKind.storageCapacity], 1);
    },
  );
  test(
    'extra moves rescue a real limit; repeated or stale grants spend nothing',
    () {
      final s = setup(
        moves: 1,
        undo: 0,
        assistance: policy({
          AssistanceKind.moves: AssistanceGrant(uses: 1, amount: 2, maximum: 2),
        }),
      );
      final one = f.engine
          .execute(
            s,
            f.move(
              s,
              'a',
              CargoDestination.ship(f.id('ship')),
              version: s.version,
            ),
          )
          .state;
      expect(one.outcome!.kind, GameOutcomeKind.recoveryAvailable);
      final grant = help(one, AssistanceKind.moves);
      expect(grant.isApplied, isTrue);
      expect(grant.state.movesRemaining, 2);
      expect(grant.state.turn, one.turn);
      expect(help(grant.state, AssistanceKind.moves).isApplied, isFalse);
      expect(
        f.engine
            .execute(
              grant.state,
              UseAssistance(
                sessionId: one.sessionId,
                expectedVersion: one.version,
                kind: AssistanceKind.moves,
              ),
            )
            .isApplied,
        isFalse,
      );
    },
  );
  test('extra time updates the real deadline and never resurrects a terminal state', () {
    final s = setup(
      time: j.timer(),
      assistance: policy({
        AssistanceKind.time: AssistanceGrant(
          uses: 1,
          amount: 1000,
          maximum: 1000,
        ),
      }),
    );
    final at900 = j.tick(s, 900).state;
    final grant = help(at900, AssistanceKind.time);
    expect(grant.isApplied, isTrue);
    expect(j.tick(grant.state, 1500).state.isTerminal, isFalse);
    final lost = j.tick(grant.state, 2001).state;
    expect(lost.status, GameSessionStatus.lost);
    expect(help(lost, AssistanceKind.time).isApplied, isFalse);
  });
  test('Endless JSON persistence restores assistance without refunds or duplicate commands', () {
    final c = EndlessDevelopment.configuration(
      assistance: EndlessDevelopment.assistance(),
    );
    final run = EndlessJournal(initialConfiguration: c, sessionId: f.id('run'));
    final command = UseAssistance(
      sessionId: run.state.sessionId,
      expectedVersion: run.state.version,
      kind: AssistanceKind.storageCapacity,
    );
    expect(run.execute(command).isApplied, isTrue);
    expect(run.execute(command).isApplied, isFalse);
    final restored = EndlessJournal.restore(
      jsonDecode(jsonEncode(run.snapshot('owner'))),
      configuration: c,
      owner: 'owner',
      resumedSessionId: f.id('new-incarnation'),
    );
    expect(restored.state.transfer.storage.capacity, 4);
    expect(restored.state.runtime.used[AssistanceKind.storageCapacity], 1);
    expect(restored.state.movesUsed, 0);
  });
}
