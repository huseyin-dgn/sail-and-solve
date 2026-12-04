import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

GameCommandResult hint(
  EndlessJournal j, {
  bool purchased = true,
  AssistanceKind kind = AssistanceKind.hint,
}) => j.execute(
  UseAssistance(
    sessionId: j.state.sessionId,
    expectedVersion: j.state.version,
    kind: kind,
    purchased: purchased,
  ),
);
void main() {
  test('staged paid hint adopts only the exact journal; restore retains paid and free ledgers', () {
    final config = EndlessDevelopment.configuration(
      assistance: EndlessDevelopment.assistance(paidHintLimit: 3),
    );
    final j = EndlessJournal(
      initialConfiguration: config,
      sessionId: EntityId('paid'),
    );
    final before = j.state, staged = j.fork();
    expect(hint(staged).isApplied, isTrue);
    expect(j.state, same(before));
    j.adopt(staged, before);
    expect(j.state.runtime.paidHints, 1);
    j.compact();
    final restored = EndlessJournal.restore(
      jsonDecode(jsonEncode(j.snapshot('owner'))),
      configuration: config,
      owner: 'owner',
      resumedSessionId: EntityId('resumed'),
    );
    expect(restored.runId, 'paid');
    expect(restored.state.runtime.paidHints, 1);
    expect(
      const AssistanceQueries()
          .snapshot(restored.state)
          .firstWhere((v) => v.kind == AssistanceKind.hint)
          .remaining,
      3,
    );
    final old = j.state, fork = j.fork();
    hint(fork);
    j.execute(
      PauseGame(sessionId: j.state.sessionId, expectedVersion: j.state.version),
    );
    expect(() => j.adopt(fork, old), throwsStateError);
  });
  test('paid hints preserve free grants and both independently stop at their configured limits', () {
    final j = EndlessJournal(
      initialConfiguration: EndlessDevelopment.configuration(
        assistance: EndlessDevelopment.assistance(paidHintLimit: 3),
      ),
      sessionId: EntityId('limits'),
    );
    for (var i = 0; i < 3; i++) {
      expect(hint(j).isApplied, isTrue);
    }
    expect(hint(j).isApplied, isFalse);
    expect(
      const AssistanceQueries()
          .snapshot(j.state)
          .firstWhere((v) => v.kind == AssistanceKind.hint)
          .remaining,
      3,
    );
    for (var i = 0; i < 3; i++) {
      expect(hint(j, purchased: false).isApplied, isTrue);
    }
    expect(hint(j, purchased: false).isApplied, isFalse);
    expect(j.state.runtime.helperUses, 6);
    expect(j.state.movesUsed, 0);
    j.compact();
    expect(j.state.runtime.paidHints, 3);
  });
  test(
    'disabled, unsupported and ended paid grants never mutate domain state',
    () {
      final disabled = EndlessJournal(
        initialConfiguration: EndlessDevelopment.configuration(
          assistance: EndlessDevelopment.assistance(),
        ),
        sessionId: EntityId('disabled'),
      );
      final before = disabled.state;
      expect(hint(disabled).isApplied, isFalse);
      expect(disabled.state, same(before));
      final paid = EndlessJournal(
        initialConfiguration: EndlessDevelopment.configuration(
          assistance: EndlessDevelopment.assistance(paidHintLimit: 3),
        ),
        sessionId: EntityId('ended'),
      );
      final initial = paid.state;
      expect(hint(paid, kind: AssistanceKind.moves).isApplied, isFalse);
      expect(paid.state, same(initial));
      paid.execute(
        EndEndlessRun(
          sessionId: paid.state.sessionId,
          expectedVersion: paid.state.version,
        ),
      );
      final ended = paid.state;
      expect(hint(paid).isApplied, isFalse);
      expect(paid.state, same(ended));
    },
  );
}
