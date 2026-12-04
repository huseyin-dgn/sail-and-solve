# Gameplay presentation integration contract

2026-12-03. This documents the current PRO-04D implementation; it is not a new visual design. Domain behavior remains in Core.

## Entry points and ownership

- `apps/mobile/lib/presentation/prototype/dense_harbor_screen.dart`: shared gameplay screen, HUD, targets, pause/result panels and animation coordination.
- `dense_arena_canvas.dart`: silhouette clipping, depth order and cargo gestures; `harbor_game_art.dart` and `harbor_scene_style.dart`: existing art and composition. Preserve the PRO-04D assets.
- `apps/mobile/lib/application/harbor_session.dart`: central active GameState, clock sampling, owner validity, command execution and committed animation gate. UI state is not an inventory authority.
- `harbor_selection_controller.dart` and `harbor_drag_controller.dart`: selected source/group/recipe and pointer/drop state. Their changes can drive selection visuals without changing ownership.
- `presentation/screens/journey_screens.dart` / `application/journey_controller.dart`: level attempt, unlock, save and result integration.
- `presentation/screens/endless_screens.dart` / `application/endless_controller.dart`: mode entry, run lease, dynamic level, save/continue/end and error presentation.

## Arena and cargo

Compose existing `GameQueries.snapshot`, `GameQueries.selectCargo`, `GameState.transfer.locate`, `ArenaLayout` and `ArenaPlacement`; do not introduce a second mutable cargo inventory. CargoContainer exposes ID, size/capacity/weight, color/category/features/source. CargoLocation exposes actual owner/address, active/accessibility state, blockers, wagon/train/area references. Linked/Future/transformation views supply their authoritative status.

ArenaProfile supplies size, usable regions, layer limit and supported coverage policy. ArenaPlacement supplies anchor column/row, layer, physical footprint, visual height, rotation and drawOrder. Projection is currently `x=column`, `y=row-layer*6`; swapped axes come from the rotation. Mobile scales this world model to the viewport without altering Core coordinates. Dynamic Endless placement metadata follows the current configuration, including after refill/compaction.

The canvas orders silhouettes by authored draw order and uses the same clipped silhouette for visual and gesture hit testing. Accessibility checks still come from Core. Blocked cargo may be inspected for feedback; it cannot transfer. Keep the existing safe 44-unit accessible target behavior and 48-unit map hit regions. Do not enlarge a target across a higher cargo silhouette or turn a covered cargo into a legal source. Existing global arena/tap/drag tests are the regression contract.

## Ship and depot targets

GamePlayerView.loadingPoints / activeShips are read-only public projections: point/ship IDs, cargo/capacity, matching presentation, reservation and balance summaries. Exactly three global loading points remain. Queue/departure changes come from committed engine flow, never an animation callback.

Use the existing storage views for current capacity, ordered contents, LIFO top access and retrieval allowance. Extra capacity is a Core helper grant, not a UI-only slot. Consequence views provide actual shared/separate storage and transfer-area policies.

## Interaction and events

A cargo tap asks the selection controller to select the current source. `automaticDestination` sends only when exactly one ordinary ship target exists and no area/group/transform choice is required. Multiple legal ships remain scene targets; no normal target popup. No automatic depot send. Drag/drop is an alternative path through the same current session/version guards.

`HarborSession.move`, `moveGroup`, transformation/Future/helper commands are proposals. Invalid/stale proposals do not consume a normal move/turn or partially mutate cargo. Pause/intro/committed animation gates prevent inappropriate input. Profile/run changes revoke old callbacks.

`HarborTransition` contains before state, committed GameCommandResult and serial. Results include ordered GameEvent records and detailed transfer/transform results: cargo moved/opened, wagon emptied/departed/activated, ship departed/arrived, linked/future/transform changes, refill, rewind and terminal events. Selection/deselection are presentation-controller notifications. A visual cargo arrival is derived from the committed transfer route; it must not execute another domain transfer. `finishAnimation(serial)` only releases presentation gates; cancelled/stale animations cannot rewrite Core. Reduced motion preserves the same domain outcome.

## Assistance, stars and persistence

`AssistanceQueries.snapshot` gives current availability and spent/remaining rights. Legal hints have `hasSolutionProof=false`. `HarborSession.useProvenHint(certificate)` accepts only an independently replayable exact-state Journey proof, charges the existing hint policy and returns `hasSolutionProof=true`; failed/stale proof consumes nothing. Neither hint automatically transfers cargo. Do not run unrestricted solver work in render/build/frame callbacks. Large proof searches are offline developer/worker jobs.

Journey result/map contracts remain `JourneyStarPresentation`, `JourneyMapNode.bestStars/starsKnown/maximumStars`, `JourneyProgress.bestStars` and ChapterSummary metadata. Earned and successfully saved are distinct. Unknown legacy stars stay unknown; one-star real completion still unlocks the next level. PRO-04D's existing map stars and larger numbers remain in place.

EndlessController exposes the current HarborSession/journal, cached dynamic level and save state/error. A schema 2 checkpoint/suffix and conservative archive summaries are persistence details, not a new visual inventory. Display cumulative stats from Core. Detailed archived manifests cannot be invented from summary totals. Saving uses owner/run leases and serialized local writes; Save and exit awaits real success. Ending and overwriting a run use existing confirmations.

Pause/terminal actions must use `state.mode` for behavior. `journeyTitle` is display text and is also used for an Endless stage label; it is not a Journey mode discriminator. Endless has Save and exit/End, not Journey level selection/settings or generic restart. Real won/lost/ended/technical-error states remain distinct. Compaction, refill and resume use the documented rewind barriers; spent helpers are not refunded.

## Permitted future visual changes

A later patch may change screen composition, sprite presentation, HUD/panels, camera framing, target decorations and animation artwork while consuming these existing read-only contracts. Keep authoritative coordinates/owners/blockers, central command guards, three-berth flow, helper/star/save accounting, pause/terminal semantics and old callback rejection intact. No new visual assets were created by this technical task.
