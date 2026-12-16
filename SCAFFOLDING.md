# SCAFFOLDING — New Game Project
One small piece working, save it, lock it in. Static core, procedural around it.
Manual: `MANUAL.md` · AI lanes: `AI-START-HERE.md` · Provenance: `CHERRY-PICK-MANIFEST.md` · History: `BLACK-BOX.log`

## Folder structure (read on disk Dec 10 2026)
- root — scenes Brett works in (`skeleton`, `norfolk_graybox`, `ai_test`, `ship`, `node_3d`, `main`), `project.godot`, docs, `opencode.json`
- `scripts/` — player_controller, norfolk_graybox, ai_test_npc, wander_action, SkyPresets, SignalJammerPylon
- `shaders/` — star_sky (nebula), ocean_water, OceanAbsorption, TriRenderCel, gl_compat_ecm_jammer_wave
- `scenes/` — pumped rigs (NorfolkJammerPylonRig)
- `ai/` — LLMClient.gd (not autoloaded yet)
- `assets/norfolk/`, `assets/characters/` — heightmap and character pieces
- `addons/` — GDLLM, Swallowtail, Godot MCP Bridge, Synapse, Beehave, Terrain3D, Developer Console, Godot SQLite, GDLibrary, etc. One at a time, never bulk.
- `bk_assets/`, `demo/`, `libraries/`, `script_templates/`, `.godot/` (cache — never hand-edit, never sync)

## Rules that hold the frame
- FILTER FIRST (Brett, Dec 10): filter before any data goes in — clean, no garbage, only what the game logic needs. Own-engine direction; we build what we need.
- Copy, never move. Source untouched. Hash/size verify, dependencies and manifest entry included. Nothing chopped up or missing.
- One bridge edits a scene at a time. No second Godot on this project while the editor is open.
- MIT/CC/permissive inside the binary; GPL/AGPL/LGPL standalone only.
- Proof now: read-back / screenshot / play. Validation alone is not playable proof.
- No bulk dumps from NOMADZ-0, GitHub, Drive or Blender. Cherry-pick one piece, validate, log it in BLACK-BOX.log.
- Blender scenes untouched — the Blender client hangs (Dec 10); use rigged GLB already in NOMADZ-0.
- Dark themes. Captions/transcripts on video. Nothing public/pushed/paid without Brett's per-item go.

## Database and backend — free, no service needed
- SQLite is FREE and embedded: one file in the project, no server, no account, no bill. Godot SQLite 4.9 is already in and enabled.
- Omega memory pipes in later as a small, compressed, filtered, READ-ONLY slice (index + lore/game logic only) — never the raw 2.15 GB DB, never MASTER without Brett's yes.
- No backend game service is needed for this game. Single player + LAN run entirely on Brett's machines.
- "Game services / game server hosting" addons are for internet multiplayer, accounts, leaderboards — optional, often paid or free-tier with limits. Not installed, not needed now.
- LAN later, old-school Doom style (Brett, Dec 10): Godot's built-in multiplayer over his own network / nodes, free, no outside hosting. Build it when the world and player are solid, not before.

## World frame
GIS/LiDAR Norfolk (Bayview in; Ocean View, Naval Station, OSM buildings still in source), 3D ocean / deep ocean (no 2D liquids), subterranean layer, Chesapeake Bay impact crater, procedural nebula sky. Terrain real meters, height x5. Graybox first, paint in game; textured is still the end goal.
Characters: coat guy + Sol spacesuit version from rigged NOMADZ-0 stock; character swap wanted, not built yet in this project.
