# GP02 — Physical manual balance and advanced renewal preflight

## Scope

- Opt-in manual Cargo Balance for the certified all-five physical Journey and settled Endless development preset. Existing automatic provider, level, and campaign identities are unchanged. Manual uses a distinct identity; the technical review launch defaults to manual (`PHYSICAL_LEGACY_BALANCE=true` opts back into the old version).
- The finite witness ranks explicit manual region choices using the authoritative balance forecast, including pending reservations. Checkpoints retain selected regions rather than enforcing the legacy cyclic allocation on manual ships.
- `PhysicalAdvancedRenewalPlanner` evaluates a single prospective second wave against an exact, isolated clone of the current state. It retains pending Future Move operations, linked membership, loaded manifests, departed receipts, current area ownership and transformation outputs/history. It uses FIFO ship flow, bounded whole-wave translations, no overlap of reserved old footprints, and a finite real-engine solution certificate for the merged board. Shared station allowance in the proposal is prior unspent rights plus the incoming wave's authored rights. No new rights are granted to the live session.

## Limits and acceptance

This is a preflight, NOT live advanced partial admission. The existing settled-wave runtime, archive, and materialized checkpoint behavior are unchanged. The preview deliberately limits retained waves to one, incoming waves to one, yard remainder to three, translations to 32, and proof to 32 steps. It does not certify all possible arrangements or arbitrary cross-wave recipes. A failed candidate returns null without altering the source. The next implementation must version the live provider, define actual two-wave station rights, retain and validate both wave namespaces in materialized checkpoints, and test compaction and cross-wave FIFO/lineage before publishing any preview as a live successor.

Run the new `physical_advanced_renewal_preview_test.dart` in VM and Chrome plus related physical advanced/all-five, checkpoint and manual-balance regressions. Mobile: `physical_manual_balance_content_test.dart`, `physical_content_integration_test.dart` and `manual_cargo_balance_mobile_test.dart`.
