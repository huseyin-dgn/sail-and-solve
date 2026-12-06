# GP-02.03 — Physical access integration (candidate)

Base: develop `87b83b821f8ec55beefaa6e1cb18290920d10753`.
GP-02.01 and GP-02.02 passed the developer's native and Chrome suites.
GP-02.03 is pending local Dart analysis and native/Chrome tests.

## Opt-in static Journey board

`TrainYard(physicalIndex: PhysicalObstructionIndex(geometry), ...)` activates
physical geometry v1 / access policy v1. All placed cargo IDs must exactly match
wagon inventory plus removal receipts, including removed placements. The live
layer must match the placement. Legacy blocker edges are forbidden when physical
geometry is selected. A static board contains only all-at-start trains; empty
wagons still depart normally. Sequential arrivals and new placement insertions
are not admitted. Unsupported mode, enabled Consequence/multi-area policy,
Endless refill (including a physical wave returned by a provider), and materialized
Endless checkpoint decoding fail closed until their versioned contracts exist.
Existing levels leave physicalIndex null and keep the original behavior.

The immutable index is reused by TrainYard.replacing. Each committed source
removal reconstructs a support-closed live snapshot from authoritative wagon
ownership. `blockingCargoIds` is the effective set: overhead always, both side
sets only when neither side is clear. Its emptiness exactly matches normal
physical accessibility. `physicalAccessFor` separately exposes all obstruction
sets and the allClear predicate. No mystery color behavior is implemented yet.

CargoAccessibility, CargoTransferState.locate, CargoRemoval, target options,
GameQueries and loss checks already use the effective blockers. Future Move
keeps the live cargo until completion; cancellation does not remove it. Linked
and transformation routes use their existing atomic source-removal proposals.
Only removals change geometry occupancy; no new source cargo can appear while
a reservation is pending. Undo and in-memory checkpoints retain immutable
TrainYard snapshots. No new ownership registry or renderer-side policy is added.

Canonical game state adds physicalLayout only for opt-in boards: geometry and
policy versions, full profile, all authored placements in deterministic identity
order. No legacy state key or order changes. This protects physical state
fingerprints against different geometries; it is NOT a complete persistence
codec. Generator/remote-content encoding, Endless refill/compaction, external
replay compatibility, geometry-to-size mapping, and mobile rendering remain
GP-02.04/05 work. No production content is switched on by this patch. Consequence
requires area-isolated geometry, to be validated before integration.

## Acceptance

New integration tests exercise commands (not just geometry), cross-wagon
support, undo, in-memory checkpoint, reservation/completion/cancellation,
linked atomicity, transformation lineage, canonical identity and rejection of
invalid opt-ins. Run the new tests and the impacted existing engine, access,
mechanics, solver, Endless checkpoint and legacy regression suites. Native
and Chrome tests remain pending; do not report full GP-02 acceptance yet.
