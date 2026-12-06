# GP-02.02 — Dynamic physical obstruction queries

Base: develop c69aeba8a632479072d84749d9e0211d49a1f09d.
GP-02.01 developer logs reported clean Dart analysis, 16 native and 15 Chrome
passes. This candidate does not rerun or claim those tests as new evidence.
GP-02.02 runtime verification remains pending until actual developer logs.

## Policy v1

The validated GP-02.01 integer-lattice layout is immutable. The obstruction
index derives three independent sets for each identity:

- overhead: positive footprint intersection at any higher layer;
- negative lateral side: same-layer positive intersection with the target
  footprint translated by minus its authored side-axis vector;
- positive lateral side: same, translated by plus its side-axis vector.

Normal accessibility = no overhead and either side clear. All-clear = no
obstruction in any of the three sets. Side bands are one target width deep,
relative to the authored side axis, not the camera. This precise clearance
metric is an implementation choice under the approved one-side-clear rule,
not a fixed player exit direction. End-face/corner contact outside the band,
contact at its outer boundary, and unrelated higher neighbors do not obstruct.
Arena edges are not walls for this local clearance rule. No sliding simulation,
path to the edge of the harbor, or rotation is required. Content must be
validated against this policy; future tuning requires a version change.

A diagonal intersection is tested with exact integer separating-axis
projections, not bounding boxes or floating point tolerances. Side relations
may be reciprocal. Do not encode them as mandatory legacy DAG edges.

The index is built once per validated layout (quadratic in at most 512
placements). A query filters these relations by the supplied live identities.
It rejects unknown/duplicate IDs and missing support for elevated live cargo.
All output lists/maps are immutable and ordered by cargo identity. There is no
mutable inventory or removal operation. The caller must obtain live identities
from authoritative committed state; do not treat animation as removal.

## Integration boundary

No TrainYard, CargoAccessibility, GameEngine, persistence, content, provider,
renderer, economy, asset or legacy save changes in this patch. In GP-02.03,
handle active/inactive wagons, simultaneous groups, delayed reservations,
removal/undo and reveal-safe projections through the same authoritative state.
Support-closed active layouts are required; arrivals/refills and content
validation must enforce that contract. Do not silently migrate old layouts.
The all-clear predicate is not a persisted mystery reveal event; GP-03 owns
masking, reveal state and unrevealed-cargo interaction policy.

## Verification (Windows, packages/game_core)

```
dart format lib/game_core.dart lib/src/entities/physical_access.dart test/physical_access_test.dart
dart analyze lib/src/entities/physical_access.dart test/physical_access_test.dart
dart test test/physical_access_test.dart test/dependency_boundary_test.dart
dart test -p chrome test/physical_access_test.dart
```

17 new unit cases cover alternatives, reciprocal side relations, multiple
obstructions, overhead, shared support, diagonal SAT, boundary, short gap,
layer isolation, edge policy, immutable deterministic queries and invalid IDs.
No physical-device performance or full GP-02 acceptance is claimed.
