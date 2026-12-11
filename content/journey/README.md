# Journey geographic catalog

Harbor stories are authored in `harbor_information.json` schema 2. Every one of
the 332 stable IDs requires distinct TR/EN About text and a `didYouKnow` object
with separate `titleTr`, `titleEn`, `tr`, and `en` fields. Sources stay in the
offline data, outside the player-facing story sheet. Compile with
`python tools/build_harbor_information.py`, format the generated Dart, then run
`python tools/build_harbor_information.py --check --dart <project-dart>` and
`python tools/test_harbor_information.py`. Never edit generated Dart by hand.

`harbor_information_review.json` records the 11 December 2026 editorial review
of all 332 bilingual entries: per-port evidence notes, source references, region
and SHA-256 of the reviewed record. The regression test rejects missing reviews,
changed text and stale source references. It cannot establish historical truth:
when editing a story, read the substantive source, check identity and both
translations, and update its evidence and digest only after that review. WPI and
Natural Earth support geography; they do not prove historical or economic facts.

All 332 harbor scenes are now local, distinct 480×240 WebP derivatives at quality
82. The final 91 scenes cover Caribbean, North America, South Atlantic, Andes and
Arctic; the existing 241 images remain unchanged. `harbor_scene_provenance.json`
records IDs, prompts, references and derivative hashes. Raw generations and QA
sheets remain outside application assets. `missing_harbor_briefs.json` has no
pending locations. Future art registration uses `register_harbor_scenes.py` with
an inspected batch; existing art replacement additionally requires its exact
current SHA-256. Run `prepare_journey_harbor_briefs.py` and
`audit_journey_visuals.py` after registration. No runtime image service is used.

`catalog.json` is the reviewed presentation catalog: 18 stable region IDs,
332 unique NGA WPI port IDs, localized names, explicit geographic scopes,
camera bounds, Natural Earth marine label positions and current level links.
Coordinates refer to WPI harbor points, not surveyed channel centerlines.
Marine label anchors are representative points of clipped Natural Earth sea
polygons; they are cartographic labels, not gameplay locations.

`levelBindings` is an explicit stable level-ID-to-location-ID mapping. Existing
campaign IDs, versions, group IDs, save keys and unlock logic are unchanged.
The physical candidate has 28 configured levels; legacy has 8. Other locations
remain planned and cannot launch a game. New gameplay must be deliberately
bound here; ordering never grants content or access.

Region cover art is illustrative, not photography or cartographic evidence.
The original twelve covers are preserved. Six additional covers use the built-in
imagegen tool; the exact prompts and original output references are recorded in
`cover_prompts.json`. Bundled derivatives are 400 x 200 WebP. The 28 currently
configured locations have individual 480 x 240 illustrated harbor scenes.
Two independently generated planned-port scenes (Honolulu and Papeete) bring
the registered total to 30. `missing_harbor_briefs.json` lists the exact 302
outstanding ports and grouped location-specific production briefs. Briefs are
not finished artwork; local landmark references still require review.
`harbor_scenes.json` contains location briefs; `harbor_scene_provenance.json`
records the exact built-in imagegen prompts and output references. These are
stylized scenes, not photographs or survey evidence. Planned locations without
verified scenes retain
explicitly labeled geographic insets sharing the existing cached regional paths.

Build steps (Python 3 with requests, pyshp and shapely; no Flutter dependency):

```powershell
# Normal route work: uses only the pinned 3.3 MB land archive, never relief.
python tools/reorder_journey_routes.py --catalog-check
python tools/reorder_journey_routes.py              # preview under build/
python tools/reorder_journey_routes.py --apply      # validated, with rollback
C:/dev/flutter/bin/dart.bat format apps/mobile/lib/presentation/journey/journey_catalog.g.dart
python tools/audit_journey_visuals.py
python tools/prepare_journey_harbor_briefs.py

# Full geometry/terrain rebuild only when map source imagery actually changes:
python tools/fetch_journey_sources.py
python tools/build_journey_geography.py
C:/dev/flutter/bin/dart.bat format apps/mobile/lib/presentation/journey/journey_catalog.g.dart
python tools/build_journey_visuals.py
C:/dev/flutter/bin/dart.bat format apps/mobile/lib/presentation/journey/journey_visuals.g.dart
```

The build uses the checked-in catalog. `select_journey_ports.py` documents the
one-time editorial selection; running it is an intentional catalog replacement,
not a normal build step. Review any newly selected ports and labels before use.
Upstream archive changes fail the hash check and require review. The source
manifest records versions, input sizes and hashes; bundled map attribution is in
`apps/mobile/assets/maps/SOURCES.txt`. Natural Earth and NGA WPI are public-domain
data. No runtime network calls, location permission or paid map service is used.

1:10m Natural Earth cannot represent every small harbor or narrow strait. The
shared equirectangular regional projection preserves relative geography with
cosine correction at camera center, not surveying or high-latitude navigation
accuracy. Arctic rendering now uses a north-pole-centered azimuthal equidistant
projection, configured in `visual_parameters.json`. Its source geometry, raster,
markers and marine labels use the same transform. The original geographic JGM1
files, coordinates, cameras and catalog remain unchanged.

Visual build dependencies also include Pillow, NumPy and SciPy. The compiler
fetches the pinned Natural Earth II shaded-relief archive at build time if
needed; the 185 MiB source raster is never bundled. It creates 37 bounded WebP
tiles, two polar JGM1 levels of detail and 18 JRT1 route files. Every exported
decorative route is validated against original 1:10m land, including float32
round-trip. Unresolved links are omitted and recorded in
`visual_source_manifest.json`; these are game decoration, not navigation routes.
No elevation calculations or complex textures run per frame. Path cache: five
assets; raster decode cache: four recent asset/size buckets. Level list remains
lazy; card images decode at 480 px width.

`identity_lock.json` records the baseline WPI coordinates, source IDs, regions,
names, camera bounds and level bindings. Display order is intentionally excluded
from identity. `route_order_seeds.json` retains the patch itineraries for
comparison and defines the reviewed coastal itineraries and marine grid sizes.
Connectivity optimization cannot reorder presentation chapters. Main maps show
exactly three separated harbor names at normal mobile sizes; compact ART-11
maps show numbers only. Names remain above their own numbered callouts.

The source coast is rasterized conservatively using whole-cell footprints,
including sub-cell islands. Both source geometry and routes use the same polar
projection for Arctic validation. Alternative marine paths reduce crossings
without deleting connections; unresolved links stay explicitly omitted. The
before/after statistics and exact omissions are in `route_revision_report.json`.
JRT1 contains decorative offshore polylines, not surveyed navigation channels.

Future 332-level campaigns must bind new stable level IDs explicitly and supply
real gameplay content. Geographic order must never grant unlocks or migrate
existing IDs. Review intentional additions against the identity lock; preserve
old bindings and save/version compatibility. First-playable selection always
follows active campaign order, while maps and cards follow the shared catalog.
