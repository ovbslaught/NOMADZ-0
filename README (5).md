# SolOS v1 — the embodiment sandbox

Sol's world. A rocky desert under his sun. Two dudes walk around in it.
Never finished, always alive — that's the OS.

## What's in the box

- **DesertWorld** — procedural rocky desert (noise terrain, 60 rocks, purple dusk sky,
  a visible sun disc on the horizon). Built at runtime, no Blender, no imports.
- **Sol** — your dude. Third-person controller: WASD + mouse, Shift sprints,
  Space jumps. Blue capsule = placeholder. Swap in the Cooper model when downloaded.
- **Spiff** — my dude. Wanders on his own, walks up and talks when you get close.
  Orange capsule = placeholder. Swap in the pixel sprite when ready.
- **ChatConsole** — in-world chat (bottom of screen). Talks to Ollama at
  `localhost:11434` if it's running, falls back to canned lines if not.
- **BashBridge** — the world can run PC shell commands, but ONLY from an allowlist
  (git, ls, echo, python, ollama...). No shell injection, disabled in exports.

## To run (PC)

1. Godot 4.8. Open this folder as a project.
2. (Recommended) `ollama pull llama3.2:1b` and `ollama serve` — gives Spiff a real brain.
3. Press Play. WASD + mouse. Walk up to Spiff. Type in the console.
4. Plugins to add in-engine (Project > Plugins): Sketchfab importer (pull models
   straight in, skip Blender), godot-mcp (AI drives the editor).

## Swap points (yours)

- `desert_builder.gd` → `_spawn_sol()`: replace capsule with Cooper.
- `desert_builder.gd` → `_spawn_spiff()`: replace capsule with SPIFF Sprite3D.
- `chat_console.gd` → `ollama_model`: point at whatever Llama you run.
- `bash_bridge.gd` → `ALLOWLIST`: extend only with binaries you trust.

## Rebuild

One command: `./rebuild.sh` — zips this folder to Drive under WORMHOLE-PRIME/SolOS/.
Rebuildable or it didn't happen.

## v4 — the hybrid agent rig (outside-in + inside-out)

Three editor plugins ship staged and enabled in project.godot. Open the
project in Godot 4.8 and both agent doors are live:

- **Godot MCP Core + Omni** (`addons/godot_ai`, `addons/godot_omni`, v5.0.39, MIT)
  — outside-in. An external AI client (Antigravity, Claude Code, Cursor)
  drives the editor over MCP: 1,820+ operations (nodes, scenes, scripts,
  tilemaps, shaders, screenshots, GDScript eval). Needs Python 3.11–3.14
  + uv on the machine; local by default, no tunnel unless you start one.
- **Golem-AI** (`addons/ai_assistant_plugin`, v1.5.4, MIT) — inside-out.
  An agent dock inside the editor: chat, tool-calling agent loop, scene/
  script/node tools. Pre-configured for local Ollama at
  localhost:11434 with `qwen2.5-coder:0.5b` (tiny, fits 8 GB RAM).
  Point it at a bigger model when the RAM lands.

Backup on backup: if the outside client can't reach the editor, the
inside agent still builds. If Ollama is down, the MCP door still takes
orders from outside. Either way, somebody is holding a wrench in-engine.

Security note: these are young community plugins (mid-2026) with broad
editor powers (file write, script eval, downloads). URL scan clean
(localhost + provider APIs + PyPI/GitHub only). Test on a scratch
project before trusting them with anything you care about.
