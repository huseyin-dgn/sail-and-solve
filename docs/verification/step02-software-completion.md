# Step 02 — Information bar and software completion

Date: 2026-12-13 (Europe/Istanbul). Branch: `develop`.
Starting HEAD: `c660299312b0af874149f238fcc2a71d3cbda2bf`.
No commit, push, deployment or dependency addition.

## Scope and starting evidence

Reviewed the existing dirty worktree, `gameplay-final-approved.md`,
`ui-premium-textured.md`, `ui-final-art.md`, `ui-refinement-final.md`, the latest
entries in `docs/DEVELOPMENT_ROADMAP.md`, and the current GC-33/34/37/38/39
completion and release gates. The latest roadmap entries supersede historical
pending statements. No TODO/FIXME markers were found in mobile lib or Core lib;
this does not establish production readiness.

The starting worktree already contained approved gameplay art, layout and camera
test changes. They were preserved. Baseline copies and mobile/Core source hashes
are under `build/step02/baseline/`. Comparing those hashes after implementation
finds three existing lib files changed: `dense_harbor_screen.dart`,
`step01_information_depot.dart` and `quayside_layout.dart`. Core and all other
existing lib sources match.

## Group A — completed

### Information bar

- Cream/gold outer panel, navy title strip and three raised cream metric cards.
- Labels use 10 logical px; bold numeric values use 23 px on normal portrait
  screens, 18 px on short screens. Text scaling remains active.
- Existing live move allowance (including infinity), cargo progress and session
  clock are used. No new move/time policy or fixed example values.
- Journey title resolves `state.configuration.id` through the existing legacy
  and compiled production campaign metadata. `journeyLevelLocations` and
  `journeyRegions` supply localized port names; catalog `order + 1` supplies the
  level number. Catalog names are the fallback for mapped levels without a port.
- Endless is resolved first from actual mode and `runtime.stage + 1`, independent
  of any stale Journey title prop. Unknown developer fixtures get a safe display
  fallback instead of an invented level number. Explicit development tools retain
  diagnostic titles. Configuration IDs, progress keys and mappings are unchanged.
- Pause remains connected to the existing session command.

### Verified software defects

1. Replacing an externally supplied HarborSession on the same screen element
   previously retained the old session and controllers. A Journey-to-Endless
   remount reproduced the wrong title/state. `didUpdateWidget` now resets flight
   animation, detaches old controllers/listeners and installs the new session,
   respecting existing external-session ownership. The regression checks the new
   mode title and that pausing the old session does not pause the new session.
2. The Consequence holding strip's fixed 52 px height could extend outside a
   short landscape arena's clip after the larger HUD. Its drag start was outside
   the hit region in the 852×393 test. Height is now bounded by available viewport
   space; transfer commands and normal-size appearance are retained.
3. Dormant legacy Journey tests used mixed-case combined clock labels and an
   obsolete OutlinedButton result locator. Updated to uppercase metric labels,
   an exact real-session clock assertion and the existing stable restart key.
   Win/loss/restart assertions remain; no tests or assertions were removed to
   bypass behavior and no new skip was added.
4. The final small-phone capture revealed a pre-existing compact-layout branch
   that omitted the footer actions entirely. It now includes the same existing
   controls and horizontal scrolling behavior. Short landscape uses the existing
   side-panel composition to retain arena space. The Consequence drag test scrolls
   that panel into view before starting the real gesture. New HUD tests require
   the Select cargo control to be hit-testable at all 24 size/language/scale cases.
   Short-screen HUD spacing is reduced while retaining 18 px values to preserve
   the existing minimum 44 px cargo hit-region assertion.

### Performance/source review

Two identical AssistanceQueries snapshots in the screen build now share one
result. The popup's separately timed query is intentionally retained. Campaign
title metadata is indexed once rather than building level configurations per
frame. Existing repaint boundaries, shared asset caching, timer pause guards and
controller/session disposal paths were reviewed. No additional verified leak or
rendering defect was established. No FPS, memory or device performance gain is
claimed.

## Verification

- Dart format: changed/new Dart files, clean.
- `git diff --check`: PASS; Git's existing CRLF normalization notices are not
  whitespace errors.
- Mobile `flutter analyze`: PASS, no issues.
- Targeted final package: **94 passed, 0 failed** (`targeted-final.log`). Covers
  HUD/responsive, dense harbor, Consequence, Future Move, Linked Cargo, Cargo
  Balance, transformation and camera tests.
- New HUD matrix: six sizes (320×568, 375×667, 393×852, 430×932, 768×1024,
  852×393), TR/EN, text scale 1/2: **24 passed** within that package. Includes
  real campaign title, real move values, typography and exception checks.
- Alternate legacy content flag: **23 passed, 0 failed, 3 skipped** (`legacy.log`),
  using `--dart-define=PHYSICAL_PRODUCTION_CANDIDATE=false` on the four Journey/
  Endless widget/result suites. The three skips are production-only cases.
- Full mobile regression: **942 passed, 0 failed, 20 skipped** (`full-mobile.log`,
  2:49). Run once, before the final compact-control correction. Post-correction
  verification is targeted rather than a second full-suite run, as requested.
- Final compact-control/HUD and spatial interaction package: **39 passed,
  0 failed** (`compact-hit-test.log`). The intermediate post-full package exposed
  three sub-44 px cargo regions after adding the missing footer. Reduced compact
  HUD spacing corrected those; the existing 44 px assertions are unchanged and
  now pass.
