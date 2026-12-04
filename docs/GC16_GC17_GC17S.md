# GC-16 / GC-17 / GC-17S technical handoff

Historical delivery. The later [Final Core handoff](FINAL_CORE_HANDOFF.md) supersedes its absent-solver/generator and 20,000-lifetime-record limits.

2026-12-03. Development content and policies only; PRO-04B/PRO-04C artwork and fixed-camera interaction remain in place.
This section supersedes older statements that Endless, assistance or stars are unavailable.

## Acceptance and task coverage

| Tasks | Result | Evidence / implemented boundary |
| --- | --- | --- |
| GC-16.01-06 | PASS | Existing engine reused; typed Endless configuration, deterministic namespaced template provider, atomic cargo refill and existing global three-berth FIFO ship flow. |
| GC-16.07-10 | PASS | Monotonic stages, tactical ordering-loss fixture, real terminal evaluation, derived run statistics. |
| GC-16.11-13 | PASS | Five mechanics, explicit refill/resume history barriers, pause and lifecycle handling. |
| GC-16.14-18 | PASS | Canonical validated snapshot, replay/resume incarnation, owner and run leases, working mobile entry/save/continue/end. |
| GC-16.19 | PASS with explicit limit | Active cargo/queue/history/record bounds; exact archives retained. Compaction remains open as permitted by the task. See limits below. |
| GC-16.20 | PASS | Real commands, multiwave determinism, failure atomicity, tactical loss, five-mechanic replays, 96-cargo capacity and responsive tests. |
| GC-17.01-03 | PASS | Central typed assistance grants and existing Undo/checkpoint ledgers. |
| GC-17.04-06 | PASS | Legal-action hints, version-bound lifetime, no solution proof, separate future solver interface. |
| GC-17.07-10 | PASS | Storage/retrieval/move/time grants, useful recovery validation, nonrefundable usage and rewind barriers. |
| GC-17.11-12 | PASS | Shared gameplay assistance menu, explicit development policies for Endless and first Journey level; Core/mobile tests. |
| GC-17S.01-03 | PASS | Level/policy-versioned 1-3 stars computed from actual terminal Journey wins. |
| GC-17S.04-06 | PASS | Best-star retention, persistent additive migration, completion-based unlocks preserved. |
| GC-17S.07-08 | PASS | Read-only map/result contracts, truthful save feedback, real replay and migration tests. |

GC-16, GC-17 and GC-17S acceptance: PASS within the explicit development configuration and persistence limits below. No unlimited-session, production-balance or device-performance claim is made.

## Endless flow and policies

`GameConfiguration.endless` owns the seed, provider ID/version, refill measure/threshold/amount, queue bounds, active cargo/capacity bounds, stages and history/record policies.
`EndlessContentProvider.provide(EndlessRequest)` is synchronous, pure and deterministic. It returns authored templates; it is neither a general solver nor a procedural generator. IDs are namespaced by seed and committed sequence. Invalid/unavailable content leaves the real player action committed, reports a technical content issue and does not fabricate a loss or win. Retry is explicit.

Refill is an engine boundary. All candidate content is validated before one immutable commit: IDs, physical placement, layer/profile bounds, global blocker edges, reserved sources, queue/cargo/capacity limits, shared matching/recipe definitions and old area memberships. New blockers on old cargo are disabled by default. Old cargo is never silently repositioned; profile resizing requires an empty physical arena. Future wagon cargo counts toward the cargo bound.

The existing fleet supplies all three berths, queue, receipts, manifests and departure rules. Existing depot rights/contents, pending Future operations/reservations, held Consequence cargo, Linked groups, balance assignments and transformation lineage remain authoritative. New lineage roots are appended rather than replacing obligations. Finite completion does not win configured Endless; real dead ends still lose. End-run is distinct from win/loss and cannot continue.

Stages can use shipped cargo, completed roots, departed ships, completed waves and active time. The provider receives the stage and may vary new batch size, geometry, layers, blockers, conditions and mechanics. The development stages at 0/6/18 shipped cargo are evidence thresholds, not production difficulty. Density, graph depth and content diversity are template properties, not additional automatic stage metrics in this implementation. Existing active content is unchanged.

