# GP-02.04A — Versioned physical layout decode and replay boundary

Base: develop e2d3364288407f6f880f3025ece2aefd28ec02a4.
GP-02.03 developer logs: analysis clean, 13 native and 13 Chrome integration
checks, 426 native regression checks passed. This candidate remains untested
until the new local analysis and tests complete.

`TrainYard.physicalLayoutData` is the existing canonical writer. The additive
`PhysicalLayoutCodec` reads that exact v1 geometry/policy representation and
reconstructs validated geometry and obstruction indexes, not cached relations.
Unknown versions, extra/missing fields, malformed tuples, invalid dimensions,
unsafe list lengths and invalid geometry fail closed. The decoder accepts at
most 512 regions and 512 placements, dimensions/coordinates up to 100000,
512 layers and nonempty strings up to 1024 code units. These are external
codec safety budgets, not production gameplay limits. The decoder expects
already parsed JSON data; transport byte limits must be enforced upstream.
The existing writer has not changed and may emit data outside these external
budgets for unusually large in-memory profiles; such data is not admitted by
this codec.

`restoreYard` binds decoded geometry only to independently trusted trains and
removal receipts. The existing TrainYard constructor enforces exact IDs, live
layers, support closure and static lifecycle. It does not authenticate a save,
restore a GameState or prove that supplied removal receipts are legitimate.
Replay tests use the existing solver and certificate verifier with reconstructed
initial content; changed geometry must invalidate the certificate even if its
legal commands happen to be identical. No change to legacy fingerprints or
legacy generation, no production content activation, no new dependencies.

Still open in GP-02.04: physical generator and content pack integration,
sequential activation with support/reservation safety, Endless refill and
checkpoint/compaction, and external replay/save integration. Area-isolated
Consequence geometry and geometry-to-size policy remain open. Keep existing
GP-02.03 guards until the corresponding contracts and tests are implemented.

Validation: `dart analyze lib/src/entities/physical_layout_codec.dart` and
`dart analyze test/physical_layout_codec_test.dart`; `dart test -r expanded
 test/physical_layout_codec_test.dart test/dependency_boundary_test.dart`;
`dart test -p chrome -r expanded test/physical_layout_codec_test.dart`.
The dependency boundary test is native only. No full-suite rerun for this
additive codec unless analysis or targeted tests reveal an impacted path.
