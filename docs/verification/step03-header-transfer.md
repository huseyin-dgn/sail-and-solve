# Step 03 — Gameplay header and area transfer panel

2026-12-13 · `develop` · no commit/push.

## Applied

- A+D header: centered navy/gold name plate, separate gold level/stage badge,
  pause at right. Existing campaign/geography metadata and actual Endless runtime
  stage supply the two display fields. Developer identifiers and saved keys are
  unchanged; diagnostic titles remain restricted to development tools.
- The existing ship/wagon information popup is centered independently of the
  title, badge and actions. Contents, guards and popup behavior are preserved.
- Metric cards retain cream relief and navy numbers. Normal values are 21 px
  versus 23 px previously; compact values are 16 versus 18. Reduced padding makes
  normal cards approximately 11% shorter without adding arena pressure.
- A/B buttons use navy/gold relief with a warm active state and selected
  semantics. The transfer strip uses the same premium frame and existing valid
  target highlight. Actual direction icon, interaction guards, area callbacks,
  transfer queries and drag/drop callbacks are preserved.

## Verification

- Five changed Dart files formatted; `git diff --check` PASS.
- Mobile `flutter analyze`: no issues (`build/step03/analyze.log`).
- Final targeted package: **70 passed, 0 failed, 0 skipped**
  (`build/step03/final-targeted.log`). Includes HUD, Consequence, spatial hit
  testing, dense harbor and physical Endless navigation/settlement tests.
- HUD matrix: six sizes (320×568, 375×667, 393×852, 430×932, 768×1024,
  852×393), TR/EN and text scales 1/2. Asserts separate badge, centered and
  hit-testable information button, working information popup, accessible pause
  and cargo selector, live moves, and Journey-to-Endless session replacement.
- No full regression rerun; this is a localized visual step.
- Three screenshots generated and opened for inspection:
  `build/step03/screenshots/information-bar-journey.png`,
  `build/step03/screenshots/information-bar-endless.png`,
  `build/step03/screenshots/information-bar-small-phone.png`.
  These are Flutter widget-render captures with loaded fonts/assets, not device
  screenshots. Real-device/browser performance was not measured.

## Scope preservation

Entry hashes are in `build/step03/baseline/hashes.json`. Only four existing lib
files differ: `dense_harbor_screen.dart`, `step01_information_depot.dart`,
`gameplay_level_title.dart`, `consequence_widgets.dart`. The existing
`test/step02_information_test.dart` was updated for split title/badge assertions
and opt-in Step 03 captures. No dependencies or Core files changed.

The `DepotSlotB` section is byte-identical to entry. Storage rendering in the
screen, footer controls, captain/currency/logo, ships/background, arena/cargo,
trains/wagons and approved result/modal screens were not edited. Existing dirty
worktree changes were preserved.
