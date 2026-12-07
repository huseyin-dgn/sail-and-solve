# GP-02.04D3A — Physical partial renewal admission planner

Base: `851fdc36bb6337150ca1042f17524ab08c7309b6`.

This stage adds a pure proposal API, not a live renewal policy. Existing D1/D2
providers, checkpoint formats, triggers and default mobile content remain unchanged.

- Accept only ordinary active physical Endless states with an empty depot and
  no pending/retained Future operations. Require a certified ordinary incoming
  batch and its exact current run namespace, matching catalog and arena profile.
- Preserve all retained train/wagon objects, cargo receipts, ship manifests,
  loading points, depot and remaining retrieval rights. Enqueue new ships
  through ShipFlow. Recompute the physical index on the combined board.
- Try at most 32 caller-supplied integer translations in order. All placements
  in the old authored geometry reserve their ground footprint even after removal.
  Disallow cross-wave support; no overlapping old/new footprint columns.
  Exact side interactions remain possible. Additional effective blockers are
  rejected by default; the explicit opt-in is for candidate evaluation only.
- Respect the current remaining cargo/capacity/queue/move limits. Cap retained
  geometry at 48 placements and proof estimate at 8 MiB (technical ceilings,
  not final gameplay rules). No unbounded search or time-based cutoff.
- Build a direct-load witness using the actual finite Journey game engine on
  the combined inventory and fleet, including retained departed manifests.
  Verify every step independently; reject a failed greedy route without
  claiming unsolvability. The certificate is not proof of optimality or of
  elapsed real-time feasibility. Proposal identity is fenced to its source state.

D3B must implement a separate, versioned rolling policy, bounded cohort/archive
semantics, multi-wave checkpoint validation, refill commit and fallback behavior.
Actual reuse of retired receipt coordinates requires archive work; this patch
only admits new stacks into unreserved coordinates. D4 covers special mechanics.
No live rolling renewal or production balance is claimed here.
