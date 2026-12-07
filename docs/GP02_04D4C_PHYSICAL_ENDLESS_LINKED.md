# GP-02.04D4C — Physical Endless Linked Cargo and combined profiles

Base: develop `959e9753e25f1c65a050e6128715a90cd5586b32`.

This batch covers Linked Cargo and the Linked/Future/Balance subset of D4F.
Consequence and Transformation are not enabled by this change. Those mechanics
require area-aware ownership and transformed lineage-aware geometry/checkpoints,
respectively. Their existing nonphysical behavior remains untouched.

## Contract

- Four opt-in save/provider identities: Linked, Linked+Future, Linked+Balance,
  Linked+Future+Balance. No change to ordinary or existing Future/Balance presets.
- Stable wave-local group IDs, deterministic same-wagon/same-layer grouping,
  same color/category, pairs and triples, one move and one turn per group.
- Both/all members must be accessible before a group can move. No linked cargo
  retrieval or independent member movement. Ship distribution uses existing
  atomic group commands, real weight/capacity checks and FIFO departure flow.
- Future groups inherit the two-turn delay from the layer-one policy. Every
  member is locked and reserved atomically; cancellation and rights remain
  run-scoped. The existing no-admission-with-pending-reservations guard remains.
- Proofs use only direct single/group loads and bounded wait-until-next commands.
  Every remaining source ID must appear exactly once, and independent engine
  replay must win. No helper, cancellation, storage, or retrieval in admission.
- Finite proof normalization removes groups already entirely off the wagon;
  live state retains group definitions, ownership and reservation receipts.
- Materialized checkpoints compare authored group membership with retained
  geometry/source identities and reject incomplete groups, altered costs and
  invalid delayed group membership. Existing local integrity model is not
  server authentication or anti-cheat.
- Existing prefix archive removes fully archived groups/receipts. Partial
  renewal preserves all retained groups, and certifies the merged arena.

## Development profile limits

12 initial cargo; 18 advanced (triples) or 24 advanced (balance pairs), two
layers, three colors, same-size cargo with weights 1/2, threshold 3 remaining
cargo, maximum 48 retained placements, two retained waves. These are test
presets rather than final difficulty or arena art. No mobile activation.

Run the new physical_linked_endless_test.dart in native and Chrome, then run
regression tests for linked, future, balance, physical renewal, checkpoints,
archive and solver. Cross-mechanic production acceptance remains open.
