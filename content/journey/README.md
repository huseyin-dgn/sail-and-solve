# Journey geographic catalog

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
configured locations now have individual 480 x 240 illustrated harbor scenes.
`harbor_scenes.json` contains location briefs; `harbor_scene_provenance.json`
records the exact built-in imagegen prompts and output references. These are
stylized scenes, not photographs or survey evidence. Planned locations retain
explicitly labeled geographic insets sharing the existing cached regional paths.

Build steps (Python 3 with requests, pyshp and shapely; no Flutter dependency):

```powershell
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
