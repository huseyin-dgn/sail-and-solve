# Final Game Core delivery (2026-12-03)

Technical development acceptance, using the existing Flutter SDK and PRO-04D presentation. This supersedes older statements that solver/generator are absent or that normal development Endless always stops at 20,000 records.

## Task status

| Tasks | Result | Implemented / verified |
| --- | --- | --- |
| FIX-01.01-04 | PASS | Root cause reproduced in Chrome, finite/null arithmetic fixed, real startup/exhaustion/final-move win, restart and web resume. |
| FIX-02.01-03 | PASS | TR/EN availability and damaged Turkish strings corrected; mode-aware pause/navigation; stars, saves and helpers retained. |
| GC-18.01-04 | PASS | Real-engine search, exact state keys and central legal action enumeration. |
| GC-18.05-08 | PASS | Deterministic uniform-cost / greedy search, distinct outcomes and explicit bounded resources; exact-key pruning only. |
| GC-18.09-12 | PASS | Declared cost objectives, first-action tactical analysis, five mechanics and Linked/Future combination, replay certificates. |
| GC-18.13-16 | PASS | Verified hint API, finite Endless shipped-cargo horizon, offline CLI and actual bounded/replay tests. |
| GC-19.01-04 | PASS | Seeded typed construction, validated physical placements and acyclic same-/cross-wagon blockers. |
| GC-19.05-09 | PASS | Tactical wrong-ship loss, solver/replay acceptance, measured difficulty and structural diversity keys. |
| GC-19.10-12 | PASS | Normal/narrow/dense/irregular and layered profiles; five mechanics and a supported mixed profile. Budget failures are not verified content. |
| GC-19.13-17 | PASS | Development Journey registration adapter, guarded generated Endless provider, CLI export/batch, small verified content pack and tests. |
| GC-20E.01-04 | PASS with explicit archival policy | Canonical checkpoint + bounded suffix; complete settled wave components and transformation record prefixes summarized conservatively. |
| GC-20E.05-08 | PASS | Explicit compaction rewind barrier, schema 1 migration, semantic equivalence, multiple restores and actual commands beyond 20,000. |
| GC-20.01-09 | PASS | Existing command/lifecycle/fleet/ownership/star boundaries reused; solver/generator/registration integrated and required regressions run. |
| GC-20V.01-07 | PASS | Existing rendering data and interaction contracts retained; [presentation handoff](GAMEPLAY_PRESENTATION_CONTRACT.md) documents the real API. |

These statuses apply to the documented technical development profiles and budgets, not a finalized commercial campaign, arbitrary mechanics combinations, unlimited memory or physical-device performance.

## Critical limit root cause and fixes

`GameState.movesRemaining` previously clamped finite remaining moves against `1 << 52`. Windows Dart VM evaluates this as 4,503,599,627,370,496, while the real Chrome dart2js test printed **0**. A finite level such as the first Journey level (24 moves) consequently started with zero remaining moves on web. The business rule now clamps against the actual configured limit plus earned extra moves. Null remains explicitly unlimited; no large sentinel is used. The remaining-time upper bound also includes earned extra time.

The Chrome release application opened Journey at **Hamle 24 / Y?k 0/12**, performed a real transfer to **Hamle 23**, and restarted to the clean initial state. Endless opened at **Hamle ? / Y?k 0/6**, moved cargo, paused, saved/exited and continued, including after a page reload. Core Chrome tests separately prove real move exhaustion, final-move win, additional moves, finite/unlimited states, replay, solver and compaction.

The Flutter Chrome widget-test bootstrap stalled in the SDK's test iframe for both normal and wasm attempts. It is not reported as a passing Flutter Chrome suite. The passing evidence is the real Chrome dart2js Core suite and a real release Flutter Web application driven through its semantics controls using installed Chrome/Playwright. Native Flutter widget/controller suites also pass.

Endless had reused `journeyTitle` for its stage label, inadvertently showing Journey level-selection/settings actions. Those actions now depend on the domain mode; Endless uses Save and exit and its existing explicit End action. The generic Journey restart is absent in Endless. Existing artwork, the cream/gold panels, fixed camera and single-target automatic send remain.

## Solver and proof contracts

`PuzzleSolver` is in pure Dart Core, with Level Tools as its offline facade. It enumerates proposals through existing queries, commits through `GameEngine`, and never enables a forbidden route. It covers ordinary/depot/retrieval/area transfers, all linked distributions, valid balance loading, Future start/wait/until-next/cancel, visible or internal transformation choices, permitted grants and existing Undo/checkpoints. Incomplete rule queries cannot prove a dead end.

`gameStateFingerprint` uses exact canonical strings, not a hash. It includes cargo identity/ownership/properties, blockers, fleet/queue/manifests, LIFO stores, reservations, areas, groups, balance sequences, lineage, runtime allowances/counters, versions, time and dynamic policy data. Reachable rewind ancestors/checkpoints are included when they can affect play. Histories that cannot be used under the policy are not repeatedly serialized. Opaque pure callbacks are trusted versioned content; authors must bump level/content versions when changing their implementations.

