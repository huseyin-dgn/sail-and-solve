# PRO-04 reference correction (uncommitted review)

Apply on top of the previously applied `sail-and-solve-pro04-visual-redesign.patch` at `202dccb`.

- Gameplay source: user-approved side-by-side portrait gameplay reference. Separate cropped/masked high-angle empty boat, containers, pier and stone texture; runtime cargo/ship state stays authoritative. No controls or status baked into the assets.
- Journey: standalone blank-island illustration and eight actual level nodes. No invented stars/XP/currency. Port shortcuts remain separate. Locked level callbacks remain null. Debug preview is a small separate entry.
- Individually authored geometry: direct blockers overlap and unrelated rectangles remain disjoint. Existing cargo IDs, colors, blockers, capacities and command sequences are unchanged. This does not add cross-wagon blocking or larger production content.
- No new dependency, no per-frame geometry generation. Existing camera gestures, transition events, mechanics and save behavior remain. New images are WebP.
- Existing PRO-04 analyzer imports cleaned; new focused geometry, map and asset tests supplied. Flutter tests and rendered device acceptance still need to be run on the actual checkout. No device FPS claim.
