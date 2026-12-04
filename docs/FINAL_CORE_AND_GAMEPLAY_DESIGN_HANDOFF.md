# Final Core + gameplay design handoff — 2026-12-04

**Technical regression is passing. The full approved visual redesign is not complete: visual acceptance is PARTIAL.** The implementation is playable and reviewable locally, but it should not be presented as matching the approved reference.

## Acceptance status

| Task | Status | Evidence / remaining scope |
| --- | --- | --- |
| FIX-01 | PASS | Finite/null limits, actual exhaustion/final-move win, Chrome Core tests and real release Journey 24→23→24 restart. |
| FIX-02 | PASS | Start, restart, pause, mode-aware navigation, Journey progression and Endless save/continue/reload tests retained. |
| GC-18 | PASS | Existing solver, bounded outcomes, replay certificates and five-mechanic proofs pass current Core/Chrome regression. |
| GC-19 | PASS within documented development scope | Existing bounded generator, rejection and registration tests pass. Generated 30/48 multicolor fixtures now also render after independent replay. The 96 generator candidate remains unverified budgetExhausted. No solution-first generator extension was added. |
| GC-20 | PASS | Existing integration, assistance, persistence, ownership, stars, Journey and Endless tests pass. |
| GC-20E | PASS | Current compaction/migration/restore/equivalence tests; 20,100 actual clock commands, 157 checkpoints. Existing conservative archival policy retained. |
| GC-20V | PASS | Existing presentation contracts consumed; no second gameplay authority or render-created blocker. |
| DES-01 | PARTIAL | Integrated sea/quay, three berths, crane and yard; environment composition and finish below reference. |
| DES-02 | PARTIAL | New parameterized vector cargo/hull/environment graphics and manifest; no production-quality raster/model asset package. |
| DES-03 | PARTIAL | Shared silhouette, real depth order, physical layouts and generated adapter; projection/contact shadows remain simplified. |
| DES-04 | PARTIAL | Real HUD/time/helpers/selection/storage and wide side panels; reference-level HUD styling and dense-screen readability incomplete. |
| DES-05 | PARTIAL | All five existing mechanics remain playable with real overlays/controls and active-only landscape labels; specialized scene art/effects incomplete. |
| DES-06 | PARTIAL | Existing real-event animations/reduced motion retained with new art; distinct polished effects for every specified action not complete. |
| DES-07 | PARTIAL | Existing real Journey stars/results retained; saved Endless end-run summary added and tested. Full requested result/star animation treatment incomplete. |
| DES-08 | PASS | Landing header width/centering fixed structurally; logo center asserted at two sizes; real before/after Chrome captures. |
| DES-09 | PASS for technical integration | Actual app, native tests, Chrome, responsive layouts and builds verified. Visual quality remains separately PARTIAL. |

The original reported `315 successful / 3 failed` log was not present. Baseline full mobile execution already passed **321/321**, including the corrected exact pause selector and approved 42-pixel map-node expectation. The unknown third historical failure could not be identified from the available passing logs; no speculative repair or assertion weakening was made.

## Delivered changes

The rendering technique is **Flutter Canvas procedural 2.5D**, not true 3D. [Implementation report](DES_GAMEPLAY_IMPLEMENTATION.md) documents art sources, coordinate/hit-test contracts, all 14 visual review dimensions, animation boundaries and limitations. [Asset manifest](../assets_source/quayside/manifest.json) identifies the parameterized graphics and reused project textures.

Own source changes in this task:

- New `quayside_cargo_art.dart`, `quayside_ship_art.dart`, `quayside_environment.dart`, `quayside_layout.dart`, `quayside_endless_statistics.dart` under `apps/mobile/lib/presentation/prototype/`.
- Modified `dense_arena_canvas.dart`, `dense_harbor_screen.dart`, `harbor_game_art.dart`, `harbor_arena.dart` to consume the new live presentation.
- New `apps/mobile/lib/development/generated_arena_level.dart` validates replay before creating a renderable development arena.
- Modified `apps/mobile/lib/presentation/screens/endless_screens.dart` for real cumulative statistics and an end-run summary that follows successful saving.
- Modified `apps/mobile/lib/presentation/widgets/landing_scene.dart` for structural logo centering.
- New `apps/mobile/test/quayside_review_test.dart`; extended `endless_widget_test.dart` and `landing_scene_test.dart` to assert real final totals and horizontal alignment.
- New `tools/redesign_chrome_review.py`, `tools/redesign_fixture_review.py`, separate development-only `apps/mobile/lib/development/visual_review_main.dart`, review captures/comparison, asset manifest and these two handoff documents.

Existing Core, content and tool implementations were inspected/tested and preserved rather than rewritten. The approved Journey map, island positions, node colors/sizes, real stars and existing account/menu/settings artwork remain. No SDK upgrade, new dependency, campaign rebalancing or economy feature was introduced.