Uniform-cost search supports command count, consumed move count or assistance usage. It reports optimality only for complete uniform-cost results under the declared objective/horizon; a greedy result is never minimal. Time is frozen at the supplied domain elapsed time during offline search; this is not a real-time execution-duration guarantee. The solver does not introduce simulated UI animation time.

Statuses: solved, unsolvable, unknown, budgetExhausted, cancelled, invalidLevel, unsupportedMechanic, internalError. Depth/state/expanded-state/estimated-key-byte/time budgets are explicit. Wall-clock limits are machine-dependent; deterministic state/depth limits are reproducible. Byte accounting is an estimate for retained search keys, not a hard process RSS cap. No search runs on widget rebuild or animation frames. Large searches belong in offline tooling or a separately managed worker, not an unrestricted synchronous UI call.

Certificates contain versioned level/content and state fingerprints, ordered actual commands, expected intermediate states, final state, cost metrics, budget and optimality metadata. Independent JSON replay verifies real success and recomputes costs; it does not prove a serialized optimality assertion by itself. `CertifiedSolutionSource` binds an exact state. `HarborSession.useProvenHint` passes a certificate through Core validation and the existing hint allowance; it selects/highlights without shipping. Invalid/stale proofs spend nothing. Hidden matching/recipe rules are not exposed. The default player hint remains a legal-action hint; no new solver button or visual design was added.

Endless search requires an explicit finite shipped-cargo objective. Such a certificate is never a proof of infinite survival and is not treated as an ordinary Journey win hint.

## Generator and content tools

`GenerationConfiguration` controls a seeded cargo range, supplied ArenaProfile/regions, weighted typed physical shapes, orientation percentage, color/category variety, layers, density bounds, graph targets, ship capacity range, store/retrieval/move/time/helper policies, mechanic profile, attempts and solver budget. The current shape builder accepts footprints up to 64 world units per side; larger shapes are explicitly unsupported. Geometry determines capacity; 96 is not a universal generator limit.

Construction is constrained and deterministic, followed by geometry validation, real startup, solver, independent replay and `VerifiedContentRegistry` registration. Matching rules and actual cargo capacities are generated together. Active berths remain exactly three; extra ships use the existing FIFO queue. Unmet density/capacity/graph constraints or an unproved search result reject the candidate. Attempts and batches are bounded. No heuristic result is promoted to a production level.

Difficulty reports actual cargo/units, footprint-area ratio, accessible fraction, graph depth/direct blockers, diversity, branching, proof length and real solution costs. Initial tactical branches are measured for the tactical profile; unmeasured global critical decisions remain null. Structural keys include geometry, edges, capacities and mechanics, excluding mere color/ID renaming. Production difficulty weights, thresholds and star policies remain undecided.

The development pack at `packages/game_content/development/manifest.json` records **13 verified of 14 candidates**: tutorial, tactical, narrow, dense, irregular, five mechanics, Linked/Future, 30 and 48 cargo. Each accepted JSON has materialized data and a replay certificate. The 96-cargo candidate exhausted its explicit budget and has no verified level export. The 48-cargo pack example uses a declared 96 MB key budget; the stricter 64 MB test run correctly reports exhaustion. A larger budget is an explicit tool setting, not evidence of universal solvability.

`GeneratedLevel.journeyLevel` supplies versioned development metadata and explicit optional stars without replacing the existing eight-level campaign. Registry collisions are rejected against the full content fingerprint. `VerifiedGeneratedEndlessProvider` uses the existing provider interface and validates a candidate in a finite merged fleet/depot context; occupied/incompatible cases and failed candidate proof use the explicitly supplied authored fallback. The application's default authored provider remains available. Infinite future solvability is never claimed.

From `packages/level_tools`:

```text
dart run bin/level_tools.dart generate --seed 7 --cargo 6 --out level.json
dart run bin/level_tools.dart verify --config level.json
dart run bin/level_tools.dart solve --config recipe.json --out proof.json
dart run bin/level_tools.dart alternatives --config recipe.json --out branches.json
dart run bin/level_tools.dart generate --config recipe.json --batch 4 --out batch.json
dart run tool/build_development_pack.dart ../game_content/development
```

CLI recipes/exports are versioned generated content. Named CLI arena profiles are normal/narrow/dense/irregular; the Dart API accepts custom supported regions. Unknown configuration fields and unsupported export versions are rejected. There is no claim of importing an unspecified third-party level format.

## Checkpoints, archival and migration

`EndlessJournal` schema 2 stores a validated canonical checkpoint plus the short subsequent command suffix. It restores full live ownership/geometry, ships/balance, stores/areas, pending reservations, linked configuration, transformation lineage/sequence/rights, provider sequence/stage, statistics and assistance. It hydrates through validated domain constructors, checks counters/reservations/geometry, then compares the canonical result. Checkpoint creation serializes and independently hydrates before changing either state or journal; rejection preserves the old journal. The existing serialized profile/run lease save boundary remains authoritative for disk writes.

