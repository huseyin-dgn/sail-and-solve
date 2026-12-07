# GP-02.04D4F — Certified all-five mechanics development profile

Base: aeba9790e435913a344c784a3086a4e7f8e70a03.

## Scope

- `PhysicalAllMechanicsDevelopment.journey()` returns a finite, certified Journey configuration and proof via the existing wave envelope.
- `PhysicalAllMechanicsDevelopment.endless()` returns a separate opt-in Endless configuration. The provider's save identity ends in `-all-five`; prior provider identities and default `combined: false` are unchanged.
- A wave has eight original cargo IDs and nine capacity units. Three recipes (merge, split, convert), an area crossing, and one three-member delayed linked group are required to complete the authored wave. Merge and split preserve the net physical cargo count here.
- The gold ship has four slots, weight limit six and exact front/rear and left/right balance. The correct order places weights 1, 2, 2, 1 in the four regions. The group reserves three positions atomically for two turns; the other two ships do not require balance. Zero cancellations and retrievals are explicit development-profile choices, not global game rules.
- The combined checkpoint validates the future policy, authored group, group ownership, operation sequence, area, target, capacity/weight and balance positions. Prior advanced checkpoint policy remains strict. On a settled refill, the prior operation receipt is removed, but the monotonic sequence and lineage archive remain.
- Proofs are generated and independently replayed by the existing finite engine. No change to scoring, ship departure or physical-access semantics.

## Not completed by this patch

The profile is a bounded authored fixture, not the final procedural generator or difficulty curve. It still uses settled-wave renewal; no new wave is admitted while area cargo or transformation lineage is live. Three global docks remain fixed, but all-three continuous occupancy and advanced partial admission are not promised. The core Journey/Endless entry points are not yet wired to the Flutter campaign, save routing or production content selection. Reverse-direction content, more cancellation/recovery variants and arbitrary mechanic combinations are outside this fixture. Do not close all of D4F or GP-02.04E on these tests alone.

## Validation

Run the five new native and Chrome tests, then the affected advanced, balance, future, linked, transformation, consequence, Endless checkpoint and solver regression suites. The expected assertions include real group reservation completion, a wrong-order full unbalanced ship, rejected modified checkpoint policy/membership, three settled waves and a distinct old/new save identity.
