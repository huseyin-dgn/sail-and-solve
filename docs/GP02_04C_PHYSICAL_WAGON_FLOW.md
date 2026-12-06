# GP-02.04C — Physical sequential wagon flow (candidate)

Base: develop `3ad12f6d1c596a5633f2c16b783c9b88ee88e4f3`.
GP-02.04B: native 9, Chrome 9, related regression 58 passed on Windows.
This patch is pending developer Dart analysis and tests.

Physical inventory and geometry remain immutable and include every authored
wagon, including waiting cargo and receipts. Only live active wagon cargo
occupies the access snapshot. Existing TrainFlow advances on committed empty
wagon departure, activates the next authored wagon(s) up to the configured
limit, and reconstructs access through TrainYard.replacing. Waiting cargo
remains owned and cannot be transferred. Undo and in-memory checkpoint restore
retain the previous immutable ownership and geometry. Canonical state already
contains wagon status, order, limit and complete layout; no key change.

Safety policy: no spatial reuse or overlap between future and current authored
placements in this version. If either source train is sequential, all lower
supports must belong to the same wagon as the upper cargo (even when both
wagons currently coexist). This conservative rule prevents a later activation
from depending on a departed support. Existing all-at-start cross-wagon
supports remain valid. Empty waiting wagons and initially empty active sets
with waiting cargo are rejected; an emptied active wagon with receipts is a
valid intermediate step before TrainFlow advances.

A newly arriving wagon can add lateral blockers to active cargo. A pending
Future Move retains its ownership and target reservation until its due turn;
existing completion validates current access. If now blocked, it fails
atomically, releases the lock/reservation, preserves the cargo and consumes
no additional completion move. If the new blocker is removed beforehand,
completion proceeds. This is an explicit implementation choice, not an
approved new cancellation rule; no free cancellation right is granted.

PhysicalGenerationRecipe.activeWagonLimit is nullable and opt-in. Null
preserves the prior generation path, identities, RNG consumption and proof
format. Sequential generation assigns whole supported stacks to a wagon and
reserves enough ground stacks to populate each wagon. Existing solver and
independent replay must approve the resulting finite Journey candidate.
Difficulty tuning, reused wagon coordinates, multi-area Consequence, Endless
refill/compaction, persistent session hydration, rendering and final production
content remain out of scope. A proof demonstrates solvability, not human fun.