The default development run uses mixed cargo axes, sizes, colors/categories and global multiple blockers. A separate existing tactical fixture proves that a legal wrong-order move can lose. Five existing mechanic walkthroughs are reused inside Endless configurations and replayed through actual persistence.

## Persistence and ownership

`EndlessJournal` snapshot schema 1 contains owner, configuration/provider ID and version, seed, original session, explicit history policy, canonical command records and a materialized domain projection. The projection covers physical cargo/source/owner properties, train accessibility and receipts, arena geometry/blockers, fleet/queue/manifests/balance, stores/retrieval rights, areas, pending/reserved Future moves, Linked groups, matching definitions, transformation recipes/lineage/rights, elapsed time, stages, statistics and assistance usage.

Restore replays the existing engine against the trusted matching versioned provider/configuration and compares canonical data exactly. Corrupt, unsupported, wrong-owner or mismatched content is rejected as one operation. Nothing is partially published. A stateful/nondeterministic provider does not meet this contract. This is local integrity validation, not cryptographic anti-cheat.

Resume records a new incarnation with a new session ID/version, pauses the run and clears transient selection/hints and unsafe Undo/checkpoint history. It preserves spent rights and elapsed time. Old callbacks/commands cannot cross this boundary. Terminal results are rekeyed consistently; ended/lost snapshots do not offer Continue. The chosen policy is `barrierOnRefillAndResume`, not replaying old UI animations.

`LocalAppData.endlessProfiles` is additive to the existing schema 1, separate from Journey progress. Unknown fields and legacy Journey completion survive. `AppSession` checks profile identity epoch and same-profile run generation inside its serialized save queue. New runs revoke old leases; switching profiles prevents stale callbacks from overwriting another owner's record. Failed writes preserve the prior save and expose retry. Corrupt/future records are not silently deleted. Overwriting a record and ending a run require explicit confirmation.

Mobile uses the existing Mode detail artwork and enabled Start action, then a functional New/Continue entry. Gameplay reuses `DenseHarborScreen`, its fixed camera, automatic single-target sends and pause gate. Background/pause saves are version-based, not frame-based. Save failure stays visible; save-and-exit only leaves after a successful save. Controllers/listeners/timers are disposed with the run.

## Assistance and recovery

`AssistancePolicy` explicitly lists allowed modes, grants and maxima. Types: hint, existing Undo, storage capacity, retrieval, existing checkpoint, moves and time. Undo/checkpoint have no duplicate currency ledger. The first Journey development level and Endless entry have explicit development allowances; other levels do not gain unsolicited grants. No production economy is chosen.

Hints return a currently legal action for the current session/version using existing queries. They can point to a transfer, group action, transformation, pending-time action or available rewind. They do not claim a solution or reveal a solution sequence. Unavailable hints do not spend rights. UI selection for a hint does not automatically ship cargo. Mutations clear stale hints.

Grant proposals are pure. Dead-end recovery considers only a grant that actually creates a legal action; a hint, timer increment or useless capacity grant does not indefinitely defer loss. Helpers do not consume ordinary moves/turns, bypass matching, or resurrect terminal games. Expected-version checks reject double taps and stale calls. Durable grants close unsafe rewind history; subsequent Undo/checkpoint restoration preserves spent helper usage, granted effects and counters. Stars observe actual usage.

## Journey stars and visual contracts

`JourneyStarPolicy` has a policy version and explicit two-/three-star requirements. Requirements support move count, tracked active time, Undo/help/checkpoint use and named level-specific facts. Invalid bounds and contradictory third-star requirements are rejected. Time-based stars require tracked time; untracked time is not treated as zero.

`JourneyAttempt.finish` derives `JourneyStarAward` from the actual terminal engine outcome. Win yields 1-3; loss yields 0; an active or foreign state cannot award stars. Three stars must imply two. Existing development thresholds are fixtures only. There is no new mandatory timer or production threshold.

