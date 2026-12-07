# GP02 Advanced live renewal (development opt-in)

- Adds `liveRenewal: true` to the all-five Endless preset. Old provider and
  level identities, automatic/settled profiles and production routes remain
  unchanged. `PHYSICAL_LIVE_RENEWAL=true` enables the separate review entry.
- A late-wave committed transfer, transformation or Future scheduling may try
  admission: at most three remaining yard cargo, with a pending operation or
  a cleared yard. The existing finite planner must prove the merged board and
  the candidate must pass the live checkpoint invariants before publication.
- Publish an atomic version/barrier, retain exact transfer ownership, Future
  ledger, lineage records, station outputs, held cargo, storage and spent rights;
  grant exactly three additional station rights with the incoming wave. Fill
  vacant docks from FIFO, retain waiting ships and existing docks/reservations.
- A failed optional proposal leaves the already-committed player move intact.
  Settled refill remains the mandatory fallback. At most two waves remain in
  memory. Both must settle before archival: no partial deletion of a mixed
  manifest, interleaved lineage or retained footprint. This does not guarantee
  uninterrupted dock occupancy or arbitrary cross-wave solving.
- Materialized checkpoint reconstructs authored retained roots, area mappings,
  station/recipe policies, ships/trains, geometry and Future group receipts.
  Translated geometry must preserve a whole-wave offset and have no cross-wave
  overlap/support. Local save integrity is not cryptographic authentication.
- New test suite exercises separate identity, two-wave admission, manual and
  automatic reservation restoration, schema 1 and 2, finite witness playback,
  settled pair archival and malformed checkpoint rejection. These tests must
  be executed on the project Dart SDK; no device/frame-time acceptance claimed.
