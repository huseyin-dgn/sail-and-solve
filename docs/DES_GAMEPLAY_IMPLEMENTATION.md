# Gameplay implementation — 2026-12-04

**Technical verification and visual acceptance are separate. The implemented scene is playable; reference-quality art is PARTIAL.** See [final handoff](FINAL_CORE_AND_GAMEPLAY_DESIGN_HANDOFF.md) for task statuses, builds and remaining work.

## Implementation

The scene uses Flutter Canvas **procedural 2.5D**, not a mesh-based 3D engine. The approved screenshot is retained solely under `docs/screenshots/redesign/` for review; it is absent from the mobile asset bundle. No cargo, HUD value or ship capacity is baked into a background.

New components:

- `apps/mobile/lib/presentation/prototype/quayside_cargo_art.dart`: corrugated steel roof/side/end faces, orientation-specific roof ribs, vertical door bars, reinforced seams, corner castings and silhouette.
- `quayside_ship_art.dart`: separate empty hull, wheelhouse, flag, railings, life ring, wake, gangway and live inventory illustration. Ship coloring uses the visible matching color. Complex matching continues through the existing manifest/semantics; decorative colors never authorize a move.
- `quayside_environment.dart`: noninteractive continuous stone apron, quay edge, bollards, rope loops, safety paint, crane and rails.
- `quayside_layout.dart`: a portrait composition and a wide landscape composition with mechanics on the left, assistance on the right, three berths across the top and the small depot below the arena.
- `quayside_endless_statistics.dart`: cumulative real shipped cargo, departed ships, completed waves, stage and active time, including after archival.
- `apps/mobile/lib/development/generated_arena_level.dart`: explicit development adapter accepting only independently replayed generated content; it does not run a solver from rendering.

Modified integration: `dense_arena_canvas.dart`, `dense_harbor_screen.dart`, `harbor_game_art.dart`, `harbor_arena.dart`, `screens/endless_screens.dart`. The old raster cargo/hull assets remain available for rollback and legacy callers. Only one renderer is mounted for a gameplay scene.

The welcome/main landing alignment correction is in `widgets/landing_scene.dart`: its header container now spans the stage width before centering the logo and ribbon. No pixel offset, asset regeneration, map repositioning or shared menu theme replacement was used. The account form stage already uses centered geometry; it was checked in Chrome without rewriting it.

## Graphics and coordinates

[Asset manifest](../assets_source/quayside/manifest.json) records sources, dimensions, pivots, lighting and masks. The renderer parameterizes at least five colors × two lengths × two orientations; it is not a set of 20 exported bitmap files. Authored arbitrary footprint rectangles are supported. Green/white/yellow presentation aliases are also recognized.

Existing project-owned textures `pro04d_coast.webp`, `pro04d_sea.webp` and `pro04_ref_stone.webp` are reused. Existing depot/decoration art and bundled Material icons remain. No external art was downloaded, no paid art service was used, and no new dependency or engine was installed.

Core coordinates remain authoritative: `ArenaPlacement.x=column`, `y=row-layer*6`, rotation determines footprint axes, and visual height contributes to the authored bounds. The existing camera matrix fits these bounds to the viewport. Cargo painting, pointer clipping and outlines use the same local convex envelope. World-to-screen conversion for transfer animation remains through the actual arena render box; ship/depot flights use existing destination widget anchors. Flights end at the destination center rather than an exact individual cargo-slot coordinate.

`ArenaLayout.backToFront` preserves authored depth and real blocker precedence. No visual overlap creates a new Core blocker. Blocked cargo remains inspectable, cannot transfer, and consumes no move on rejection. Layer badges now use **actual layer + 1**; separate lock/blocker feedback derives from Core blocker identities. Secondary blocker counts are limited to inspection to reduce clutter. Draw order, matching, physical geometry and wagon ownership were not rewritten.

The small depot uses real configured capacity/LIFO cargo and remains horizontally scrollable. Berths render `loadedCargo`, not pretend cargo. The deck illustration is an adaptive grid; the real Cargo Balance preview/constraints remain in the existing balance controls, and the painted cargo positions do not reproduce every balance-coordinate placement.

## Interaction and animation

Selection, tap-to-send, multiple highlighted targets, explicit storage confirmation, drag tickets, stale callbacks, pause/restart and command validation remain in the existing session/selection/drag controllers. Assistance buttons call the same `HarborSession.useAssistance` path as the menu. No solver, generation or persistence work was added to frame callbacks.

Existing event-driven transfer/group flights, departure/arrival, opening cargo, Future completion, transformation and train/refill presentations are retained. New cargo/hull artwork is consumed by these transitions. Selection gains a cyan silhouette glow. Reduced motion and cancellation guards remain in the existing animation owner; animation callbacks do not execute a second transfer.

