# PRO-04 — Gameplay presentation (visual patch)

Base revision: `202dccb6b3f2703dc62ef8924c5b7140c1083e7a` (GC-15). This is a reviewable source and binary-asset patch, not a release or a verified performance report.

## Scope

- Original offline-rendered WebP assets: 20 independent cargo sprites (5 existing color mappings, two sizes, two visual axes), 4 empty boat hulls, 1 sea texture. No baked controls or static gameplay screenshots. Existing asset names and PRO-03 files are preserved. Runtime deck cargo is drawn from the actual snapshot.
- Stone quay background, compact authored normal and narrow arena examples, no decorative trains in the active cargo board; the existing departure animation remains. The existing 12/24/36 cargo counts, same-wagon blocker DAG, ship rules, level IDs and authored solution order are preserved. The layout coordinates and visual dimensions are intentionally changed. Current development examples are not the final difficulty curve.
- Full-board initial camera fit; direct drag/drop and existing mechanics, accessibility cargo picker, optional pinch/pan and reset remain. Preview camera controls remain available. HUD progress is derived from the outcome, including lineage. The narrow hard development example has a localized challenge label. No new production star or currency policy.
- Journey uses compact numbered island nodes on the existing approved background and previous/next page/port browsing (8 nodes per level page). The catalog remains authoritative: browsing a locked port does not unlock or start a locked level. Main menus and onboarding are untouched.
- Journey arrival overlay lasts about 1.1 seconds, can be skipped, follows reduced-motion preference. It blocks commands and excludes its duration from active time without issuing a game command. Standalone technical previews remain immediate.
- Performance-oriented changes: one shared sea background; static quay repaint boundary; no per-frame rebuild of the entire arena during a cargo flight; opened-cargo event membership set; cached ancestor traversals during authored layout validation. No dependencies added. This is a structural optimization, not measured FPS/RAM/battery evidence.

## Boundaries

This patch does not change the Game Core rules. Cross-wagon blocking, physically derived 3D overlap constraints, production levels with 70–100+ cargo, solver and generator are separate work. Current layouts preserve the existing conservative same-wagon dependency validation; no unrelated overlaps are fabricated. The development campaign remains eight entries and the existing level-version and unlock semantics remain unchanged. The hard narrow layout is available in development previews; it is not inserted into the GC-15 campaign.

## Local validation after applying

Run `git apply --check` before applying; review `git diff --stat`. Run `dart format` on changed Dart sources, `flutter analyze`, and the required affected widget/interaction, layout, Journey progression, five-mechanic regressions. New test: `apps/mobile/test/pro04_visual_test.dart`. Confirm time exclusion during the intro with a controlled clock and the actual Journey route; verify 320x568, 393x852, 430x932, 768x1024, 1440x900, enlarged text, reduced motion, invalid drops, FIFO, undo/checkpoint, profile progress, all authored solution sequences. Finally inspect on-device frame times and touch targets; do not claim device performance until measured. No SDK, dependency, remote write, or release build is required for applying this patch.