## Tests and builds

| Check | Actual result |
| --- | --- |
| Core native | 580 PASS |
| Game Content | 1 PASS |
| Level Tools (real CLI processes) | 1 PASS |
| Mobile | 339 PASS, up from the initial 321 |
| Native total | 921 PASS |
| Chrome Core: limits, solver, compaction | 17 PASS |
| Release Chrome application | Startup, first transfer, restart, Journey navigation, Endless save/continue/reload; no JS page errors. Final review also covers responsive captures and the saved end-run result. |
| Analysis | No issues found |
| Format / Git whitespace | Checked; no whitespace errors |
| Android debug | `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk` |
| Flutter Web release | `apps/mobile/build/web/` |

Final logs are copied into `docs/verification/redesign/`; originals remain under `C:/dev/sail-redesign-*.log`. The known SDK wasm dry-run warnings do not prevent the successful JavaScript release build; no wasm build success is claimed. Flutter browser widget-test bootstrap was a limitation of the prior technical run; current browser evidence is real release Chrome plus pure-Dart Chrome Core tests.

Meaningful regressions found and resolved during this work: the added timer line reduced the 852×393 Consequence holding-strip drag area; short landscape now keeps time inline. Compact portrait retains its own time label, verified in both TR and EN. Below 360 pixels wide, Undo now sits in the depot row to give the status/cargo counter more room. Initial new review assertions incorrectly assumed a shared dock ID across fixtures; those now assert every actual loading point ID. Existing tests were not removed, skipped or loosened.

## Screenshots and visual comparison

Open [comparison.html](screenshots/redesign/comparison.html). All app/fixture images reside in `docs/screenshots/redesign/` and are distinguished from the approved reference.

Release Chrome captures include entry before/after, account form, Journey map, normal gameplay, selected cargo/eligible ships, first transfer, pause, portrait/landscape, six responsive sizes, Endless gameplay/resume and end-run result. Separate **actual Chrome development-build** `review-*` captures include five mechanics, a real pending Future operation, real terminal win/loss, layers/multiple blockers and 30/48/96 technical examples. Generated 30/48 captures preserve actual multicolor geometry and certified content. The review build is at `apps/mobile/build/visual-review/`; it is not the production application entry or campaign registration.

The reference is **never** a runtime background. Additional native test-runtime captures are actual Flutter rendering, not mockups, and are labeled `fixture-*`; they are not described as Chrome screenshots. Native captures have test-font fallback artifacts; the `review-*` Chrome captures should be used for visual/typographic review.

## Performance and open work

Current diagnostic native compaction run: **20,100** actual clock commands, **157** checkpoints, **9** suffix records, **13,268** final serialized bytes; approximately **7,621,615 µs** for the accelerated test and **5,834 µs** restore on this run. Chrome equivalent recorded **9,070,901 µs**, **2,400 µs** restore. These are synthetic diagnostics with test overhead, not device-play or FPS measurements.

No physical Android/iOS device was tested. No 60 FPS, battery or unlimited-memory claim is made. High-density scenes and generated layouts may have sub-44-pixel direct cargo silhouettes; the existing accessible cargo picker is retained. Static scenery/per-cargo repaint isolation and existing image caching are used; GPU/frame profiling remains open.

Remaining visual work is substantial: higher-quality consistent cargo/ship/environment materials, richer shared lighting and contact shadows, reference-level camera/composition, refined compact HUD/helpers, dedicated mechanics animation/art and complete result/star effects. The illustrative ship hold uses real cargo but not exact Cargo Balance placement coordinates. Transfer flights use destination-center anchors rather than final individual load positions. Existing tall campaign arenas and sparse generated geometry have not been distorted to imitate the reference density.

The separate authored 96-cargo fixture is verified by real replay; the generator's 96-cargo candidate is **not UNSOLVABLE**, not accepted production content and not a maximum game capacity. Arbitrary large-scale solver success is not promised.

Next work should start from the preserved current tree and the visual comparison, replacing the simplified art/projection and completing the listed DES details. Final visual approval remains with the user. Do not mark the overall requested redesign complete based solely on these passing technical checks.

## Git preservation

Branch remains `develop`, HEAD `7dfe7e7a60ee55a8209bf5d61a27be8836d4ca82`. The existing large modified/untracked technical tree was preserved. The initially empty index remains empty (before/after SHA-256 of the staged patch is the empty-file hash). Baseline tracked diff and original prototype source were copied outside the repository to `C:/dev/sail-redesign-baseline/` for comparison/rollback.

No reset, stash, checkout, staging, commit, push, GitHub Actions, paid service or remote publication was performed. Build outputs and task changes remain local. The repository already contained prior changes that are unrelated to this task; this report's file list distinguishes the new work from that earlier baseline.