The development configuration explicitly checkpoints every 128 records. Compaction is a documented rewind barrier, preserving allowance totals/spent counters but closing unsafe old Undo/checkpoint history. Resume/refill barriers remain. Schema 1 replays and validates before migration; an old valid record at exactly 20,000 entries migrates and accepts new commands. Failed migration/save does not replace the last valid local record. Future schema, wrong owner/version and malformed states reject atomically.

`settledPrefixWaves` is opt-in for an `EndlessArchiveCompatibleProvider`. Such providers use cumulative statistics and fresh seed/sequence namespaces, never archived manifest details. Core validates fresh physical ID namespaces. Whole completed wave components can be archived only when every affected live descendant has shipped, no pending source refers to it, manifests are whole, and transformation records form a safe chronological prefix. Root/physical-shipment/ship/wave totals replace those historical details exactly. Transformation sequence offsets, Future issue sequences, rights and mechanic usage never reset. Receipts, departed trains, obsolete edges/groups and completed operations are removed only with their safe archived components.

Opaque state callbacks (custom goals/continuations/checkpoint authorization) conservatively retain detailed history. Mixed lineage/manifests and non-prefix transformation records defer archival. Their journal still checkpoints, but necessary retained domain details may grow. The system does not promise constant memory for arbitrary history-dependent policies; such content needs a separate proven summary contract. Archived summaries are not presented as full historical manifests. The rollback guard/record ceiling remains a technical fallback if checkpoint validation repeatedly fails; normal configured development runs no longer stop at a lifetime record count.

`endlessSemanticFingerprint` normalizes only safely archivable detail and the explicit rewind barrier fields. Tests compare reference, compacted and restored states and execute the same following commands; equal scores alone are not accepted as equivalence.

## Verification and measurements

- Core: **24 new / 580 total PASS**. Mobile: **3 new / 321 total PASS**; PRO-04D already supplied four tests beyond the previous 314-test report.
- Game Content: **1 PASS**. Level Tools: **1 PASS**, including real CLI processes, corrupt certificate and invalid-input rejection. Total native tests: **903**.
- Chrome dart2js: **17 PASS** for limits, solver/proof and compaction. Real release Chrome application smoke also passes startup/transfer/restart/Journey return/Endless save/continue/page reload.
- Full static analysis clean; format and Git whitespace checks clean. Android debug APK and release Flutter Web builds pass. Existing SDK/dependency versions retained; two existing placeholder packages were initialized using offline workspace resolution.
- Existing Journey/star/migration/profile/helper/global-arena/mechanics, tap/drag/reduced-motion and five-size responsive suites pass, including the 96-cargo technical capacity checks.
- Diagnostic Windows Dart VM/JIT development pack: tutorial 149,830 us / 12 states; transformation 177,577 us / 47 states; 30 cargo 934,647 us / 536 states; 48 cargo 1,931,147 us / 1,393 states / 73,763,366 estimated key bytes; 96 cargo 1,471,039 us then budgetExhausted / 586 states / 63,938,510 estimated key bytes.
- Checkpoint fixture: 6,168 bytes. Across 240 real cargo commands, periodic snapshots ranged 6,199-20,352 bytes, 234 shipped cargo/117 ships/21 waves archived, suffix one entry at the endpoint. Independent reference normalization and the full suite add measurement overhead.
- 20,100 actual clock commands: 157 checkpoints, nine suffix entries, final snapshot 13,268 bytes. The full concurrent Windows run (also constructing/replaying the exact-limit legacy case) took 5,833,605 us; final restore 4,927 us. Chrome equivalent took 10,456,500 us with a 3,200 us restore. These are accelerated diagnostic cases, not hours of device play.
- No physical Android/iOS device was connected; Windows/Chrome/Edge only. No release-mobile FPS, battery or unlimited runtime guarantee.

Build artifacts: `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk`, `apps/mobile/build/web/`. Raw diagnostic logs are outside the repository under `C:/dev/final-*.log`.

## Git and remaining product decisions

Started on `develop`, HEAD `7dfe7e7a60ee55a8209bf5d61a27be8836d4ca82`, with nine tracked PRO-04D changes and its untracked art/style/tests/document. The initial index/source baseline was copied outside the repository. The staged entries remain unchanged; HEAD remains unchanged. No reset, stash, checkout, add, commit, push, workflow trigger, paid service or cloud action was used. No local commits were created because task fixes overlap the user's uncommitted presentation files. New/changed task files are visible for review; the visual assets and scene geometry were retained.

Production star thresholds, difficulty curve, helper economy, final campaign/content counts and a future visual composition remain product decisions. A universal optimal solver at large scale and unrestricted archive summaries are not claimed. No new art, audio, economy, backend or release-store work was started. See the linked presentation contract for the next visual patch.
