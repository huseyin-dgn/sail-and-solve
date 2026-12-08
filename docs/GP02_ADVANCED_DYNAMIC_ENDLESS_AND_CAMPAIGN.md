# GP-02: Advanced dynamic Endless and campaign candidate

Baseline: `dcc9790`. Existing fixed-wave, rolling and ordinary procedural content identities remain unchanged. New opt-in provider identity suffix: `-procedural-v1`.

## Dynamic authored waves

* Four ordinal stages: 0, 1, 2, 3 (dense tail repeats stage 3). The run seed selects supported small/long blue covers; the base seed and sequence determine geometry. Stage 0 has eight roots; the upper bound is 19 roots / 20 capacity units per wave.
* The existing finite generator constructs real extra red/blue cover cargo, exact ship obligations, and stable catalog/station recipes. Endless uses canonical unrotated packing and a stable five-layer arena. All new roots use the existing per-sequence Endless namespace. The ordinary finite generator preserves its prior layout and IDs.
* The wave is certified by real engine commands before admission. The optional rolling route uses the existing alternating lanes and whole-board proof, with a 64-step bound and the existing byte bound; rejected overlap or proof candidates do not publish. Settled refill is retained. No guarantee of all three docks occupied on every turn.
* Stage progression counts completed waves; incoming content is determined by the wave ordinal, not the current displayed stage (a pre-admitted wave may be harder than the current wave). At most two retained waves, 38 roots and 40 capacity units.

## Checkpoint and archive

The same deterministic authored reconstruction validates every retained wave; no generation attempt or stage is accepted from checkpoint metadata. Archive totals use a fixed-size prefix sum (first three ordinal stages, then a constant dense tail), not an unbounded historical regeneration or a fixed-eight assumption. Three transformation records and one linked operation per wave remain invariant. Checkpoint validation retains existing manifests, geometry, rights, operation and reservation checks. No old save migration.

## Campaign/controller integration

Four independently certified levels (areas, areas + transformation, all five, all six), unique campaign identity, sequential unlock prerequisites, existing JourneyController save/progression path. New development content entry points expose the dynamic Endless profile and the candidate campaign. The normal main-menu routes may opt into this content using `PHYSICAL_PRODUCTION_CANDIDATE=true` at build time. Default routes and beta/remote content remain unchanged. Resume routes existing runs by saved identity without migration; the journal retains its strict owner/content checks. Economy, player-facing tuning, and final art are not part of this package. JourneyMechanic metadata still represents the five existing enumerated mechanics; Mystery is represented by the geometry marker.

## Verification

Run the new dynamic Endless tests in VM and Chrome, related legacy physical and procedural tests, and the new campaign/controller Flutter integration tests. Required acceptance includes stage progression, mixed root counts, replay, compaction, repeated resume, corrupted archive rejection, and at least one rolling admission/prefix retirement. The tests are not yet run on the local SDK.
