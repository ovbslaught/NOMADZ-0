# "The World Fell Silent" — direction (2026-12-10, sprint lane 4, read-only check)

## Answer

**It is not an add-on. It is music/audio, and it is already in the project.**
Nothing to enable in Project Settings → Plugins. Do not look for it in `addons/`.

Evidence, PC `C:\Users\NewUser\Documents\New Game Project` (checked over SSH, read-only):

| File (project root) | Bytes | Landed | Audio |
|---|---:|---|---|
| `the_world_fell_silent.flac` | 21,586,724 | 2026-12-10 16:39:48 | FLAC, 48,000 Hz, stereo, 24-bit, 8,398,800 samples = **175.0 s (2:55)** |
| `the_world_fell_silent_loop.flac` | 20,451,749 | 2026-12-10 16:39:48 | FLAC, 48,000 Hz, stereo, 24-bit, 7,372,777 samples = **153.6 s (2:34)** |
| `the_world_fell_silent.flac.uid` | 20 | 16:39:48 | `uid://di4h60k8t50dw` |
| `the_world_fell_silent_loop.flac.uid` | 20 | 16:39:49 | `uid://b371exmra6bvd` |

- No `world` / `silent` / `fell` / `silence` add-on in project `addons/`, none in old
  `Documents\NOMADZ-0\addons` (name list checked; closest is a folder literally named `WORLD`),
  and no matching top-level names in `Downloads` or `Desktop`.
- **Not wired in yet:** 0 references to "silent" in the project's own `.tscn/.gd/.godot/.tres/.cfg/.md`
  (skipping `.godot/`, `addons/`, asset dumps), 0 lines in `BLACK-BOX.log`, and no
  `AudioStream` node in any own scene/script checked. No `[audio]` section in `project.godot`.
  Main scene is `res://skeleton.tscn`.
- **Why it won't just play:** no `.import` file and no match in `.godot/imported/` — the editor
  assigned a `.uid` only. That is the on-disk proof this project has no working FLAC importer
  (Godot's native music route is Ogg Vorbis / WAV / MP3; FLAC needs a third-party extension).
  Do not add a FLAC plug-in for one track — convert a copy, keep the FLAC masters.

## Direct it — exact order for whoever owns the audio/scene lane

No scene was edited in this lane (other agents are working in the live editor).

1. Keep both `.flac` files untouched as masters. Make Ogg Vorbis runtime copies
   (if `ffmpeg` is on the PC; otherwise convert copies on the VM and copy the `.ogg` back):
   ```
   ffmpeg -i the_world_fell_silent.flac -c:a libvorbis -q:a 6 audio/music/the_world_fell_silent.ogg
   ffmpeg -i the_world_fell_silent_loop.flac -c:a libvorbis -q:a 6 audio/music/the_world_fell_silent_loop.ogg
   ```
2. Let the open editor import them; verify `.ogg.import` files appear before claiming import.
   On `the_world_fell_silent_loop.ogg` set **Loop = on** in the Import dock / stream, then Reimport.
   Leave the full 2:55 cut non-looping (title/intro use); the 2:34 loop cut is the in-world bed.
3. One player only, so scenes don't stack music: an `AudioStreamPlayer` (non-positional,
   not 3D) named `WorldFellSilent`, stream = the loop `.ogg`, in the main-scene/autoload
   music spot the scene lane picks — not copied into every scene. Start at about -6 dB,
   autoplay only after a listen check at Brett's volume.
4. Deaf-friendly: when it starts, show a short on-screen caption/credit
   (e.g. `[music: The World Fell Silent]`) rather than sound-only signalling.
5. Proof gate: run the project, hear it loop past 2:34 or log player `playing=true` +
   playback position, and read the scene back showing the stream path. A file in the
   root is not proof it plays.

Next tap if Brett wants it live now: none from him — the audio/scene lane does steps 1–5.
His only call is where it plays (title, Norfolk world bed, or underground) and how loud.

## Add-ons present (project.godot, read-only) — 23 enabled

Enabled in `[editor_plugins]`: PathMesh3D, asset_placer, assets2godot, beehave, blendkit,
bounded_buoyancy, console, csg_blockout, csg_terrain, fightvania, gdlibrary,
gdllm-godot-agentic-harness, goblend, godot-mcp, godot-sqlite, godot_3d_cursor,
local_assets, markdownlabel, sketchfab, swallowtail, synapse, terrain_3d, vertex_studio.