- Final mechanics package: **70 passed, 0 failed** (`final-mechanics.log`),
  including the real Consequence drag after scrolling the landscape panel.
  Together with the final HUD/spatial package, **109 distinct targeted tests
  passed on the final source**. The earlier 94-test run is overlapping evidence,
  not an additional unique test total.

The default 20 skips are content-contract feature flag guards, rather than
unexplained platform failures: legacy Journey, Endless and Journey result cases
do not describe the compiled production campaign. Their alternate flag run above
executes them; the opposite three production cases are skipped in that run.
The existing skips were preserved.

The full mobile suite includes existing session/Core-command integration for
selection, drag/drop, occlusion, footprint/weight, ship queues and capacities,
train identities/departures, storage capacity/LIFO/undo, Future Move scheduling,
Linked Cargo groups, four-zone Cargo Balance, Consequence transfers and
transformation. Existing Journey/Endless lifecycle, saved-run retry, duplicate
settlement, profile/economy/reward persistence and navigation suites are included.
Passing tests are evidence for their exercised paths, not exhaustive device E2E
or a new audit of every possible content combination. No Core changes required
another Core test run.

## Visual evidence

Generated and opened for inspection:

- `build/step02/screenshots/information-bar-journey.png`
- `build/step02/screenshots/information-bar-endless.png`
- `build/step02/screenshots/information-bar-small-phone.png`

They show real Journey/Endless titles, larger metrics and preserved wooden depot.
These are Flutter widget-render captures with loaded fonts/assets, not physical
device or live browser captures. Generation is opt-in through
`--dart-define=CAPTURE_STEP02=true` in `step02_information_test.dart` with
`PROTOTYPE_FONT_DIR` pointing to Flutter's material font artifacts.

## Group B — remaining work requiring external access or decisions

These are recorded existing gates, not newly assumed missing features:

1. GC-33 Final: real store/provider association, Apple verification, purchase/ad
   provider activation and reconciliation need actual accounts, credentials and
   sandbox/native evidence. Preserve disabled production payments/ads until met.
2. GC-34/37/39 operations: hosted CI, production ingress/TLS, admin MFA/roles and
   dual approval, social/config production load and capacity verification require
   hosted infrastructure and operational ownership.
3. GC-38: physical Android/iOS notification lifecycle and real FCM/APNs delivery
   require devices, signing and provider setup.
4. Independent portable key recovery and machine-loss restoration need an
   independently recoverable keyring and a witnessed recovery/RPO reconciliation.
5. Retention/refund/legal policies and release/store certification require owner
   decisions, legal review, signing and store accounts.
6. Cold offline PWA installation remains unverified; loaded-shell cache evidence
   does not demonstrate first-install/offline operation.
7. Final Design/content, GC-35 and GC-36 remain roadmap stages. Their scope and
   the next arena/container/train art decisions require separate user direction;
   no speculative implementation was added here.
8. Physical-device FPS, memory, thermal/load behavior, native keyboard/SafeArea
   behavior and live browser validation remain unmeasured in this session.

## Group C — preserved

Wooden shared/temporary storage, embossed slots, icon and undo; footer controls;
captain/currency/logo; ships/harbor; arena/container/train art; result, pause,
Cargo Balance, profile/store/achievement/daily reward designs. `DepotSlotB` is
byte-identical to the starting snapshot. Outside the HUD, verified holding-strip
bounds and omitted compact controls were fixed using existing components and the
existing landscape composition, without a new art direction.

Core mechanics, fleet counts, economy amounts, save/settlement contracts, first
valid zero-score record policy, intentional content feature flags and all
pre-existing user changes are preserved.

## Task files and diff

Changed: `apps/mobile/lib/presentation/prototype/dense_harbor_screen.dart`,
`apps/mobile/lib/presentation/prototype/step01_information_depot.dart`,
`apps/mobile/lib/presentation/prototype/quayside_layout.dart`,
`apps/mobile/test/journey_widget_test.dart`,
`apps/mobile/test/consequence_mobile_test.dart`.

New: `apps/mobile/lib/presentation/prototype/gameplay_level_title.dart`,
`apps/mobile/test/step02_information_test.dart`, this report. Screenshots/logs are
local build artifacts. Note that the Step 01 helper was already untracked on
entry; it is not a new Step 02 file.

Against the entry snapshot, DenseHarborScreen has 42 additions/23 removals. The
repository-wide tracked `git diff --stat` below also contains pre-existing work
and excludes untracked files; it must not be attributed entirely to Step 02.

```text
 .../presentation/prototype/dense_arena_canvas.dart |   5 +-
 .../prototype/dense_harbor_screen.dart             | 706 ++++++++++-----------
 .../prototype/physical_cargo_token.dart            |  57 +-
 .../presentation/prototype/premium_harbor_art.dart | 234 +------
 .../presentation/prototype/quayside_layout.dart    | 147 +++--
 apps/mobile/pubspec.yaml                           |   1 +
 apps/mobile/test/consequence_mobile_test.dart      |   5 +
 apps/mobile/test/journey_widget_test.dart          |  14 +-
 apps/mobile/test/premium_arena_camera_test.dart    |   4 +-
 9 files changed, 544 insertions(+), 629 deletions(-)
```
