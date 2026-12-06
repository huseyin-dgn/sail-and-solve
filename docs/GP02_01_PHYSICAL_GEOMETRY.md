# GP-02.01 — Physical geometry foundation

Base: develop 72ce85cf28294f93d0003a36903a079b00d24ac5.

**Candidate / runtime verification pending.** Additive pure Dart library and
unit tests. No gameplay migration, generator change, new dependency or asset
change. Existing `ArenaPlacement`, `EndlessPlacement`, TrainYard, state hashes,
saves and legacy content are intentionally untouched. A passing unit suite
will accept only GP-02.01, not GP-02 as a whole.

PhysicalFootprint uses integer-lattice origin and orthogonal axis vectors,
ordered with positive cross product. This permits axis-aligned and diagonal
rectangles representable on the lattice; arbitrary continuous angles and equal
world dimensions at every angle are not promised. Future content tooling must
explicitly define a lattice scale and mapping from authored sizes. Capacity and
weight are not derived from screen pixels. Layers are logical equal-height
support strata, not a variable-height physics simulation.

The validator requires the entire footprint in one usable ArenaRegion (the
existing region contract), rejects duplicate IDs, invalid layers and positive
same-layer overlap. Shared boundaries are legal. Exact separating-axis tests
use bounded integer products. Complete lower-layer support is checked by
convex polygon clipping with exact BigInt rational intersection areas. Since
same-layer overlap was rejected first, the support areas cannot double-count.
A gap, overhang or missing intermediate layer is rejected. Support IDs and
placements are immutable and sorted by cargo identity.

Implementation choices: coordinate/vector/vertex bound +/-100000 and at most
512 placements protect the candidate validator from unbounded input. These are
initial technical safety limits, not approved commercial difficulty or counts.
Pairwise overlap validation is quadratic; no physical-device speed or memory
claim. Do not invoke repeatedly in Flutter paint/build or unrestricted online
requests. No serialization or runtime integration is included in this patch.

Next GP-02.02: dynamic overhead and two alternative lateral obstruction sets.
The legacy DAG cannot encode mutually blocking same-layer sides. GP-02.03:
connect the new policy to actual live access and committed removal across all
routes. GP-02.04: versioned content, generator, replay, save and refill. GP-02.05:
render/hit-test projection. GP-02.06: end-to-end acceptance and impacted tests.

Verification on the developer machine (from packages/game_core):

```
flutter/dart SDK: use installed project version
 dart format lib/game_core.dart lib/src/entities/physical_arena.dart test/physical_arena_test.dart
 dart analyze lib/src/entities/physical_arena.dart test/physical_arena_test.dart
 dart test test/physical_arena_test.dart test/dependency_boundary_test.dart
 dart test -p chrome test/physical_arena_test.dart
```

Use Dart executable under C:/dev/flutter/bin on Windows. The dependency boundary
uses dart:io and is native-only. Run impacted regressions if new integration is
added or evidence indicates a regression. Do not mark PASS without actual logs.
