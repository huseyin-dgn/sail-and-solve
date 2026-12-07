# GP-02.04D3B — Opt-in partial physical Endless renewal

This step wires the D3A immutable admission planner into ordinary physical Endless. It does not activate the development preset in the mobile UI, alter the default settled-wave provider, or enable ranked/combined mechanics.

## Policy and deterministic admission

- `PartialPhysicalEndlessContentProvider` is a separate versioned opt-in; initial source, ship and cargo identities use `endless/<seed>/initial/` and later identities use the engine-issued sequence namespace.
- `PhysicalEndlessDevelopment.configuration(partialRenewal: true)` selects a distinct save/configuration and provider identity. The default remains unchanged. The development threshold is three remaining yard cargo, at most two retained waves, at most 48 retained placements, and 3 queued ships (in addition to the fixed three loading points). Initial and new batch proofs remain mandatory.
- After a successful cargo move, while storage is empty and remaining yard cargo is at/below the threshold, attempt a bounded whole-wave translation (up to 32 ordered offsets). No attempt is made solely because of clock updates or resume. The current engine's D3A geometry, capacity, namespace and real direct-load replay validation is authoritative. An accepted partial renewal is atomic and closes undo history. No old footprint changes position. New effective blockers on existing cargo are forbidden.
- A failure to obtain, fit or prove a partial candidate defers admission without losing cargo or turning a successful move into a technical failure. The unchanged settled-wave path is the mandatory fallback, including explicit provider errors at a cleared boundary. This is not exhaustive packing and does not guarantee partial admission at every threshold.

## Archive and save integrity

Archive only a contiguous completed prefix; a wave's ships must have departed with its own cargo before independent archival. Cross-wave manifests defer archival until the combined component has settled. At most two waves remain retained; no third is admitted until a prefix can be archived. Coordinate reuse is allowed only after the original receipt/placement is archived. Support relationships across waves remain forbidden.

Partial checkpoint restore validates exact inventory and geometry, a chronological disjoint wave-root partition, the original initial geometry while retained, same catalog/profile, per-wave ship capacity obligations, namespace ownership, bounded retained history and no cross-wave support or overlap. Existing D1/D2 checkpoint rules remain unchanged. This is local integrity validation, not authentication or ranked anti-cheat. Schema 1 command replay and schema 2 materialized checkpoints use the same provider identity and real engine.

## Acceptance

Run `physical_partial_renewal_test.dart` on VM and Chrome and relevant physical Endless, solver, archive and core regressions. The new tests cover automatic admission, prefix archive/coordinate reuse, FIFO, failure deferral, replay, compact restore, malformed roots, bounded repeated renewal and the separate procedural preset. Runtime and mobile frame-budget acceptance remain open until measured on the actual target environment. Future, Linked, Balance, Consequence and Transformation are still outside this ordinary partial policy. D3A's reserved receipts are not reused before archive. The numerical thresholds are development defaults, not final gameplay balance.
