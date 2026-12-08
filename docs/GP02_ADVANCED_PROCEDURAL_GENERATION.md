# GP-02: advanced procedural Journey generation v1

Separate development-only finite generator, not a migration of existing Journey
or Endless profiles. The source template is the certified advanced authored
provider; generated geometry, cargo and ship obligations are reconstructed
before obtaining a new finite solution certificate.

## Recipe

- Integer seed 0..2147483646, stage 0..3.
- Families: all six; all five (no mystery); areas + transformation; areas only;
  transformation only. Manual balance is supported only for the combined family.
- Holding/direct area transfer, shared/separate storage, forward/both directions
  are explicit recipe choices. No area options are allowed on a transformation-only recipe.
- Stage 0 has the original root population (8 combined, 5 other). Stages 1..3
  add 1..3 red covers and 2..4 full supported layers above the blue long cargo.
  A seed-derived bit selects either one long or two small covers per blue layer.
  For combined families the count ranges are 8, 11..13, 13..16, 15..19.
  Maximum occupied depth is respectively 2, 3, 4, 5.
- Each extra unit and its weight is added to the corresponding real ship target.
  Gold balance, delayed group and recipe rights are unchanged.
- The first candidate uses a rotated blue tower for odd seeds at stage > 0;
  the second uses unrotated geometry, without reducing count or mechanics.
- Proof attempts are bounded (2 candidates, 40 steps, existing witness byte limit).
  Failure returns no content. The complete finite certificate is replayed against
  the same configuration. No search/time/optimality or universal solvability claim.

## Integration

`PhysicalDevelopmentContent.advancedDynamicJourney` constructs a finite level.
The review entry point supports `PHYSICAL_ADVANCED_DYNAMIC=true` and
`PHYSICAL_STAGE=0..3` with the existing direct/manual controls. Advanced dynamic
Endless is explicitly rejected by this review option until variable root counts,
recipe/ship obligations and stage-dependent archive totals can be persisted safely.

No existing save/provider IDs, production routing or visual layout policy are
changed. The current fixed-size rolling Endless profile remains independently
available. The five families are authored combinations, not all possible subsets
of six mechanics. No mystery markers are assigned to linked members. No new
player assistance/undo/time rules or production difficulty calibration are added.