| Folder mtime | Addon | plugin.cfg name / version | Enabled |
|---|---|---|---|
| 2026-12-10 16:16 | godot-vlc | no plugin.cfg; `godot_vlc.gdextension` | GDExtension, not in plugin list |
| 15:51 | local_assets | local_assets 2.0.0 | yes |
| 15:41 | PathMesh3D | PathMesh3D 1.7.0 (+gdextension) | yes |
| 15:32 | bounded_buoyancy | Bounded Buoyancy 2.8.0 | yes |
| 15:31 | bounded_buoyancy_native | no plugin.cfg; gdextension | GDExtension |
| 15:25 | godot-sqlite | Godot SQLite 4.9 (+gdextension) | yes |
| 15:24 | vertex_studio | Vertex Studio 1.1.1-b66 | yes |
| 15:23 | asset_placer | Godot Asset Placer 1.7.2 | yes |
| 15:22 | markdownlabel | MarkdownLabel 1.4.0 | yes |
| 15:21 | gdllm-godot-agentic-harness | GDLLM 1.7.1 | yes |
| 15:20 | godot-mcp | Godot MCP Bridge 1.0.0 | yes |
| 15:01 | fightvania | fightvaina_auto_loads 0.5 | yes |
| 15:01 | .godot_ai_update | no plugin.cfg | no |
| 14:57 | gdlibrary | GDLibrary 2.5.7 | yes |
| 14:56 | beehave | Beehave 2.9.3 | yes |
| 14:55 | console | Developer Console 1.6.0 | yes |
| 14:53 | synapse | Synapse 0.1.1-alpha | yes |
| 14:37 | terrain_3d | Terrain3D 1.1.0 (+gdextension) | yes |
| 14:37 | godot_ai | Godot AI 4.3.1 | **no (pulled out, leave off)** |
| 14:18 | godotty | no plugin.cfg; `godotty.gdextension.disabled` | disabled |
| 14:12 | sketchfab | Sketchfab 1.2.0 | yes |
| 14:05 | swallowtail | Swallowtail 1.2.0 | yes |
| 14:03 | csg_blockout | CSG_Blockout 3.1.0 | yes |
| 14:01 | csg_terrain | CSG Terrain 1.1.1 | yes |
| 14:00 | blendkit | Blendkit 0.7.2 | yes |
| 13:58 | assets2godot | Assets2Godot 0.11.0 | yes |
| 2026-12-09 22:22 | godot_3d_cursor | Godot 3D Cursor 2.4.1 | yes |
| 2026-12-09 22:21 | goblend | Goblend 2.2.1 | yes |

### Newest today, needing direction (not touched here)
- **godot-vlc (16:16, newest):** GDExtension only (`bin/`, `godot_vlc.gdextension`, `icons/`, `LICENSE`) —
  it will not show as a toggle in Plugins. Needs a stated job (video playback?) and a load test
  in the live editor before anyone depends on it. Not needed for "World Fell Silent" — native Ogg is simpler.
- **local_assets (15:51)** and **PathMesh3D (15:41):** enabled; need their asset-browser roots /
  first path test directed by their lanes.
- **bounded_buoyancy + native (15:31–15:32):** enabled + GDExtension; only matters when water/boats
  enter a scene — direct it then, not blind.
- **fightvania 0.5 (15:01):** enabled, name in cfg is `fightvaina_auto_loads` (sic); autoload-style
  plugin — check what it injects before building combat on it.

No plug-in was enabled/disabled, nothing downloaded or installed, no scene edited in this lane.

## Lane 5 (2026-12-10) — wired, silent until Ogg exists
Story canon (Brett): haunting drone signal. Norfolk now has one
`WorldFellSilent` AudioStreamPlayer (`scripts/world_fell_silent.gd`, -12 dB,
loop on, caption `[haunting drone signal: The World Fell Silent]`).
ffmpeg is NOT on the PC (PATH + C:\ffmpeg + WinGet links checked), nothing
installed, FLAC masters untouched. Exact conversion when ffmpeg is present:
```
mkdir audio\music
ffmpeg -i the_world_fell_silent_loop.flac -c:a libvorbis -q:a 6 audio/music/the_world_fell_silent_loop.ogg
```
Then let the editor import it; the node plays it automatically. Not heard yet.
