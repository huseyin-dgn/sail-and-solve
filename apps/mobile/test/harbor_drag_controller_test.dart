import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_drag_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/harbor_development_level.dart';

void finish(HarborSession s) {
  if (s.transition case final HarborTransition t) s.finishAnimation(t.serial);
}

GameCommandResult send(HarborSession s, EntityId id, String ship) {
  final r = s.move(s.select(id)!, CargoDestination.ship(EntityId(ship)))!;
  finish(s);
  return r;
}

void main() {
  late HarborSession s;
  late HarborDragController d;
  setUp(() {
    s = HarborSession();
    d = HarborDragController(s);
  });
  tearDown(() {
    d.dispose();
    s.dispose();
  });
  EntityId id(int w, int i) => HarborDevelopmentLevel.cargoId(w, i);
  test('Drag start captures exact session, version and source without a game transition', () {
    final before = s.state;
    final t = d.begin(id(0, 0))!;
    expect(t.selection.sessionId, before.sessionId);
    expect(t.selection.version, before.version);
    expect(t.selection.source, before.transfer.locate(id(0, 0))!.address);
    expect(s.state, same(before));
    expect(s.state.movesUsed, 0);
    expect(s.state.history, isNull);
  });
  test('Multiple matching ships highlight separately; one chosen drop commits once', () {
    final t = d.begin(id(0, 0))!;
    expect(d.accepts(t, CargoDestination.ship(EntityId('red-a'))), isTrue);
    expect(d.accepts(t, CargoDestination.ship(EntityId('red-b'))), isTrue);
    expect(d.accepts(t, CargoDestination.ship(EntityId('blue-a'))), isFalse);
    final pending = d.prepare(t, CargoDestination.ship(EntityId('red-b')))!;
    expect(s.state.movesUsed, 0);
    expect(d.commit(pending)!.isApplied, isTrue);
    final state = s.state;
    expect(d.commit(pending), isNull);
    expect(s.state, same(state));
    expect(
      s.state.transfer.locate(id(0, 0))!.address.ownerId,
      EntityId('red-b'),
    );
  });
  test('Blocked cargo and a concurrent second drag cannot start', () {
    expect(d.begin(id(0, 1)), isNull);
    final t = d.begin(id(0, 0))!;
    expect(d.begin(id(0, 4)), isNull);
    expect(d.active, same(t));
  });
  test(
    'Invalid target and cancellation preserve exact state and every right',
    () {
      final before = s.state;
      final t = d.begin(id(0, 0))!;
      expect(d.prepare(t, CargoDestination.ship(EntityId('blue-a'))), isNull);
      expect(
        d.accepts(t, CargoDestination.storage(s.state.transfer.storage.id)),
        isFalse,
      );
      d.cancel(t);
      expect(d.active, isNull);
      expect(s.state, same(before));
      expect(
        [s.state.movesUsed, s.state.turn, s.state.undoRemaining],
        [0, 0, 3],
      );
    },
  );
  test('Storage drop waits for explicit confirmation; cancellation consumes nothing', () {
    final before = s.state;
    final t = d.begin(id(0, 2))!;
    final drop = d.prepare(
      t,
      CargoDestination.storage(s.state.transfer.storage.id),
    )!;
    expect(drop.requiresConfirmation, isTrue);
    expect(d.canBegin, isFalse);
    expect(s.state, same(before));
    expect(d.commit(drop), isNull);
    expect(s.state, same(before));
    final again = d.begin(id(0, 2))!;
    final confirmed = d.prepare(
      again,
      CargoDestination.storage(s.state.transfer.storage.id),
    )!;
    expect(d.commit(confirmed, confirmed: true)!.isApplied, isTrue);
    expect(s.state.transfer.storage.top!.id, id(0, 2));
  });
  test('LIFO and full storage remain enforced for drag', () {
    for (final cargo in [id(0, 2), id(0, 6), id(1, 6)]) {
      final t = d.begin(cargo)!;
      d.commit(
        d.prepare(t, CargoDestination.storage(s.state.transfer.storage.id))!,
        confirmed: true,
      );
      finish(s);
    }
    expect(s.state.transfer.storage.usedCapacity, 5);
    expect(d.begin(id(0, 2)), isNull);
    expect(d.begin(id(1, 2)), isNull);
    expect(s.state.movesUsed, 3);
  });
  test(
    'Ship retrieval and top-of-storage loading use separate real rights',
    () {
      send(s, id(0, 0), 'red-a');
      final t = d.begin(id(0, 0))!;
      final drop = d.prepare(
        t,
        CargoDestination.storage(s.state.transfer.storage.id),
      )!;
      expect(drop.requiresConfirmation, isFalse);
      expect(d.commit(drop)!.isApplied, isTrue);
      finish(s);
      expect(s.state.transfer.remainingRetrievals, 1);
      expect(s.state.undoRemaining, 3);
      final stored = d.begin(id(0, 0))!;
      expect(
        d
            .commit(
              d.prepare(stored, CargoDestination.ship(EntityId('red-b')))!,
            )!
            .isApplied,
        isTrue,
      );
    },
  );
  test('Departure cancels a drag aimed at the previous ship and preserves manifests', () {
    for (final (w, i) in [(0, 0), (0, 4), (1, 0)]) send(s, id(w, i), 'red-a');
    final ticket = d.begin(id(2, 0))!;
    send(s, id(1, 4), 'red-a');
    final state = s.state;
    expect(d.active, isNull);
    expect(
      d.accepts(ticket, CargoDestination.ship(EntityId('red-a'))),
      isFalse,
    );
    expect(
      d.prepare(ticket, CargoDestination.ship(EntityId('gold-a'))),
      isNull,
    );
    expect(s.state, same(state));
    expect(state.transfer.fleet.departedShips.single.id, EntityId('red-a'));
  });
  test('Restart and stale confirmation cannot change a fresh session', () {
    final t = d.begin(id(0, 2))!;
    final pending = d.prepare(
      t,
      CargoDestination.storage(s.state.transfer.storage.id),
    )!;
    s.restart();
    final state = s.state;
    expect(d.commit(pending, confirmed: true), isNull);
    expect(s.state, same(state));
    expect(state.sessionId, isNot(t.selection.sessionId));
    expect(state.movesUsed, 0);
  });
  test('A late cancel cannot cancel a new gesture after restart', () {
    final old = d.begin(id(0, 0))!;
    s.restart();
    final next = d.begin(id(0, 0))!;
    d.cancel(old);
    expect(d.active, same(next));
    d.cancel(next);
    expect(d.active, isNull);
  });
  test('Pause and animation busy state invalidate or prohibit gestures', () {
    final t = d.begin(id(0, 0))!;
    s.pause();
    expect(d.active, isNull);
    expect(d.accepts(t, const CargoDestination.ship()), isFalse);
    s.resume();
    send(s, id(0, 0), 'red-a');
    final selection = s.select(id(0, 4))!;
    s.move(selection, CargoDestination.ship(EntityId('red-a')));
    expect(d.begin(id(1, 0)), isNull);
  });
  test(
    'Move exhaustion does not enable a new drag despite recovery availability',
    () {
      d.dispose();
      s.dispose();
      final level = DenseArenaExamples.build(ArenaExample.simple, moveLimit: 1);
      s = HarborSession(configuration: level.configuration);
      d = HarborDragController(s);
      send(s, level.walkthrough.first.$1, 'red-a');
      expect(s.outcome.kind, GameOutcomeKind.recoveryAvailable);
      expect(d.begin(level.walkthrough[1].$1), isNull);
    },
  );
}
