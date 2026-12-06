# GP-01 — Final gameplay decisions (2026-12-07)

Product decisions approved in the gameplay discussion; this is a target contract,
not a claim that the existing development campaign already implements it.
The latest explicit removal of fixed exit directions supersedes the earlier
fixed-direction proposal. Existing historical rules remain valid for their
versioned development content until an explicit migration is designed.

## Physical board and visibility

- Dense irregular cargo layouts, including horizontal, vertical and diagonal
  rectangular footprints. Size, cargo count, usable regions and layer limits
  are level-authored. Players do not rotate cargo or choose an exit direction.
- Same-layer physical overlap is invalid; an elevated cargo footprint requires
  complete support from the layer directly below, possibly from several cargoes.
- Normal accessibility: no overhead blocker, and at least one of the two lateral
  sides clear. Diagonal cargo can obstruct a side. Both sides blocked means
  inaccessible. Actual committed removal opens access, not a tap or animation.
  Exact side clearance geometry and the physical-vs-projection distinction must
  be implemented and tested in GP-02.02/03, not inferred from legacy graph edges.
- Physical occlusion and mystery are different. Mystery cargo is optional and
  mainly intended for difficult levels. Its presence, dimensions and non-color
  properties are visible when physically exposed. Only color is masked. Reveal
  requires ALL relevant surrounding blockers removed, not merely the normal
  one-side-clear condition. Avoid target highlighting or hints leaking color.
  Whether an otherwise accessible but unrevealed cargo can be moved is not
  explicitly decided; GP-03 must define a safe versioned interaction policy.
- Size/capacity catalog, color and category counts are level-authored. Capacity
  consumption depends on size; weights can be size-based or variable per cargo
  according to level policy. No fixed product color/count/size ceiling is chosen.

## Flow and mechanics

- Exactly three global docking points; FIFO ship order, next-three preview of
  permitted public properties. Capacity and max weight per ship. Acceptance may
  combine color, category, size and weight; visible, hinted or hidden policy.
  Unique ordinary target auto-sends; multiple legal targets require choice.
  No manual placement inside ships. Ready ships depart automatically.
- Train/wagon counts, active limits and arrival sequence are authored. Empty
  wagon departure and activation follow policy. Real source relationships and
  valid cross-wagon blockage matter. No player-controlled train operation.
- Temporary storage LIFO, size-based capacity, explicit destination, finite
  retrieval/undo rights and no retrieval of linked cargo. Departures are rewind
  barriers. Spent helper rights cannot be recreated by undo/checkpoints.
- Future Move: cargo delay, pending limit, visible countdown, reserved target,
  single-turn/advance-to-next wait, one move per elapsed wait turn, limited
  cancel costing one move; completion adds no move.
- Consequence: level-defined areas, direction, access, shared/separate depot,
  unlimited holding/direct transfer policy, cost and release order authored.
- Linked Cargo: atomic groups (existing supported 2–3 initially), no partial
  transfer, valid multi-ship assignments, configured group cost and supported
  Future combination. Unsupported combinations must fail closed.
- Cargo Balance: existing automatic four-region cycle, configured tolerances,
  weight display/preview and no departure while unbalanced. No manual Tetris.
- Transformation: configured Merge/Split/Convert recipes, costs, rights and
  stations; lineage and identity conservation. Admit only verified combinations.

## Modes and delivery

Journey uses authored progression, difficulty, stars and helpers. Personal
Endless uses varied verified waves, preserves live ownership and supports save/
resume. Ranked keeps separate fair rules and verified replay; no paid advantage.
Difficulty uses decisions, blockers, target branching, storage, mechanics and
solution costs rather than count alone. Production content counts, precise
numeric thresholds and economy values remain future tuning decisions.

Keep pure Dart Core as single authority, deterministic replay, versioned content
and existing saves. UI projects committed outcomes. No unrestricted UI solver.
Provider/store activation remains deferred until after gameplay and visual work.
