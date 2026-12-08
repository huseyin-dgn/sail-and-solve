# GP02 — Rolling renewal and dynamic review

Development-only profiles. No production campaign, save selector, or visual redesign changes.

- Rolling uses the existing advanced all-mechanics provider with a distinct ID and fixed alternating authored lanes. It accepts only zero translation. The two-wave bound remains 16 roots and three waiting ships. The red ship must occupy dock A; blue/gold can use either B dock according to FIFO order. Admission with red still queued or in area B is rejected, not rearranged.
- Release an oldest completed wave only when its three ships departed with its own descendants, all source wagons departed, its one Future operation is completed and is the chronological prefix, its three lineage records form a prefix, and the normal archive checks pass. No mixed manifests or cross-wave lineage can be detached. Validate the new state against the same checkpoint policy before publishing. A rejected archive leaves the original state intact. The existing full-pair fallback remains.
- Rolling archives are rewind barriers. Admission still requires a finite solution certificate; no proof means no optional refill. Docks may be temporarily empty. New profiles do not promise continuous occupancy under every player choice.
- The dynamic review uses the existing ordinary procedural generator (6/12/18/24 cargo, 2/3/4/5 layer ceilings, mixed sizes and seeded rotations). It exposes four finite stages and the existing staged partial Endless profile; it does not change their generator identities. Dynamic all-mechanics population and variable economy are not yet implemented.

Review flags: `PHYSICAL_ENDLESS=true PHYSICAL_ROLLING_RENEWAL=true` (six-mechanic rolling); `PHYSICAL_DYNAMIC_CONTENT=true PHYSICAL_STAGE=0..3` (finite ordinary stage); `PHYSICAL_DYNAMIC_CONTENT=true PHYSICAL_ENDLESS=true` (ordinary staged Endless). Dynamic takes precedence if both development flags are specified. Manual balance remains the advanced default.

Acceptance: VM and Chrome rolling tests, previous live/mystery/partial tests, procedural generator and Flutter dynamic content tests. Test results are required before release.