`JourneyLevelResult.starAward` is additive. Old results without it remain completed/unlocked with unknown stars. `JourneyProgress.bestStars(level)` returns the maximum valid win for the exact level/policy version, independently of best moves/time. Replays with fewer stars cannot lower it. One-star completion unlocks the same next level as before.

For later artwork patches, consume `JourneyMapNode.bestStars`, `starsKnown`, `maximumStars`, `JourneyStarPresentation.award`, `previousBest`, `isNewBest`, `saved`, and `ChapterSummary` read-only version/star metadata. `saved` distinguishes earned from successfully persisted. Unknown legacy values must not be drawn as an invented three-star result. Current presentation adds minimal text/semantics only, with no new star artwork.

Relevant files:

- Core: `src/rules/endless_engine.dart`, `session_snapshot.dart`, `assistance_engine.dart`; `src/entities/journey_stars.dart`, `journey.dart`; `src/development/endless_development.dart` (under `packages/game_core/lib`).
- Mobile: `application/endless_controller.dart`, `app_session.dart`, `harbor_session.dart`, `journey_controller.dart`, `local_app_data.dart`; `presentation/screens/endless_screens.dart`, `island_journey_route.dart`, `mode_screens.dart`; `presentation/prototype/dense_harbor_screen.dart`; `development/journey_campaign.dart` (under `apps/mobile/lib`).

## Validation and measured limits

- Core: 26 new tests, 556 total PASS. Existing Journey/global arena/mechanics suites remain included.
- Mobile: 19 new tests, 314 total PASS. Existing disabled-Endless assertions were updated to the newly authorized working Start behavior.
- Root Flutter analysis (Core/mobile/affected packages): clean. Dart format and Git whitespace check: clean.
- Android debug build: `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk`.
- Responsive actual commands/refill/save/resume: 320x568, 393x852, 430x932, 768x1024, 1440x900; Turkish/English and reduced motion. Existing global arena/Journey regression suites retained. 96-cargo transfer/save/reload verified.
- Short Windows Dart test VM/JIT measurement: 100 real commands 388,770 microseconds; JSON encoding 31,762 microseconds; replay 117,098 microseconds; snapshot 82,551 bytes / 101 records. Full parallel suite measured 547,854 / 54,822 / 223,462 microseconds respectively. These are diagnostic runs, not device or release benchmarks.
- No physical Android/iOS device was connected (only Windows/Chrome/Edge); no mobile FPS, battery or long-session guarantee.

The development bounds are 96 active/future cargo, 192 capacity units, six queued ships, 64 Undo entries and 20,000 journal records. Completed receipts/manifests/lineage and command history are retained exactly up to that record ceiling. There is no verified archival compaction. Growth and replay cost increase with the run; at the record ceiling commands return a technical `persistenceBudgetReached`, preserving state/save and producing no fake game outcome. Resume also needs room for its incarnation record. This is a finite technical persistence budget even though content supply has no finite authored horizon. Safe summary/checkpoint compaction is an open engineering issue, explicitly permitted for reporting by GC-16.19; unlimited play/save duration is not accepted or promised.

## Remaining decisions and Git safety

Production difficulty/stage thresholds, provider/content packs, assistance allowances/economy, star thresholds and any time conditions remain product decisions. Archival compaction and physical-device profiling remain technical follow-up. No new assets, packages, SDK/dependency upgrades, ads, purchases, backend, cloud or score economy were introduced.

Branch `develop`, HEAD `202dccb`. Existing staged PRO-04B and unstaged/untracked PRO-04C changes overlap the task's Core/mobile files. Their initial index and source baseline were saved outside the repository. The initial staged entries are preserved. No reset/stash/checkout/add/commit/push or workflow trigger was used. The requested three local commits were not created because overlapping pre-existing changes cannot be safely committed as isolated task stages without disturbing the user's index.

GC-18 readiness: `ProvenSolutionSource` is an interface boundary only; hints have no solver proof. GC-19 readiness: versioned deterministic provider interface and seed/sequence are available; current content is authored templates. Neither task, nor GC-20, was started.
