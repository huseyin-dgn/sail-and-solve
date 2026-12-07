# GP-02.04E / GP-02.05 — Physical mobile bridge (partial)

Opt-in technical Flutter integration of the certified all-five core content.
Existing production routes, campaign versions and provider save identities are
unchanged. The review launch target never writes player progress. The real
EndlessController can project physical geometry from a fresh or restored
configuration using the same app owner/save path as legacy content. A distinct
one-level development Journey campaign exposes the certified configuration to
JourneyController without changing the existing campaign. Only isolated tests
exercise player persistence; the review target remains separate.

- Exact integer footprint vertices drive a top-down polygon, not legacy AABB
  or layer-offset hit testing. Layer order draws upper cargo above lower cargo.
- Only live active-wagon cargo from the session view is rendered. Receipts
  remain geometry metadata, not duplicate visual ownership.
- Tap selection delegates to existing HarborSession and Core. The physical
  token does not add dragging, move costs, matching, or new game rules.
- Known advanced palette identities are explicit; raw and finished colors are
  distinct. No arbitrary suffix guessing.

Run from `apps/mobile`:

```
flutter run -d chrome -t lib/development/physical_review_main.dart
flutter run -d chrome -t lib/development/physical_review_main.dart --dart-define=PHYSICAL_ENDLESS=true
```

Optional `--dart-define=PHYSICAL_DIRECT=true` selects the direct-transfer
variant. The screen is a technical top-down review, not final 2.5D artwork.
No production menu or progression migration is included. General physical
palette expansion, full occlusion/reveal semantics and device acceptance remain
open. Advanced multi-wave partial renewal, active lineage merging and
uninterrupted dock occupancy are not implemented by this patch. Do not mark
D4F, E or GP-02.05 complete solely on these tests.
