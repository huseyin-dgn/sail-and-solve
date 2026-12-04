import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'assistance_test.dart' as assistance;
import 'game_engine_test.dart' as f;

void main() {
  test('cross-platform finite/null limits start correctly and preserve final-move win', () {
    // ignore: avoid_print
    print('Removed sentinel platform diagnostic: ${1 << 52}');
    for (final limit in <int?>[null, 1, 2]) {
      final s = f.start(
        f.initial(
          f.transfer(
            items: [f.cargo('a'), f.cargo('b')],
            a: f.ship('s', units: 2),
          ),
          limit: limit,
        ),
      );
      expect(s.status, GameSessionStatus.active);
      expect(s.movesRemaining, limit);
      final next = f.engine
          .execute(s, f.move(s, 'a', CargoDestination.ship(f.id('s'))))
          .state;
      expect(
        next.status,
        limit == 1 ? GameSessionStatus.lost : GameSessionStatus.active,
      );
      if (limit != 1)
        expect(
          f.engine
              .execute(
                next,
                f.move(next, 'b', CargoDestination.ship(f.id('s'))),
              )
              .state
              .status,
          GameSessionStatus.won,
        );
    }
  });
  test('additional moves have the same exact arithmetic on web and VM', () {
    final s = assistance.setup(
      moves: 1,
      assistance: assistance.policy({
        AssistanceKind.moves: AssistanceGrant(uses: 1, amount: 2, maximum: 2),
      }),
    );
    expect(assistance.help(s, AssistanceKind.moves).state.movesRemaining, 3);
  });
  test('Endless actual command, JSON save and resume do not create a zero-move loss', () {
    final c = EndlessDevelopment.configuration();
    final j = EndlessJournal(initialConfiguration: c, sessionId: f.id('web'));
    expect(j.state.status, GameSessionStatus.active);
    j.execute(
      enumerateLegalActions(j.state).commands.whereType<TransferCargo>().first,
    );
    final loaded = EndlessJournal.restore(
      j.snapshot('web-owner'),
      configuration: c,
      owner: 'web-owner',
      resumedSessionId: f.id('new-web'),
    );
    expect(loaded.state.status, GameSessionStatus.paused);
    expect(loaded.state.movesUsed, 1);
    loaded.execute(
      ResumeGame(
        sessionId: loaded.state.sessionId,
        expectedVersion: loaded.state.version,
      ),
    );
    expect(loaded.state.status, GameSessionStatus.active);
  });
}
