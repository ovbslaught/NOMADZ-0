# Arcade Island + Low Orbit / Deep Space + Clip/2.5HD/Voxel slice
Lane 3, 2026-12-10. Separate light scenes only. `norfolk_graybox.tscn` and the
player controller were not touched. No big assets; everything procedural.

## Healed, not rebuilt
Prior canon found on VM (`blitz-2026-11-23/canon-worktree/scene/`):
`arcade_island.gd` (Nov 22), `low_orbit.gd` + `deep_space.gd` (Nov 7). All
three `extends SceneBase` (old encounter/roster system not in this project),
so their geometry/lore were healed into self-contained `@tool` scripts on a
small shared `scripts/proc_primitives.gd` — no old-project deps dumped in.
Generated children are unowned (`Gen_*`), so editor preview never bakes nodes
into the .tscn.

## Scenes (project root, like underground.tscn)
- `arcade_island.tscn` — sand disc, dark deck, peach dusk, pink neon
  INSERT COIN arch, palms, 25 cabinets in 5 labelled rows: PICO / MAME / NES /
  SNES / ARCADE. Bodies = 1 MultiMesh, screens = 1 MultiMesh (2 draw calls).
  RETRO ONLY. No Steam/PC pipeline, no ROMs fetched/copied, no cores.
  `try_launch(system)` only runs a path Brett sets in the inspector exports
  (`pico_path` etc., all empty by default); empty/missing = no-op.
- `low_orbit.tscn` — station deck + dock arms + habitat ring + beacon, planet
  below with landmass/cloud patches and alpha atmosphere shell, slow rotation.
  Existing `shaders/star_sky.gdshader`. Earth-normal gravity (zero-g later).
- `deep_space.tscn` — Redshift platform, Rust Prophet at anchor, drifting
  rocks, beacon, star_sky, and The Listener (black body + cold slit, never
  explained in-scene). Cosmic-horror/deep-cold tone, no fever dream.
- `clip_voxel_test.tscn` — the light slice below, isolated.

Integration later (not done here, by design): portals/transit from Norfolk
(the underground_portal pattern), encounter NPCs (Chem/Rook/Nora per canon),
player spawn. Each scene has its own camera/sun so it opens standalone.

## VLC hyperreal clips -> snap back to 3D
Reality checked read-only 2026-12-10: `addons/godot-vlc` IS present —
GDExtension, `compatibility_minimum = 4.3`, win-x64 `godot_vlc.dll` +
`libvlc.dll`/`libvlccore.dll`, linux/android libs too, classes `VLCMedia` /
`VLCMediaPlayer`. Its GDScript API is not documented on disk, so this slice
does NOT invent calls to it.
`scripts/clip_snap.gd`: native `VideoStreamPlayer` plays Theora `.ogv` today
(that is all stock Godot decodes), full-screen, Esc skips, and on finish it
hard-cuts (no fade) back to live terrain, optionally snapping the camera to a
matched `snap_transform` so real footage and fever-dream terrain share framing.
Non-.ogv with VLC loaded emits `vlc_clip_requested(path)` — one marked seam to
wire `VLCMediaPlayer` after introspecting its methods in the editor
(`ClassDB.class_get_method_list("VLCMediaPlayer")`). No clip bundled,
`clip_path` empty = inert. Use Brett's own footage only.
Design: shoot/render clips at known Norfolk vantages, store the matching
camera transform beside each clip, trigger on portal/lookout, clip ends on a
held frame compositionally equal to the 3D view -> snap reads as reality
slipping. Keep clips short (3-8 s), 1080p max, .ogv until VLC is wired.

## 2.5HD billboard trees/bushes
`scripts/billboard_trees.gd`: 240 instances, 1 MultiMesh, 1 draw call,
procedural 64x96 painted sprite (teal canopy, pink dusk rim, nearest filter),
tiny billboard shader (StandardMaterial billboard + MultiMesh is unreliable in
Godot 4). Full billboard, not cylindrical — fine at ground level, note it if
the camera goes high. Set `sprite_texture` to one painted tree later; HD look
comes from high-res sprite + alpha scissor, not geometry. Next step if wanted:
2-3 sprite variants via instance color/atlas, still one mesh.

## Pixel/voxel destruction
`scripts/voxel_destruction.gd`: 20x12x2 grid in 1 MultiMesh, click breaks a
sphere at the camera ray (0.1 m march, no physics bodies), B blasts center,
R rebuilds, debris capped at 28 plain gravity meshes. Scale path: chunked
grids per building facade + saved cell state, never one giant grid; structural
collapse (unsupported cells fall) is the next real system, not in this slice.

## Caveats
- Placeholder primitives/labels, not final art. No collision on cabinets,
  rocks, planet, ship (deck/floor/dock arms collide).
- VLC playback itself is NOT wired or proven; the .ogv native path is wired in code but no clip was bundled or playback-tested.
- Validation status is in the lane report / BLACK-BOX, not claimed here.
