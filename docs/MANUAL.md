# MANUAL — New Game Project
Brett's clean project, cherry-picked from NOMADZ-0. NOMADZ with a Z.
AI lanes, ports, fallback ladder and backup detail: see `AI-START-HERE.md` (not repeated here).
What came from where: `CHERRY-PICK-MANIFEST.md`. Structure/rules: `SCAFFOLDING.md`. History: `BLACK-BOX.log`. Art tools: `ART-PIPELINE.md`.

## Open it
Godot 4.8-rc1 official:
`"C:\Users\NewUser\Desktop\Godot-4.8\Godot_v4.8-rc1_win64.exe\Godot_v4.8-rc1_win64.exe" --path "C:/Users/NewUser/Documents/New Game Project" --editor`
Project folder: `C:\Users\NewUser\Documents\New Game Project`
Main scene (verified in project.godot): `skeleton.tscn`
Never run a second Godot on this same project while the editor is open.

## Run it
- F5 = main scene (`skeleton.tscn`)
- F6 = the scene currently open (use this for Norfolk / AI test)
- `~` in game = Developer Console; `ai_state` prints the test NPC state
Honest state, Dec 10 2026: scenes below are validated and Norfolk is screenshot-visible in the editor. Runtime collision / player spawn / F6 play are NOT yet play-tested. Validation is not play proof.

## Scenes
- `skeleton.tscn` — main. Dark environment, sun, ground+collision, ship placeholder, StaticAssets / Procedural / PlayerSpawn, capsule player + controller + spring camera.
- `norfolk_graybox.tscn` — Bayview from Brett's own USGS heightmap (2,710 x 2,396 m real meters, height exaggerated x5 so flat Norfolk reads), editor-visible terrain (@tool), green land / sand shore / dark bay floor, 3D ocean plane at sea level (`ocean_water.gdshader`), nebula sky (`star_sky.gdshader`), player. Character skin work was live Dec 10 afternoon — check BLACK-BOX.log for the latest entry before trusting a skin claim.
- `ai_test.tscn` — one capsule NPC. Synapse decides Idle/Wander, Beehave does the moving. Never both drive one body.
- `ship.tscn`, `node_3d.tscn`, `main.tscn` — Brett's small scenes, leave them his.
- `scenes/NorfolkJammerPylonRig.tscn` — pumped from his GitHub Dec 10, validated, not wired into Norfolk yet.

## Controls (player_controller.gd, 15 actions saved)
Switch Pro first: left stick/D-pad move, right stick camera, B double-jump, ZR/L3 sprint, R/A dash, Y crouch, X fly.
Keyboard fallback: WASD, Space, Shift, E, F.
Not yet tested with the real Switch Pro.

## AI in here (detail in AI-START-HERE.md)
1. GDLLM in-editor dock -> local Ollama `qwen2.5-coder:3b`, no key, no quota. New sessions start edits OFF / delete OFF.
2. Swallowtail 9080 — primary hands outside the editor.
3. Godot MCP Bridge 6510 — plugin up, npm client side not verified.
4. OpenCode + local Ollama — Desktop `AI GODOT.bat`.
5. Headless — editor CLOSED only.
One bridge edits a scene at a time. `ai/LLMClient.gd` is in the project but NOT autoloaded; its default model name needs changing to qwen2.5-coder:3b when wired.

## If it breaks / recovery
1. Don't save blind. Read the editor log / last BLACK-BOX.log entry.
2. Editor frozen but PC alive: check load first — Dec 10 the choke was broken Google Drive desktop (GoogleDriveFS, 1.9 GB) plus Godot pegging one core with ~20 plugins, not dead hardware. Killing GoogleDriveFS freed it; Godot was never killed.
3. Scene looks empty: check a scene is actually open, and terrain is @tool editor-visible. Camera a mile back makes a 1.8 m player invisible on 2.7 km terrain — move in close before calling it broken.
4. Addons: enable one at a time, save after each. Old NOMADZ-0 choked on 122 addons / 16 native extensions / LimboAI twice — do not rebuild that here.
5. Backups: `C:\Users\NewUser\Documents\New Game Project-backups\` (Dec 10 15:24 zip predates player/water). Scene `.bak-20261210-*` files sit beside scenes. Restore over a COPY, never over the live project while Godot is open.
6. Blender client hangs (Brett, Dec 10): leave Blender scenes untouched; rigged stuff comes from NOMADZ-0 / GLB, not through a hanging client.
