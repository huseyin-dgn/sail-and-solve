# GP02 — earlier flow and physical mystery review

Base: `72136def90eda1cf33a7571761ac827466bba9ee`.

## Early advanced Endless (opt-in)

`earlyRenewal: true` requires `liveRenewal: true`. It has separate provider and
level identities; the existing settled/live v1 policies and their saves are
unchanged. On a committed cargo/transform/future scheduling event, a first-wave
dock vacancy with at most five remaining yard cargo allows an optional two-wave
proof. The previous late boundary remains a fallback. Existing geometry,
capacity, reservation, lineage, queue, certificate and checkpoint validation
still decides whether a proposal may publish. No forced ship arrival, no changed
FIFO ordering, no third retained wave and no promise of constant dock occupancy.

## Physical mystery policy v2

`PhysicalCargoPlacement.isMystery` defaults to false. Geometry policy v1 keeps
its original eight-element placement tuples. Policy v2 uses an additional true
marker only on authored mystery placements, and rejects noncanonical markers.
The color is masked until all active overhead and lateral obstructions are gone.
For this conservative development rule, a still-masked load cannot be moved,
transformed or used for target enumeration. This is a chosen interaction policy,
not a previously approved production rule. Reveal is derived from current
committed occupancy (undo/arrival can restore an obstruction and the mask).
Ordinary one-clear-side access is unchanged. Only ordinary finite physical
Journey is enabled. Endless and unverified mechanic combinations reject it.

Top-down complete occlusion is calculated using exact rational intersections
with the immediately higher live layer. Higher live cargo has support through
that layer, so duplicate overlap from several layers is not counted twice.
The canvas omits fully covered tokens, including their hit and semantics nodes.
Partially exposed cargo stays in the existing layered polygon projection; the
masked token uses neutral paint, '?' and a color-free semantic label. The Core
still stores real cargo identities/properties; this is gameplay masking, not
cryptographic secrecy from a local save or debugging tools.

## Finite review

`PhysicalFlowMysteryDevelopment.journey()` builds two sequential wagons, three
fixed docks and three FIFO queued ships; the entire level is replay-certified.
No campaign progress migration or production content is replaced. This small
technical fixture is not the final dense harbor layout.

```
flutter run -d chrome -t lib/development/physical_review_main.dart --dart-define=PHYSICAL_MYSTERY_FLOW=true
flutter run -d chrome -t lib/development/physical_review_main.dart --dart-define=PHYSICAL_ENDLESS=true --dart-define=PHYSICAL_EARLY_RENEWAL=true
```

Follow-up: continuous multi-wave ship occupancy, rolling prefix archiving,
Mystery support with advanced mechanics and Endless, production integration,
real-device performance and the complete visual redesign.
