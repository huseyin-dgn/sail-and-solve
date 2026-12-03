# PRO-04C — Visual and interaction update

Baseline: exact tracked and untracked files from `sail-pro04b-complete.zip` (after PRO-04B). Apply this patch once to that working tree; do not reapply previous visual patches.

- 20 independent opaque-color, transparent-background cargo sprites, plus quay and water textures. Existing boat and island art retained. Sprite hit silhouettes match the new projection.
- The accessible cargo/blocked cargo distinction and counts derive from `CargoLocation.blockingCargoIds`. Tapping a blocked cargo highlights its actual blockers without issuing a command. The Core is unchanged.
- An ordinary cargo with exactly one valid ship target and no other explicit mechanical choice sends on tap through the existing selection/command path. Multiple ship targets stay selectable on scene. Transformation, linked groups and area choices retain explicit handling.
- Journey uses 32–36 logical-pixel node faces, 48 logical-pixel hit regions, real progress colors and horizontal navigation/pagination. Locked nodes do not start sessions.
- HUD, empty depot slots, buttons, arrival and result panels use a quieter palette. Existing menu navigation and game rules are retained.
- PRO-04B fixtures and solution proofs are unchanged. The 96-load fixture is a capacity test, not production content or a final difficulty design.

Validation: git application/reversal and asset decoding checked independently; Flutter SDK was not present in the patch authoring environment. Updated widget tests are provided, not claimed to pass. Run mobile analyze/test and view the real 393x852 and narrow-phone screens before accepting. Device FPS and memory have not been measured.
