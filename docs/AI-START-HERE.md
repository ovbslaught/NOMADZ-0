# AI START HERE - New Game Project (Dec 10, 2026)
If cloud access is gone, this PC still has AI. Nothing here needs a paid key.

## Open the project
"C:\Users\NewUser\Desktop\Godot-4.8\Godot_v4.8-rc1_win64.exe\Godot_v4.8-rc1_win64.exe" --path "C:/Users/NewUser/Documents/New Game Project" --editor
Main scene: skeleton.tscn. AI test: ai_test.tscn (open it, F6 runs that scene).

## Lane 1 - Swallowtail (LIVE, the editor server)
Editor WebSocket ws://127.0.0.1:9080, MCP HTTP http://127.0.0.1:9100/mcp
Check:  cd "C:\Users\NewUser\Documents\New Game Project"  then  swallowtail doctor --json
Version: swallowtail engine version
Zero peers between calls is normal - the CLI connects per command.

## Lane 2 - OpenCode + local Ollama (no quota, no key)
Desktop: double-click AI GODOT.bat  (opens OpenCode in this project)
Or: cd "C:\Users\NewUser\Documents\New Game Project"  then  opencode
Project opencode.json already points at Swallowtail + local Ollama.
Ollama: http://127.0.0.1:11434  models qwen2.5-coder:3b (default), qwen3:0.6b (tiny)
Check: ollama list     If down: ollama serve

## Lane 3 - Godot AI plugin 4.3.1 (one tap owed)
uv IS installed: C:\Users\NewUser\.local\bin\uv.exe (0.11.20), on user PATH.
Server package godot-ai 4.3.1 already downloaded/cached and answers --version.
The dock saying "uv not found" is a stale cache in the running editor.
TAP: in the Godot AI dock hit Refresh / reload plugin, pick OpenCode, press Configure.
Its v4 ports in editor settings are HTTP 8001 / WS 8002 (9080 stays Swallowtail).
Old global OpenCode godot-ai entry says 4.5.0 - Configure rewrites it to match 4.3.1.
Do not hand-edit that entry.

## Colab / Kaggle (boost, NOT editor control)
Heavy inference only, and only while their notebook is actually running.
They cannot drive this editor. Local lanes above always work first.
Not claimed live on Dec 10 - start the notebook, then point a tool at it.

## Addons in here
Swallowtail = editor control server. Godot AI = MCP bridge dock.
Synapse 0.1.1-alpha = graph state machine (not the AI Synapse). Beehave 2.9.3 = NPC behavior trees.
Rule that works: Synapse decides the state, Beehave does the moving. Never both drive one body.
Developer Console 1.6.0 = press ~ in game; command ai_state prints the test NPC state.
Terrain3D 1.1.0 = terrain. GDLibrary present, not enabled.

## If it crashes
Reopen project, skeleton.tscn is saved on disk. Enable addons one at a time, save after each.
Never run a second Godot on this same project while the editor is open.
UPDATE 2026-12-10 15:19: Godot AI pulled out by Brett - not in enabled plugins, no _mcp_game_helper autoload, files kept on disk. AI lane = Swallowtail 9080 + OpenCode + local Ollama. 

## FALLBACK LADDER (verified 2026-12-10 ~15:23, Godot AI OUT)
One primary hands at a time. Do not let two bridges edit the same scene at once.

1. GDLLM in-editor 1.7.1 (MIT) - ENABLED, dock in editor. Ollama-native: kind ollama, /api/chat, /api/tags. Also OpenAI-compatible /v1 if ever needed.
   Already configured in editor settings: Ollama (Local) http://127.0.0.1:11434, enabled, no key.
   ONE TAP OWED: chat model still says qwen2.5-coder:0.5b and that model is NOT on this PC. In the GDLLM dock model picker choose Ollama (Local) -> qwen2.5-coder:3b. Tiny backup: qwen3:0.6b. Do not hand-edit editor_settings while Godot is open - it overwrites.
   Note: other source rows are also enabled in settings (phone Ollama, vLLM localhost:8000). If GDLLM sweeps slow, turn those rows off in Connections, keep Ollama (Local).
   New sessions start with edits OFF and delete OFF by default - flip edits on in the dock when you want it to change files.

2. Swallowtail 1.2.0 - PRIMARY hands outside. ws 127.0.0.1:9080, MCP http://127.0.0.1:9100/mcp. Doctor ok=true 2026-12-10.
   Read a scene as compact JSON without switching tabs:
   swallowtail --format json scene validate --path res://norfolk_graybox.tscn
   swallowtail --format json scene content --path res://norfolk_graybox.tscn
   Proof: {"scene_path":"res://norfolk_graybox.tscn","valid":true,"issue_count":0,"size":997,"nodes":["NorfolkGraybox","WorldEnvironment","Sun","Camera3D","BayviewTerrain"]}

3. Godot MCP Bridge 1.0.0 (letsagents, addons/godot-mcp) - ENABLED, listening 127.0.0.1:6510, McpRuntime autoload.
   No port clash with Swallowtail 9080/9100. It needs the @letsagents/godot-mcp npm package as its MCP server - plugin side is up, npm client side NOT verified. Runtime feedback lane (errors, scene tree, screenshots), not the primary editor.

4. OpenCode + local Ollama - Desktop AI GODOT.bat. Ollama 127.0.0.1:11434 live: qwen2.5-coder:3b, qwen3:0.6b. No key, no quota.

5. Headless, editor CLOSED only - never a second Godot on this project while the editor is open.
   swallowtail check / import / test, or the Godot exe with --headless --path this project.

## Backup
Small snapshot (scenes, scripts, shaders, Norfolk heightmap, config, docs - no addons, no GB):
C:\Users\NewUser\Documents\New Game Project-backups\
Restore = unzip over a copy, never over the live project while Godot is open.

## FILTER RULE (Brett 2026-12-10)
Filter before any data goes in: clean, no garbage, game logic only. Own-engine direction. Omega/SQLite: small read-only filtered slice later, never raw DB dump. 3D ocean/deep ocean, no 2D liquids.
GDLLM model set in-engine 2026-12-10: ollama-local::qwen2.5-coder:3b (chat+tasks). Norfolk: player+trimesh collision+ocean_water.gdshader sea level, valid.

## Later (Brett, 2026-12-10)
- Old-school Doom-style LAN play later, own nodes host it free. Not now.
- Coat guy = cyberpunk player; Sol = space suit (space_survivor). Character swap still owed.

## CORRECTION Sol suit (2026-12-10, Brett live)
- space_survivor = space chick, WRONG. Removed from Norfolk scene.
- Wanted: Iron Man body, helmet OFF, Cope/Sol head on. PRIVATE BUILD ONLY. De-IP repaint/reskin before anything ships — never ship as Iron Man.
- Honest file state: NOMADZ-0 assets/PLAYER-1/models/bleeding_edge/iron_man.obj 1,240,135 B, unrigged, 3 material groups only, helmet NOT a separate mesh, no head bone. Cope_Head.glb in library is byte-identical to Ironman_Chassis.glb (SHA256 34c1ce30...) — mislabel, not a head. PC Cope.obj missing (only .mtl/.import).
- Real head source: VM cooper_1_vgg5.glb, MAT_CHAR_Cooper_Head mesh separate, unrigged.
- So head swap = Blender mesh surgery + rig, not an editor hide/attach. Not faked.
- Rust/Lua/C: black box direct later, no addons dump now.