Distinct polished merge/split/convert effects, physically staged crane lifting and all reference-level terminal/star effects are **not completed**. The original valid star presentation is retained. Endless now adds a real saved end-run summary in the cream/gold panel; save failure still prevents a successful exit.

## Evidence

`docs/screenshots/redesign/` contains explicitly different evidence types:

- **Release Chrome application:** `before-entry`, `after-entry`, `auth-centered`, `journey-map`, `journey-normal-portrait`, `selected-cargo-targets`, `first-transfer`, `pause`, `journey-landscape`, `endless-landscape`, `endless-resume`, `endless-final-result`, and `chrome-responsive-*`.
- **Actual Chrome development review build:** `review-*` captures show all five mechanics, a committed pending Future operation, actual won/lost states, authored 30/48/96 fixtures and independently replay-verified generated 30/48 fixtures. This separate `lib/development/visual_review_main.dart` entry is never registered in the player application's routes. It uses the same renderer, theme and engine; once-only bounded generation is explicit developer startup work.
- **Real Flutter widget-test runtime:** `fixture-*` captures mount the actual scene/controller and use actual domain states. They are not browser screenshots or static concepts. These cover five mechanics, a pending Future operation, real win/loss, authored 30/48/96 technical layouts, and separately replay-verified multicolor generated 30/48 layouts.

`reference-review-only.png` is the approved concept, explicitly labeled as such. [Side-by-side comparison](screenshots/redesign/comparison.html) separates it from app captures.

Reproduce application review using an already running local server at port 8765 and `python tools/redesign_chrome_review.py`. Build the separate developer entry with `flutter build web --release --target lib/development/visual_review_main.dart --output build/visual-review`, serve that directory at port 8766 and run `python tools/redesign_fixture_review.py` for browser fixture captures. Native `fixture-*` images have test-font fallback artifacts and should not be used for typography acceptance; the corresponding `review-*` browser captures are the primary visual evidence. For optional native captures, run mobile Flutter tests with `SAIL_REVIEW_DIR` pointing to the output directory and `SAIL_FLUTTER_ROOT=C:/dev/flutter`. Omitting these environment variables runs assertions without writing images. No mock inventory or fake result is supplied to the captures.

## Visual review against the reference

| Area | Result and practical difference |
| --- | --- |
| Perspective | PARTIAL: roof/front/end volumes exist; camera remains a shallow 2.5D projection rather than the reference's richer 3D composition. |
| Cargo volume | PARTIAL: three steel faces and depth order; less convincing depth/material than the target. |
| Surface quality | PARTIAL: ribs, rails, door bars, corner fasteners; lacks the target's detailed physically shaded surfaces. |
| Physical layers | Authoritative layering and multiple blockers retained; contact shadows are simplified silhouette casts. |
| Ships | PARTIAL: real empty hold, cabin and live loads; hull detail and lighting are visibly simpler. |
| Platform | Continuous textured stone apron and rim; cannot reproduce reference geometry/detail. |
| Sea/environment | Reused coast/water plus crane/mooring details; style is not fully unified with procedural ships. |
| HUD | Live values, real time and infinity; still a compact bar rather than the reference's separate sculpted plaques. |
| Assistance | Live landscape buttons, existing portrait menu; portrait controls do not yet match the full reference treatment. |
| Depot | Real capacity/LIFO and cream/gold panel; icon/material detail remains below target. |
| Composition | Separate landscape layout implemented; tall existing Journey arenas remain tall. Generated profiles retain their real empty space rather than being artificially packed. |
| Color/light | Shared brighter roofs/darker sides; limited lighting and no full scene shadow interaction. |
| Unity | PARTIAL: procedural foreground and textured coast differ visibly. |
| Readability | Ordinary fixtures retain existing tested touch targets; high-density/generated cargo can be smaller than 44 logical pixels and badges still crowd some views. The accessible picker remains available. |

The generator's unverified 96-cargo search candidate is not exposed as accepted content. The separate 96-cargo authored technical fixture has a real-engine walkthrough proof. Neither establishes a universal maximum.

## Verification and limits

Final native regression: Core 580, Game Content 1, Level Tools 1, mobile 339. Chrome Core regression: 17. See the handoff and `docs/verification/redesign/` for final logs.

Responsive checks cover 320×568, 393×852, 430×932, 768×1024, 1440×900, 1600×900, and the existing 852×393 Consequence drag test. The latter exposed a timer-row height regression, fixed by placing the clock inline only on short landscape screens. Below 360 pixels wide, Undo moves to the depot row and the status font reduces slightly so that the cargo count has space. Tests continue asserting exact successful transfers, reservations, locks, target bounds and saved state; no test was removed or skipped.

Static environment and per-cargo painting are isolated by repaint boundaries. Device-sized vector rasterization avoids a new large sprite sheet; existing Flutter image caching is reused. This does not establish FPS or battery behavior. No physical mobile device performance measurement was performed. Final visual acceptance remains outstanding.
