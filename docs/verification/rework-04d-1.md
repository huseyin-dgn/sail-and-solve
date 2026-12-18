# Experience Rework 04D-1

2026-12-18 · develop · Completed for visual review. No commit/push.

## Presentation changes

The reference `assets_source/gameplay_final/SAIL_SOLVE_GAMEPLAY_REFERENCE.png` was opened and inspected; 04A/04B/04C reports were read before editing. The latest request for simpler toy art takes precedence over the reference's industrial details and removed HUD/train elements.

- Shared vector toy cargo: broad lid, rounded lid corners, compact front and side faces, three/five soft grooves, bright established cargo colors and restrained shading. Square, horizontal-long and vertical-long use distinct proportions and orientation-aware drawing, without stretching a common raster. The same art reaches arena, depot, ship manifests, actual ship cargo and transformation previews.
- Physical painting, selection contour and gestures retain the original exact physical polygon/clipper. Selected cargo has a light contour with a dark separating edge. Blocked cargo retains its color and gets a lock instead of dark overlays. Compound R/L/T/layer text is replaced by small actual-mechanic icons and necessary weight. Screen-reader descriptions retain color, size, weight, group, delay, layer and blocking information. Mystery stays neutral with a question mark until Core reveals it.
- Warm quay slabs replace the dense 40-pixel tiled board. Staggered low-contrast seams and a quieter mooring rim reduce the technical grid/hazard border. The existing arena padding, camera projection, physical placement, order and support rules remain authoritative. No decorative train strip returns.
- Ship base art is unchanged. Loaded thumbnails use the common toy art. The acceptance chip remains; balance-needed and full-manifest indicators distinguish those states. 04B preview, manifest and paid retrieval remain intact. Linked groups now use fine connectors and small chain shapes rather than oversized dark strokes/discs.
- Transformation modal: actual selected inputs, authored recipe icon/arrow and actual authored outputs form a large visual equation. Empty input positions are explicit selection placeholders. Recipe icons and tappable cargo cards replace the checkbox list. Selected cards use a clear check; incompatible cards show a muted lock. Existing rights, Core explanations, stale-session checks, confirmation protection, committed animation and scrollable content/pinned actions are retained.
- Compact A/B layout stays horizontal. The actual valid target area gains an inbox icon/mint surface. Only a real current legal transfer selection enables the transfer button. Bidirectional arrows label the current direction. Transfer tests execute the real command and check actual transfer-point ownership and animation completion.

No Core, level, recipe, tolerance, retrieval right, linked policy, economy, save, menu/map/shop or approved result-screen changes were made. A SHA-256 comparison of all pre-existing Core source files reports **0 changes during 04D-1** (`build/rework-04d-1/core-hashes.json`). Earlier user changes, including 04C, were retained.

## Asset and performance budget

**New runtime assets: 0 files / 0 bytes.** No new raster sheet, ImageGen call, dependency or pubspec change was needed. Runtime binary size was not measured. The new cargo art does not decode images; existing ship/background images continue through Flutter's shared cache. Drawing is bounded (at most five grooves); no per-cargo controllers, timers or perpetual effects were added. Existing RepaintBoundary and reduced-motion mechanisms remain. No device FPS claim is made.

## Targeted verification

SDK `C:/dev/flutter/bin`; native widget runs use the existing `PROTOTYPE_FONT_DIR=C:/dev/flutter/bin/cache/artifacts/material_fonts` setup.

