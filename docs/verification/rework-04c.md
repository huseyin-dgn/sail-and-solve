# Experience Rework 04C

2026-12-18 · develop · Completed. No commit/push.

## Production findings and result

**Canakkale Journey 2**, `advanced-generated-v1/17/1/areasAndTransformation/cycle/holding/shared/forward/0`: now loses at 6/9 after the second incorrect raw-cargo crossing, despite one legal transfer-point-to-storage move. Reason: `remainingCargoUnshippable`, never `noLegalMoves`.

The existing `journeyTwo` helper reproduces the actual commands. All wagons (including future wagons) are empty; every recipe accepts only active-wagon inputs. Core has no supported route returning storage/transfer cargo to a wagon. Thus every transformation is permanently unreachable. Both raw cargo items are rejected by every remaining ship's authoritative matching query. The ship queue and pending Future Move queue are empty; no assistance policy exists. Allowing all area/access/FIFO/LIFO rearrangements cannot change those properties. This is a proof covering every remaining transport loop, rather than a claim based on one unavailable merge.

Storing the first raw item before crossing the second also produces the same proven loss. Before the final crossing, the conservative check leaves play active. The correct production merge route still wins 9/9.

**Izmir Journey 3**, `advanced-generated-v1/17/2/allFive/manual/holding/shared/forward/0`: the actual 4/4 cargo, 6/6 weight, left/right 4/2, front/rear 3/3 manifest now loses with `irrecoverableShipBalance`.

The existing `izmirThree` helper reproduces it. A physically full manifest cannot accept additions. Existing assignments survive loads; no command rearranges cargo within a ship or transforms ship-owned cargo. Retrieval rights are zero and no assistance policy can grant any. The three linked members still reject individual retrieval; the independent output still reports `noRetrievalRights`. Arena blockage is not the cause. Other areas, future cargo and replacement ships cannot alter this immutable manifest, whose live roots must depart to complete Journey.

Both levels' **complete winning solutions** were independently replayed using the existing generator/certificate verifier against the exact compiled production configuration. Izmir validation covers the whole level, not only departure of the gold ship.

## Implementation and integration

Two small read-only proofs were added to `GameOutcomeEvaluator`. Actual undo/checkpoint recovery, incomplete LegalMoves queries, unknown goal/continuation policies and pending commands suppress them. Configurations with assistance and all Endless sessions bypass these finite-Journey proofs. No solver, recursive search, cache, trial session mutation or economic operation was introduced. Normal engine transitions store terminal outcomes; UI rebuilds consume existing queries.

Two enum values were appended, preserving earlier enum values and save contracts. Existing DenseHarbor/Journey result screens share localized TR/EN reasons. Production losses settle exactly once through JourneyController; duplicate saves do not write again, completion stars/next-level access are not granted, further commands are blocked, and restart creates a fresh session/outcome/settlement. Izmir's final modal confirmation and animation lead to the existing result panel at 320/375/393/430 widths and text scales 1/2.

04A removed HUD/train/camera controls remain removed. 04B balance preview, manifest and actual paid retrieval/reload remain functional. Old tests expecting interaction after these now-terminal states were updated. Source-mismatch dialogs and storage interactions use the same production helper before the final irreversible crossing. One outdated reduced-motion test expected the removed 0/24 HUD; it now checks the same authoritative progress values.

## Verification

SDK: `C:/dev/flutter/bin`. Widget runs used the existing `PROTOTYPE_FONT_DIR=C:/dev/flutter/bin/cache/artifacts/material_fonts` setup.

- **226 Core tests passed**: game_outcome, deadlock_transformation_regression, new rework_04c_outcome, rework_04b_retrieval, transformation, manual_cargo_balance, cargo_balance_final, cargo_balance_integration, future_move, consequence. Log: `build/rework-04c-core-final.log`.
- **43 production/widget tests passed**: ui_refinement_03_gameplay and rework_04b. Log: `build/rework-04c-production.log`. Additional explicit Canakkale source/queue/matching assertions passed in `rework-04c-production-proof.log`.
- **26 new outcome/transformation tests passed**: rework_04c and transformation_mobile. Log: `build/rework-04c-corrected.log`.
- Manual/Cargo Balance, Future Move and Consequence mobile tests passed in `rework-04c-mechanics.log`. That run's sole failure was the obsolete HUD assertion, fixed and verified by rerunning the full transformation file above.
- Journey progress/controller tests passed in `rework-04c-terminal.log`. The two new tests initially expected no loss-attempt record; the existing policy records failed attempts without granting completion. Corrected assertions pass in the 26-test run above.
- **18 result/Endless/native-interaction tests passed, 1 existing skip**: ui_refinement_03_chrome (native), journey_result_art, endless_loss_art, endless_exit_refinement, endless_persistence. Log: `build/rework-04c-results-final.log`. No skip was added.
- Mobile `flutter analyze --no-pub`: **No issues found**, `build/rework-04c-mobile-analyze-final.log`. Changed Core source/tests Dart analyze: **No issues found**, `build/rework-04c-core-analyze.log`.
- Changed Dart files formatted; final format and `git diff --check` clean.

Counterexamples include an alternative storage recipe that actually wins, LIFO release followed by a queued matching ship that actually wins, actual checkpoint recovery followed by transformation and win, paid retrieval/reload, partial imbalance, future wagons and pending/unknown/external continuation. Existing suites cover other-area moves, Future Move wait/cancel and incomplete transformation search.

Four real-scenario tests were also run before implementation. Initial responsive runs without the repository's test-font setup were repeated with that setup and passed. An initial analyze command from the repository root scanned historical `build/*/baseline` copies and reported unrelated missing imports; those copies were untouched. Analysis from the application directory and the changed Core scope is clean. No technical failure is converted into a gameplay loss.

## Files changed in 04C

Production source:

- `packages/game_core/lib/src/rules/game_outcome.dart`
- `apps/mobile/lib/presentation/prototype/prototype_l10n.dart`
- `apps/mobile/lib/presentation/prototype/dense_harbor_screen.dart`
- `apps/mobile/lib/presentation/widgets/journey_result_art.dart`

Tests/support:

- `packages/game_core/test/rework_04c_outcome_test.dart` (new)
- `packages/game_core/test/rework_04b_retrieval_test.dart`
- `apps/mobile/test/rework_04c_test.dart` (new)
- `apps/mobile/test/rework_04b_test.dart`
- `apps/mobile/test/ui_refinement_03_gameplay_test.dart`
- `apps/mobile/test/ui_refinement_03_chrome_test.dart`
- `apps/mobile/test/ui_refinement_03_render_test.dart`
- `apps/mobile/test/transformation_mobile_test.dart`
- `apps/mobile/test/support/refinement_03_journey.dart`
- `apps/mobile/test/support/rework_04b_scenes.dart`
- This report.

Existing user changes were retained, including the previous transformation_engine.dart changes. Production level data, recipes, linked rules, tolerances, allowances, economy, save format, assets and dependencies were not changed.

## Limits / handoff

Both requested production deadlocks are resolved; no implementation work remains in this scope. More general unproven transport/transformation loops retain the existing conservative policy. Actual Chrome/device verification was not performed; the native test is not browser evidence. No new result screenshots were generated. Full Core/mobile regression and 04D were not run.
