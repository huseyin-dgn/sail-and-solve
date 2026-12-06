# GP-02.04B — Physical Journey candidate generator

Base: develop `94a591692870930ec927d0fe7e35ebdd5e3db43f`.
GP-02.04A local verification: 11 native / 10 Chrome passed.
GP-02.04B is a candidate until its local analysis and tests pass.

## Contract

`PhysicalLevelGenerator` is an opt-in offline ordinary Journey generator.
It is separate from `ProceduralLevelGenerator` and `GeneratedLevel`; no legacy
seed, content fingerprint, registered level, or remote pack is changed.
It emits only `PhysicalGeneratedLevel` after real GameEngine startup, bounded
PuzzleSolver search, and independent certificate replay. Materialization
reconstructs the exact candidate from trusted recipe, seed and attempt, then
verifies its certificate. It is not a general save hydration API.

A bounded Park-Miller sequence is portable across VM/JS. The shelf packer uses
varying rectangle dimensions, four orthogonal-axis orientations and varying
inter-stack gaps and heights. First stack reaches the requested maximum height
(or cargo count). Upper footprints share the lower orientation and origin and
fit entirely within their immediate support; different sizes are possible in
a stack. Multi-support bridges are accepted by existing Core geometry but are
not synthesized in this initial generator. Horizontal, vertical and +/-53.13
degree rotations preserve exact footprint area using the 3-4-5 integer
lattice; dimensions are multiples of five. Capacity units are proportional to
area across the recipe; weight is a positive integer per configured size.
PhysicalGeometry validates every placement, and the real obstruction index
handles reciprocal side blockers without a DAG depth traversal. All-at-start
wagons distribute ownership by cargo ordinal; no sequential activation yet.

Ground density is the sum of layer-zero areas / usable region area, not the
sum of all layers. Requested minimum density is enforced. Packing is heuristic:
a rejection does not prove an arena cannot be packed or solved. No claim of
human difficulty or guaranteed generation for all seeds/512 cargos.

The initial ordinary policy uses one active ship per used color (1–3 colors,
exact total capacity and weight); three global loading points are retained.
There is no FIFO wave synthesis, special mechanics, mystery colors, variable
weight within the same size, ranked or production content registration yet.
Those are later GP tasks, not new final game restrictions. The optional
move limit is checked through real engine search. No production economy or
assistants were introduced. Do not run generator synchronously in UI builds.

Bounds: 512 cargo, 64 shapes, 32 attempts, 5–1000 lattice dimensions,
maximum gap 100; codec profile bounds and explicit solver budgets apply.
Bounds are implementation safeguards, not final level tuning. Failed packing,
density, budget or replay never yields a level. A search timeout is not a
mathematical proof of impossibility. Default search is greedy and nonoptimal.

## Verification

Run format/analyze on the added source and test, then native and Chrome
physical_level_generator_test.dart; run existing generator_test.dart,
solver_test.dart, physical_layout_codec_test.dart, physical_arena_test.dart,
physical_access_test.dart, and dependency_boundary_test.dart for the relevant
compatibility boundary. No broad unrelated suites or app builds are required
for this additive step. Actual device performance and large-board quality
remain unverified.
