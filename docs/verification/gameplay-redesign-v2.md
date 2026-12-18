# Gameplay redesign V2

2026-12-13 · develop · no commit/push.

## Reference and scope

The requested `assets_source/gameplay_final/reference.png` is absent. Opened and
inspected `assets_source/gameplay_final/SAIL_SOLVE_GAMEPLAY_REFERENCE.png` instead:
the 941×1672 control-room reference matching the supplied V2 specification.
The reference is not used as a screen background. Independent generated assets
and real widgets supply the scene, controls and data.

Entry source snapshots and mobile/Core hashes are in
`build/gameplay-redesign-v2/baseline/`. Earlier dirty changes were preserved.
Game Core, configuration IDs/content, rewards, XP policy, economy, saves,
controllers and settlement rules were not edited.

## Presentation changes

- Panoramic bridge with metallic blue window frames, Istanbul and decorative
  monitors. Live name/level/XP, avatar, logo and wallet above it. Existing `/store`
  and `/settings` routes serve the plus and settings buttons.
- Real catalog name and level badge on the center sign; actual Endless stage.
  One raised ice-blue/white metric strip replaces the three cream cards. Live
  counters and pause command remain. The existing information popup is retained.
- Rounded layered metal arena rim and warm cream beveled stone grid replace the
  old gray textured surface. Decorative grid cells do not change logical geometry.
- Default rectangular camera uses .94 vertical foreshortening. Quarter-turn,
  isometric and zoom options remain; paint and hit testing share the same
  invertible matrix. Authored physical polygons/layers and Core rules are intact.
- New shallow roof-heavy corrugated container sprite, tinted by actual cargo
  color, with vertical orientation based on the actual footprint. Selection,
  blocking, mystery, linked, delay and weight indicators remain attached to the
  existing tokens. Mystery cargo and wagon previews respect color masking.
- New empty steel cargo ship sprite with white bridge and anchor. Three actual
  active berths, capacity/matching/lock cards, manifests, reservations, balance,
  arrivals, departures and cargo retrieval retain existing callbacks.
- Consequence controls move to the arena's left side in portrait. Real area
  buttons, direction and transfer targets remain; height accounts for multiple
  transfer points. The bounded panel scales with the available viewport. Tablet
  side-dock selection and landscape scrolling remain supported.
- White/cream storage panel, independent yellow warehouse icon, inset capacity
  slots and existing storage undo. Capacity is not fixed to four.
- Larger locomotive/wagons, painted rails and bounded noninteractive thumbnails
  from actual wagon inventories. No extra draggable cargo/controller is created.
- Blue undo, purple hint and green cargo selector skins. Counts and disabled
  states are real; additional existing assistance remains accessible by scrolling.
- Future Move and transformation controls retain real command bindings. Cargo
  Balance, pause, result and other non-gameplay screen layouts were not redesigned.

## Independent assets

Under `apps/mobile/assets/art/gameplay_final/`:

| Asset | Dimensions | Bytes | Source |
| --- | --- | --- | --- |
| bridge.webp | 1100×366 | 85,666 | imagegen, opaque panorama |
| ship-v2.webp | 512×368 | 31,874 | imagegen, compact front three-quarter alpha |
| cargo-v2.webp | 374×192 | 12,252 | imagegen, neutral alpha roof for runtime tint |
| locomotive-v2.webp | 359×172 | 30,752 | trimmed/optimized existing independent sprite |
| wagon-v2.webp | 320×98 | 11,734 | trimmed/optimized existing empty wagon |
| depot-v2.webp | 128×114 | 5,796 | imagegen, alpha |

Built-in imagegen used the approved image as a style/composition reference for
each independent sprite/environment. Generated source PNGs remain in the Codex
generated-images folder; optimized WebP copies are in the repository. Existing
assets were preserved. No new dependency was added.

## Validation

- Changed Dart files formatted; `git diff --check` PASS.
- Delivery mobile analysis: no issues (`analyze-delivery.log`).
- The initial integration exposed a missing ship-adapter reference, tablet dock
  constraints, and text-scale/multiple-transfer-point overflows. Corrected them
  without removing tests, weakening functional assertions or adding skips.
