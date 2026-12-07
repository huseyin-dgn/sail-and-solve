# GP-02.04D2 — Deterministic physical Endless development provider

Base: develop `7e3bfb742e44d070daa0fe157ed4dff25952bf3b`.

## Contract

`ProceduralPhysicalEndlessProvider` implements the D1 opt-in interface. Its
versioned fixed catalog, arena and independent cargo policy are identical for
every wave. `PhysicalEndlessDevelopment.configuration()` is a separate Core
entry point; existing development, shipped content and ranked mode are not
changed. Numeric wave identities use the D1 request namespace, while the
initial wave uses `endless/<seed>/initial/`. Condition and size identities are
stable rather than growing per wave.

| Stage | Shipped threshold | Cargo | Max layers | Wagons | Max normal gap |
|---|---:|---:|---:|---:|---:|
| starter | 0 | 6 | 2 | 2 | 4 |
| easy | 6 | 12 | 3 | 3 | 3 |
| medium | 30 | 18 | 4 | 4 | 1 |
| dense | 84 | 24 | 5 | 5 | 0 |

Arena 160 × 100, three colors and fixed ship obligations, same size catalog
throughout. Footprints use 100 world-area units per capacity unit. Equal-sized
long cargo may have different weights. Normal packing reuses the GP-02.04B
lattice rotations, shelf packing and supported stacks. The last of four
bounded attempts uses horizontal stacks with a 20-unit clearance and maximum
stack depth. This is a development safety fallback, not a claim of human
puzzle difficulty. Every accepted candidate must satisfy the same geometry and
D1 certificate rules. A failed candidate is not published.

## Determinism and resource bounds

Integer seed mixing, no platform hash or wall-clock cutoff. Four attempts,
24 cargo maximum, 96 capacity units maximum, 24 direct loads per witness,
8 MiB conservative witness fingerprint allocation ceiling. The direct witness
commits one real legal command per load, then verifies the resulting certificate
independently. No general solver search is launched at renewal, and the
certificate does not claim optimality. D1 rechecks the proof on admission.
These bounds do not constitute device frame-time or memory benchmarks.

The Journey generator's default ID, condition, gap, rotation and height paths
are unchanged. The optional private candidate flags are only used by D2.

## Remaining scope

D1 still refills only at fully settled wave boundaries. No partial arena
renewal, queued ship waves, special-mechanic combination, production catalog,
ranked activation or Flutter wiring is enabled here. Human difficulty and
mobile frame-time require later acceptance. Local native/Chrome execution and
relevant regression checks are required before closing D2.
