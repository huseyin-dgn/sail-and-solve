# GP-02.04D4B — Physical Endless Future Move

Base: ce5834a5. Opt-in normal Future and Future+Balance development providers;
existing ordinary/partial/balance provider identifiers and proof formats remain
unchanged. Reuses D2 and D4A geometry. Layer-one cargo delay is two turns, with
two pending operations and three run-scoped cancellation rights. A cancellation
consumes one move. Balance reservations use issue sequence. These are development
profiles, not final level tuning.

Fresh batches require an independent replayed finite Journey certificate with
one wagon-to-ship command per original cargo and at most one wait-until-next per
cargo. The serial witness is bounded by 2N commands and an 8 MiB estimate; it does
not establish optimality or guarantee a solution for every possible player path.
Merged witnesses omit delays for already loaded cargo because the Journey public
constructor rejects that initial location; live rules remain intact.

Optional partial admission is deferred while any operation is pending or storage
is occupied. Completed/cancelled records do not prevent renewal. On successful
admission the existing merge/archiving code preserves ledger, rights and sequence;
settled-prefix archive removes only records belonging to archived cargo. Actual
pending operations remain in the original state until completion/cancellation.
The next eligible cargo move can trigger renewal. No attempt is made to migrate
an active reservation into a changed arena or ship queue. Existing D1/D3B fallback
remains. Pending reservations and delay policy are checked at materialized restore.

Validation: new native and Chrome tests, plus targeted Future, Balance, physical
Endless, solver, compaction and existing legacy regression tests. Runtime evidence
is pending local execution. Linked, Consequence, Transformation, ranked and UI
integration remain separate work. The development generator is not enabled in the
mobile default. No new backend or package dependency.