- Corrected targeted package: **65 passed, 0 failed**, including render scenarios,
  24 HUD size/language/scale combinations, camera/side docks, Consequence and
  transformation (`fixes-final.log`). Earlier targeted suites additionally
  exercised Future Move, Linked Cargo, Cargo Balance, drag-only wins, occlusion,
  storage and spatial hit testing. Overlapping runs are not summed.
- Full mobile regression: **942 passed, 0 failed, 20 existing skipped**
  (`full-mobile.log`, 15:49). Skips retain the existing legacy/compiled-content
  feature-flag contracts documented in Step 02; no new skips were added.
- After that full run, the final visual comparison prompted a compact front
  ship sprite, grounded train/wagon placement, continuous sidebar framing,
  icon-based transfer direction, and consistent water behind legacy berths.
  The final targeted result is recorded below. These are presentation changes;
  the full package was not repeated.
- No separate Core run: Core sources unchanged. No hosted/provider/device tests
  or FPS/memory measurements; no 60 FPS guarantee is claimed.

## Screenshots and visual limits

Flutter widget-render captures with loaded fonts and assets, under
`build/gameplay-redesign-v2/screenshots/`:

- journey-standard.png
- journey-dense-stacks.png
- endless.png
- consequence.png
- future-move.png
- transformation.png
- small-phone.png

Additional linked-cargo, second-area and filled-storage captures are retained.
The aspect-preserving side-by-side comparison is `reference-comparison.png`.
These are not physical-device screenshots. Runtime cargo counts, positions,
capacity, restrictions and enabled mechanics differ from the illustrative
reference; they were not replaced with its sample values or layout. Dense and
special-mechanic captures exercise genuine session commands/content fixtures.

Visual implementation follows the reference composition with scalable native
frames and independent raster artwork rather than a pixel-identical composite.
One empty blue ship asset is shared between berths; actual acceptance colors are
shown on their cards. Adaptive short-screen composition suppresses decorative
top content to preserve arena usability. The full reference scene cannot appear
at the same proportions in the shortest/landscape viewports. No claim of exact
pixel equality or real-device visual/performance acceptance is made.

## Files and diff scope

Changed existing lib sources relative to V2 entry:
`arena_camera_projection.dart`, `consequence_widgets.dart`,
`dense_arena_canvas.dart`, `dense_harbor_screen.dart`, `gameplay_final_art.dart`,
`physical_cargo_token.dart`, `premium_harbor_art.dart`, `quayside_cargo_art.dart`,
`quayside_layout.dart`, `step01_information_depot.dart`.
Paths are under `apps/mobile/lib/presentation/prototype/`.

`apps/mobile/test/gameplay_final_render_test.dart` writes the required V2 capture
paths. New files are the WebP assets and this report. The pre-existing untracked
files remain untracked. `pubspec.yaml` already registered the gameplay asset
directory before this task; its previous diff is not a new dependency change.

The repository-wide tracked diff includes earlier work and omits untracked files;
the final diff summary is recorded below separately from the V2 baseline hashes.

```text
 .../prototype/arena_camera_projection.dart         |   2 +-
 .../prototype/consequence_widgets.dart             | 291 ++++----
 .../presentation/prototype/dense_arena_canvas.dart |  19 +-
 .../prototype/dense_harbor_screen.dart             | 739 +++++++++++----------
 .../prototype/physical_cargo_token.dart            |  61 +-
 .../presentation/prototype/premium_harbor_art.dart | 228 +------
 .../presentation/prototype/quayside_cargo_art.dart |  29 +-
 .../presentation/prototype/quayside_layout.dart    | 157 +++--
 apps/mobile/pubspec.yaml                           |   1 +
 apps/mobile/test/consequence_mobile_test.dart      |   5 +
 apps/mobile/test/journey_widget_test.dart          |  14 +-
 apps/mobile/test/premium_arena_camera_test.dart    |   4 +-
 12 files changed, 770 insertions(+), 780 deletions(-)
```

This stat snapshot precedes the final cosmetic pass; delivery stat is updated
below. It includes pre-V2 changes and excludes untracked helper/art/report files.
