import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'assistance_test.dart' as assist;
import 'cargo_balance_test.dart' as balance;
import 'consequence_test.dart' as consequence;
import 'future_move_test.dart' as future;
import 'game_engine_test.dart' as f;
import 'linked_cargo_test.dart' as linked;
import 'transformation_test.dart' as transform;

void main() {
  const solver = PuzzleSolver();
  GameState simple({int? limit}) => f.start(
    f.initial(
      f.transfer(items: [f.cargo('a'), f.cargo('b')], a: f.ship('s', units: 2)),
      limit: limit,
    ),
  );
  test('exact deterministic minimum commands and independent JSON proof', () {
    final s = simple(limit: 2);
    final r = solver.solve(s);
    expect(r.status, SolverStatus.solved);
    expect(r.certificate!.steps.length, 2);
    expect(r.certificate!.optimal, isTrue);
    expect(r.certificate!.costs['moves'], 2);
    final json = jsonDecode(jsonEncode(r.certificate!.toJson()));
    expect(verifySolutionCertificate(json, s), isTrue);
    expect(solver.solve(s).certificate!.toJson(), r.certificate!.toJson());
    json['steps'][0]['command']['cargo'] = 'missing';
    expect(verifySolutionCertificate(json, s), isFalse);
  });
  test(
    'true loss, depth/state/memory bounds and cancellation are distinct',
    () {
      final lost = f.start(
        f.initial(
          f.transfer(
            items: [f.cargo('a'), f.cargo('b')],
            a: f.ship('s', units: 2),
          ),
          limit: 1,
        ),
      );
      expect(solver.solve(lost).status, SolverStatus.unsolvable);
      expect(
        solver.solve(simple(), budget: SolverBudget(maxDepth: 1)).status,
        SolverStatus.budgetExhausted,
      );
      expect(
        solver.solve(simple(), budget: SolverBudget(maxVisited: 1)).status,
        SolverStatus.budgetExhausted,
      );
      expect(
        solver.solve(simple(), budget: SolverBudget(maxBytes: 1)).status,
        SolverStatus.budgetExhausted,
      );
      expect(
        solver.solve(simple(), cancelled: () => true).status,
        SolverStatus.cancelled,
      );
      final incomplete = f.start(
        f.initial(
          f.transfer(items: [f.cargo('a')], a: f.ship('s', units: 1)),
          groups: null,
        ),
      );
      expect(solver.solve(incomplete).status, SolverStatus.unknown);
      final ready = f.initial(
        f.transfer(items: [f.cargo('a')], a: f.ship('s', units: 1)),
      );
      expect(solver.solve(ready).status, SolverStatus.invalidLevel);
    },
  );
  test('fingerprint retains history, exact identities, rights and policy', () {
    final s = simple(), finite = simple(limit: 2);
    expect(gameStateFingerprint(s), isNot(gameStateFingerprint(finite)));
    final moved = f.engine
        .execute(s, enumerateLegalActions(s).commands.first)
        .state;
    expect(gameStateFingerprint(s), isNot(gameStateFingerprint(moved)));
    expect(enumerateLegalActions(s).commands.length, 2);
  });
  test('cached proven hint binds exact state and does not execute', () {
    final s = simple();
    final proof = solver.solve(s).certificate!;
    final source = CertifiedSolutionSource(proof);
    final command = source.verifiedNextCommand(s);
    expect(command, isA<TransferCargo>());
    expect(s.movesUsed, 0);
    final changed = f.engine.execute(s, command!).state;
    expect(source.verifiedNextCommand(changed), isNull);
  });
  test('helpers participate in real recovery and proofs', () {
    final s = assist.setup(
      moves: 1,
      transfer: f.transfer(
        items: [f.cargo('a'), f.cargo('b')],
        a: f.ship('s', units: 2),
      ),
      assistance: assist.policy({
        AssistanceKind.moves: AssistanceGrant(uses: 1, amount: 1, maximum: 1),
      }),
    );
    final r = solver.solve(s, budget: SolverBudget(maxExpanded: 1000));
    expect(r.status, SolverStatus.solved);
    expect(r.certificate!.costs['assistance'], 1);
    expect(r.certificate!.verify(s), isTrue);
  });
  test(
    'verified solution hint charges once, never moves, and stale proof is free',
    () {
      final s = assist.setup(
        transfer: f.transfer(items: [f.cargo('a')], a: f.ship('s', units: 1)),
      );
      final certificate = solver.solve(s).certificate!;
      final result = f.engine.execute(
        s,
        UseAssistance(
          sessionId: s.sessionId,
          expectedVersion: s.version,
          kind: AssistanceKind.hint,
          solutionProof: certificate.toJson(),
        ),
      );
      expect(result.isApplied, isTrue);
      expect(result.state.movesUsed, 0);
      expect(result.state.runtime.hint!.hasSolutionProof, isTrue);
      expect(result.state.runtime.hint!.isCurrent(result.state), isTrue);
      expect(result.state.runtime.used[AssistanceKind.hint], 1);
      final stale = f.engine.execute(
        result.state,
        UseAssistance(
          sessionId: s.sessionId,
          expectedVersion: result.state.version,
          kind: AssistanceKind.hint,
          solutionProof: certificate.toJson(),
        ),
      );
      expect(stale.isApplied, isFalse);
      expect(stale.state.runtime.used[AssistanceKind.hint], 1);
    },
  );
  test(
    'Endless requires a finite objective and never proves infinite survival',
    () {
      final j = EndlessJournal(
        initialConfiguration: EndlessDevelopment.configuration(),
        sessionId: f.id('endless'),
      );
      expect(solver.solve(j.state).status, SolverStatus.unsupportedMechanic);
      final r = solver.solve(
        j.state,
        horizonShipped: 2,
        budget: SolverBudget(
          strategy: SolverStrategy.greedy,
          maxExpanded: 300,
          maxBytes: 16000000,
        ),
      );
      expect(r.status, SolverStatus.solved);
      expect(r.certificate!.finiteHorizon, isTrue);
      expect(r.certificate!.verify(j.state, horizonShipped: 2), isTrue);
      expect(r.certificate!.verify(j.state), isFalse);
    },
  );
  test(
    'five mechanics and linked Future combination have actual replay proofs',
    () {
      final states = <String, GameState>{
        'future': future.setup(
          items: [f.cargo('a')],
          ship: f.ship('s', units: 1),
        ),
        'consequence': consequence.setup(
          a: [f.cargo('a')],
          b: [],
          shipA: f.ship('sa', units: 1),
        ),
        'linked': linked.setup(
          items: [linked.cargo('a'), linked.cargo('b')],
          ship: f.ship('s', units: 2),
        ),
        'balance': f.start(
          GameState.initial(
            sessionId: f.id('balance'),
            configuration: balance.configuration(
              f.transfer(
                items: [f.cargo('a'), f.cargo('b')],
                a: balance.ship(units: 2),
              ),
            ),
          ),
        ),
        'transformation': transform.setup(
          items: [transform.cargo('a')],
          transformation: transform.config(
            definitions: [transform.recipes().last],
            rights: 1,
          ),
          ship: f.ship('s', rule: 'blue-rule', units: 1),
        ),
        'linkedFuture': linked.setup(
          items: [linked.cargo('a'), linked.cargo('b')],
          groups: [linked.group(delay: 1)],
          ship: f.ship('s', units: 2),
          future: FutureMoveConfiguration(
            enabled: true,
            delays: {},
            maxPending: 2,
            cancellationLimit: 0,
          ),
        ),
      };
      for (final e in states.entries) {
        final r = solver.solve(
          e.value,
          budget: SolverBudget(
            strategy: SolverStrategy.greedy,
            maxVisited: 1000,
            maxExpanded: 500,
            maxDepth: 20,
          ),
        );
        expect(
          r.status,
          SolverStatus.solved,
          reason: '${e.key}: ${r.toJson()}',
        );
        expect(r.certificate!.verify(e.value), isTrue, reason: e.key);
        expect(r.certificate!.optimal, isFalse);
      }
    },
  );
}
