# PRO-04B — Gameplay and spatial arena integration

Technical implementation on `develop`, starting at `202dccb`. The existing
uncommitted PRO-04 artwork and reference patch are preserved. This document
supersedes their descriptions of automatic tap transfers, ship pickers and the
normal camera. It does not approve final graphics or production difficulty.

## Interaction contract

- `apps/mobile/lib/application/harbor_selection_controller.dart` owns ephemeral
  selection, compatible transformation inputs, linked member assignments and
  the selected Consequence transfer point. Selection never mutates GameState.
- Tap accessible cargo, then a highlighted ship or depot. Even one matching
  ship requires a target tap. Tap the primary cargo again or empty arena/water
  to cancel; another ordinary cargo replaces selection. Invalid targets produce
  brief feedback and retain selection. Storage confirmation and LIFO rules stay
  intact. A ship tap with selected cargo cannot open its manifest.
- All eligibility comes from GameQueries and CargoTransfers. The drag
  controller exposes its existing validation to tap selection; both paths use
  HarborSession and GameEngine. There is no UI matching or ownership engine.
- Linked distributions are staged by tapping ships for successive members.
  No partial command is submitted. An ambiguous group drag enters this same
  scene-based flow. No normal ship/distribution picker remains in DenseHarborScreen.
- Transformation-compatible inputs can be staged directly in the scene. Tap
  the station for recipe preview and confirmation. Other inputs can also be
  chosen in that mechanic-specific preview; this is not a ship picker.
- Consequence uses explicit area buttons and a tappable transfer point. For
  direct transfers with several destinations, tap the point, then a highlighted
  real ship. Holding-point cargo and station outputs retain source highlights.

Selections carry session identity, GameState version and interaction area.
Every command revalidates in Core. Mutations, pause, restart, undo, restore,
area changes and active drags invalidate selection. Profile revocation gates
the old session permanently, including during a committed animation; late
animation completion, resume and restart cannot reactivate it.

Only committed transfer receipts create cargo flights, including Future Move
completion and atomic groups. Animation callbacks release presentation gates;
they never load ships, advance FIFO or create cargo.

## Core physical dependencies

`packages/game_core/lib/src/entities/train_yard.dart` adds explicit immutable
`ArenaBlocker(cargoId, blockerId)` relationships across wagons. Existing local
`WagonCargoAccess.blockedBy` semantics are unchanged. Ownership receipts remain
historical identities; a removed or consumed endpoint stops physically blocking.

The yard indexes sources and combined blockers once per immutable snapshot.
Queries do not rebuild the graph. Kahn validation rejects cycles across the
combined graph; validation also rejects unknown/self/duplicate edges and global
layer conflicts. Consequence rejects links across physical areas.

Authored global links are active only when **both endpoints are live in active
wagons**. A waiting wagon never invisibly locks visible cargo. A normal arrival
can activate an explicitly authored link once both cargos are present; the new
snapshot and arrival events update presentation. Removed endpoints remain valid
receipts, including after wagon departure. Full authored topology is validated
even while links are dormant. Existing FIFO and wagon limits are unchanged.

CargoAccessibility is the single authority used by locate, selection, legal
moves, outcome, storage, transfers and mechanics. Future reservations leave
blockers in place until completion. Linked members must all be accessible in
the initial group state. Transformation consumes blockers and places new
outputs in the existing station bay; outputs inherit no old arena positions.
Undo/checkpoint snapshots retain the graph and restore access without refunding
rights beyond existing policies. There is no new solver or generator.

## Geometry, metadata and fixed presentation

`packages/game_core/lib/src/entities/arena_profile.dart` defines world-unit
dimensions, disjoint usable regions, layer limits, difficulty keys, narrow-space
metadata and explicit full-coverage policy. A footprint must fit one usable
region; footprints spanning several regions are conservatively rejected.

`apps/mobile/lib/development/arena_layout.dart` remains pure presentation data:
anchors, footprint, orientation, projected height and deterministic draw order.
Validation checks inventory/owner metadata, profile bounds, global physical
intersection, occlusion order and unrelated overlaps. Profiles that forbid full
coverage reject rectangle-union occlusion. Legacy fixtures explicitly preserve
their prior coverage policy. Core access never depends on screen coordinates.

The canvas uses one unified arena irrespective of wagon ownership, clipped to
the usable profile. Sprites render back-to-front, with the same directional
silhouette used for pointer hit testing. Transparent corners and decorations
are not cargo targets. Selection has a check marker; target outlines/icons
provide information in addition to color.

