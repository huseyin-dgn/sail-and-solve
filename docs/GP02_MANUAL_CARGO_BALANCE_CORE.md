# Manual Cargo Balance – core protocol (development)

Base: ea5a0ba4bcd08ef18177aecab3edfe78f06bdbfc.

New opt-in ship policy `manualPlacement: true`. For a manual ship a single
transfer must provide `balanceRegion`; an atomic linked transfer supplies
`balanceRegions` for every member assigned to a manual ship. No implicit
choice, no extra choices for automatic ships, no change to ordinary transfer
cost or ownership. Deferred operations retain selected region and sequence.
Cancellation releases weight/capacity but does not rewind sequence. Region
weights are derived from the actual manifest. Multiple loads may share a
region; no region-size/capacity rule has been specified. A full unbalanced
ship remains in port. Existing retrieval policy is retained.

Queries expose manual placement, region weights and preview; direct area
admission probes one valid region without committing; solver enumerates all
four choices per manual member. Legacy automatic commands and canonical
snapshots do not gain a new field. Manual commands and checkpoint snapshots
serialize the explicit choices. Existing physical provider validators check
the placement policy against their trusted policy.

This is the protocol layer, not a complete migration of existing physical
content. Existing certified automatic profiles are unchanged. New manual
physical content/certificates and interaction widgets, live advanced partial
renewal, final acceptance and the complete visual redesign remain separate.
The mobile controller accepts choices but no new visual widgets are installed.

Verification: exact source context and patch application/reversal checks in
local fixture; full Dart/Flutter runtime validation must be run in repository.
