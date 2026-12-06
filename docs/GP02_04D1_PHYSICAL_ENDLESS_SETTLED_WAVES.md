# GP-02.04D1 — Physical Endless settled-wave core (candidate)

Base: develop `98865694671bb567710efa8dd37c40c8f5f2a5d0`.
GP-02.04C native/Chrome integration and regression tests passed on developer host.
This candidate is not full GP-02.04D acceptance.

## Contract

Physical Endless is opt-in through `PhysicalEndlessContentProvider`, with an
initial `SolutionCertificate` and a certificate per replacement `EndlessWave`.
Legacy providers continue the legacy path. The normalized finite proof state is
constructed with `physicalEndlessProofState`. Proofs are independently replayed
by the real engine, with exactly one wagon-to-ship transfer per cargo; no runtime
search is required by this core. A trusted provider must prepare those proofs.
Initial and replacement batches must be ordinary, with an exact shared arena
profile, stable matching catalog, no legacy placements or blocker edges, and
matching ship target totals. New physical identities use the request namespace.

This first policy uses clearedWave, settledPrefixWaves, a positive checkpoint
interval, no queue-only refills, no simultaneous waves, no cross-wave storage
obligations, no enabled special mechanics or opaque departure/outcome/checkpoint
callbacks. Each wave starts with one to three empty active ships and no queued
ships. The geometry cap remains 512; actual limits are level-authored. Ship
vacancies during a wave are permitted; they do not trigger new cargo generation.

Once all cargo is in departed manifests, the next wave is validated before the
old complete wave is archived in the private proposal. Rejected content leaves
all old owners, receipts, geometry and counters intact (the triggering move is
still committed). Successful renewal retains the same docks, storage, retrieval
rights, spent allowances and cumulative statistics; it swaps the geometry and
creates the existing refill rewind barrier. Old complete wave geometry is not
retained. Profile changes and matching catalog growth are rejected. No renderer
projection is required for physical mode. Checkpoint decoding rebinds exact
geometry to the stored inventory and checks the trusted mode/profile/catalog,
current wave identities and namespace. Local checkpoint validation is not a
cryptographic anti-cheat mechanism or ranked admission proof.

## Acceptance / open work

New tests cover settlement, bounded repeated waves, stage advancement, schema 1
replay, materialized checkpoint restore, rejected proofs and namespaces, provider
failure, invalid policy, and damaged checkpoints. Fixture provider solves small
batches only in tests. Native and browser execution are pending on developer host.

D2 must add a production-quality deterministic physical content provider and a
bounded offline proof generation/admission workflow. Overlapping waves, reuse of
partially vacated space, queue continuity between waves, special-mechanic mixes,
large-wave performance, ranked policy, and mobile projection remain open. This
candidate does not switch the default Endless provider or publish content.