Normal play automatically fits the arena; pan and pinch are disabled and camera
tools are hidden. `developmentTools: true` is explicit and available through the
prototype development entry. Docks and depot remain outside camera transforms.
The static ground uses a repaint boundary. Flights, ship motion and station
effects animate independently of the complete arena widget tree. No dependency,
SDK, asset rename, new bitmap or alternative game engine was introduced.

Journey configurations carry arena metadata through their mechanic variants.
The existing eight-entry development campaign, versions, walkthroughs, saves and
unlock rules are preserved. `JourneyMapSnapshot` exposes ordered immutable nodes,
completed/playable/locked status, ports, page positions and next playable level;
it is tested beyond eight levels. Presentation maps these states to yellow/red/
gray. The existing map controls were separated from its art stage to prevent
header cards covering small-screen level targets; artwork is unchanged.

Arrival remains a skippable presentation gate, with reduced-motion support and
excluded active time. It is keyed and callback-guarded by session identity.
Pause and background transitions close mechanic/manifest/selection modals.
Normal Journey screens have no development level selectors.

## Authored development proofs and measurements

`apps/mobile/lib/development/spatial_arena_levels.dart` supplies separate v1
fixtures, selectable only from the explicit development pause menu:

| Fixture | Cargo | Geometry and proof |
| --- | ---: | --- |
| Normal | 30 | Concave usable area, mixed axes, six layers, cross-wagon links |
| Narrow | 48 | Narrow footprint, twelve layers, shared/multiple blockers |
| Dense | 96 | Twenty-four layers, shared/multiple blockers, three real ships |
| Tactical | 4 | Red A opens a winning FIFO sequence; legal Red B loses |

Layered capacity fixtures explicitly permit fully covered lower cargo. They do
not promise that 96 cargos are simultaneously visible or selectable. Their
currently accessible top cargo measures at least 44×44 logical pixels at all
five requested viewport sizes. Counts and depths are capacity fixtures, not
production level limits or a final difficulty curve.

Every fixture wins through actual GameEngine commands. The tactical bad move is
accepted by Core and causes a real deadlock; no UI rule suppresses it. Capacity
proofs also exercise undo, monotonically increasing versions and restart.
`ArenaDifficultyFacts` exposes count, usable/footprint area, density, layers,
graph depth, maximum direct blockers, initial access ratio, color/category
diversity, queue, storage, mechanics and helper allowances, without a scalar score.

Windows debug/JIT test-VM observations from the integrated run: construction
8.6 / 5.8 / 14.4 ms and complete solution plus assertions/undo/restart
179.1 / 229.9 / 379.6 ms for normal/narrow/dense respectively. Cold/warm focused
runs varied; these are smoke measurements, not frame-time benchmarks. Source
lookup and indexed blockers are O(1) to obtain, followed by blocker-list work;
snapshot construction is O(V+E), authored layout pair checks O(V²). No device
profile/FPS, RAM or battery guarantee is inferred. No Android physical device
was connected; only Windows and browser targets were detected.

## Validation and handoff

- Core: 530 passing tests, including 10 new global/snapshot cases over the
  original 520. Mobile: 294 passing tests, including 35 new cases over the 259
  already present with the supplied PRO-04/reference patch. Full suites passed.
  Existing PRO-01/02, five mechanics, combined mechanics, Journey/save,
  language, reduced-motion and responsive suites are retained.
- New mobile coverage lives in `harbor_selection_test.dart`, `spatial_arena_test.dart`,
  `spatial_geometry_test.dart`, `spatial_interaction_widget_test.dart`,
  `spatial_mechanic_widget_test.dart` and `journey_map_contract_test.dart`.
- Dart formatting, static analysis and Android debug APK build pass. APK output:
  `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk`.
- Final art boundaries: `dense_arena_canvas.dart` (ground, silhouette, cargo,
  selection/blocked indicators), `harbor_game_art.dart` (ship hull/deck cargo),
  `dense_harbor_screen.dart` (docks, depot, HUD, targets and modal orchestration),
  `pro04_arrival.dart`, mechanic widgets and `island_journey_route.dart`.
  Sprite changes may update their silhouette clipper, but must not alter IDs,
  owner addresses, graph edges, reservations, balance, lineage or counters.
- Open product decisions remain production dimensions, density/layer budgets,
  difficulty calibration, concealment policies and final artwork. GC-16–20,
  economy, online accounts and production content packs remain out of scope.

No mixed commit was created. Task-only patch checking against the unchanged
index fails in six files already modified by PRO-04: HarborSession, ArenaLayout,
DenseArenaExamples, DenseArenaCanvas, DenseHarborScreen and its widget test.
Additional pre-existing untracked presentation files also contain task fixes.
All changes remain unstaged; no reset, stash, push or remote workflow was used.