- **72 passed**, `build/rework-04d-1/interactions-final.log`: transformation_mobile, ui_refinement_03_gameplay, rework_04b, consequence_mobile. Includes actual recipe commits, double confirmation/stale guards, TR/EN responsive transformation access, 320/375/393/430 widths, large text/SafeArea, actual linked restrictions and retrieval/reload.
- **36 passed**, `targeted-final.log`: physical_mystery_flow_mobile, premium_arena_camera, linked_cargo_mobile, manual_cargo_balance_mobile, cargo_balance_mobile. Covers unknown-color neutrality, camera/geometry contracts, actual group moves and pending operations, preview, retrieval and reduced motion.
- **6 passed**, `screenshots-final.log`: new production visual/interaction tests, real selected transfer target and actual completed transfer, real split preview/commit, and dense production selection.
- **5 passed**, `physical-final.log`: physical_content_integration and physical_mystery_flow_mobile after the final screen-reader update. Includes diagonal polygon corner exclusion, exact physical geometry/layer order, real certified Journey and pending-group state. Mystery overlaps the 36-test group above.
- The initial targeted run also passed all **10 rework_04a tests**, including removed controls, arena width, real hit access and SafeArea/large text. Log `targeted-first.log`. Its sole failure was the old `? ×` combined text expectation; the test now verifies separate question mark/lock and the actual neutral painter color, and passes in the final runs. No tests were removed or skipped.
- These groups cover **128 distinct targeted tests**; repeated checks are not counted twice. General Core/mobile regression was not run.
- `flutter analyze --no-pub`: **No issues found** (`analyze-final.log`). The final physical-token semantic update was also analyzed separately with no issues (`physical-analyze.log`). Dart format and `git diff --check` are clean.

## Six visual evidence files

All six final PNGs below were actually opened and inspected, then compared with the opened reference. They are native Flutter widget renders, not Chrome or physical-device captures. Exactly six dedicated evidence paths were used; revisions overwrite those same paths.

| Path under `build/rework-04d-1/screenshots/` | Size | Actual content |
| --- | --- | --- |
| `journey.png` | 393×852 | Production Istanbul Journey 1; preserved captain/currency/logo/title/controls |
| `iphone-se.png` | 375×667 | Same real production level, with SafeArea |
| `dense-small.png` | 320×568 | Production Rotterdam Journey 25, area B; real dense inventory |
| `dense-toys.png` | 393×852 | Same area; seven genuinely visible loads, selection, weight and linked group |
| `transformation.png` | 393×852 | Real Canakkale Journey 2 split: one raw input → two actual recipe outputs |
| `transfer.png` | 393×852 | Real Canakkale Journey 2 selection and legal A→B target; command is then executed by the test |

The dense area is selected from compiled production content by visible-cargo count. No fixture cargo was added, spread out or revealed to fill the screen. Screenshot tests explicitly precache the existing harbor background as well as visible image widgets.

## Visual comparison and remaining limits

The new design is cleaner and less metallic than both the old sprites and the reference: fewer grooves, softer color surfaces, a visible compact front face, quieter paving and smaller linked connectors. The transformation equation is visually dominant instead of a technical input list. The retained ships/header/depot/buttons continue the existing maritime identity. The removed HUD, train band and camera/finger buttons stay absent.

The reference has many deliberately arranged large cargo objects. Real starting levels expose only a few top loads; the original physical camera/layout and occlusion remain unchanged, so these renders have more empty working space. The physical silhouette stays closer to the original orthographic footprint than the reference's sculpted perspective. At **320×568 in the dense production area, direct cargo footprints can remain below 44 pixels and tiny weight badges are less readable**; the existing full-size `Yük seç` inventory route remains available. This package does not invent larger hit areas over neighboring cargo or change physical geometry/camera to hide that limit. Basic 320-pixel production interaction and modal/footer access pass existing responsive tests.

Visual approval is left to the user; passing tests are not design approval. No actual iPhone/Chrome run or APK-size measurement was performed. 04D-2/tutorial work and 04E were not started.

## Files changed in this package

Under `apps/mobile/lib/presentation/prototype/`:

- `quayside_cargo_art.dart`
- `physical_cargo_token.dart`
- `gameplay_final_art.dart`
- `premium_harbor_art.dart`
- `balance_deck.dart`
- `transformation_widgets.dart`
- `consequence_widgets.dart`
- `linked_cargo_widgets.dart`
- `dense_harbor_screen.dart`

Tests: `apps/mobile/test/rework_04d_1_test.dart` (new), `apps/mobile/test/physical_mystery_flow_mobile_test.dart` (updated visual/privacy assertion). Report: this file. Scoped pre-edit copies and a task-only patch for the snapshotted presentation files are in `build/rework-04d-1/`; the pre-existing untracked balance-deck change is described above rather than claimed as a baseline snapshot.

