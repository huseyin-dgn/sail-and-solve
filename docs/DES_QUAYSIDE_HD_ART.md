# Quayside HD asset integration

This visual patch is based on the complete post-GC20 / DES source archive.
It changes presentation assets and the live scene renderer only. The prior
approved Journey map, landing, menus, star awards and all domain code are
unchanged. No new Flutter dependency. Not a real-time 3D engine.

- 28 transparent cargo sprites: seven palettes, two size classes, both axes.
- Seven empty hulls and seven registered foreground layers; loadedCargo is
  rendered between layers. Hold positions remain an illustrative grid, not
  an exact Cargo Balance coordinate display. No baked loaded cargo.
- Detailed original crane/harbor dressing; neutralized project stone texture.
- Independent artwork is fitted to the actual authored cargo rectangles;
  size/orientation-dependent silhouette used for the paint clip, outlines and
  pointer clip. Game Core still decides all blockers and matching.
- Existing animation callbacks, selection, accessibility picker, state,
  transforms, and all mode-specific controls remain authoritative.
- Subtle directional and contact shadows, blocked shading, water wake.
- Portrait uses the physical board rather than a full-height decorative slab.
  Landscape retains apron and side controls. A wide/very dense production
  layout needs actual validated level content; no fake geometry is introduced.

Source art and optional reproducible extraction/recolor script are under
`assets_source/quayside/`; neither is bundled in the Flutter runtime. The
approved full-scene reference remains review-only. Runtime files are WebP.

## Verification boundaries

Local patch preparation does not have Flutter/Dart. Asset decode, dimensions,
alpha and patch application/reverse checks are performed outside Flutter;
this is not an app build, runtime screenshot, test PASS or final visual
acceptance. Run the new bundle/clip tests and affected mobile regression suite
on the real machine, then capture actual portrait and landscape scenes. Review
all 5 mechanics, 30/48/96 fixtures, cargo taps, drag, transfer and new ships.
Dedicated mechanic artwork, individual balance load locations, polished
result/star animations and wide dense certified production content remain
open. Do not report overall DES-01–09 visual PASS without real visual review.
