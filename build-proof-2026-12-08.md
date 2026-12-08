# NOMADZ-0 Build Proof — 2026-12-08

Run by SPIFF on the VM copy, per Brett's order (Dec 8, ~07:58 EST):
"set this motherfucker up to build, my damn game the right way" +
"figure out how we build this motherfucker while we're in the motherfucker."

- **Copy under test:** `~/workspace/nomadz-0/blitz-2026-11-23/canon-worktree` (VM)
- **Branch / HEAD at test time:** `daily/2026-12-07-nomad-fall-respawn` @ `5d9c6d3`
- **Scope:** headless build verification ONLY. No export, no APK/EXE shipped
  (Brett's word required for that), no merge into Cosmic-key, PC project untouched.

## Toolchain

- No Godot binary existed on the VM. Downloaded the official free build
  **Godot 4.7.2-stable (linux x86_64)** from godotengine/godot GitHub releases
  into `~/workspace/tools/` and verified: `4.7.2.stable.official.ed1daf0bf`.
- Version match: `project.godot` declares `config/features=("4.7", "Mobile")` —
  4.7.2 is the project's own declared engine line. (PC editor is 4.8-rc1;
  see "Still needs the PC editor" below.)

## Import

`godot --headless --import --path .` → **exit 0**

- SCRIPT ERROR: **0**
- ERROR: **0**
- WARNING: **15**, all one class — Kenney `.glb` files (suburban/industrial
  buildings, trees, tank) carry an invalid external-resource UID for their
  colormap texture; engine falls back to the text path
  `Textures/colormap.png` and the resources resolve. Cosmetic, not blocking.
- The Rust GDExtension loaded during import: `Initialize godot-rust
  (API v4.7.stable.official, runtime v4.7.2.stable.official)`.
- Editor-side notes from the import log: the enabled `nomadz_control` editor
  plugin opened a listener on `0.0.0.0:8931` during editor import, and the
  Android export support probed adb (`tcp:5037` refused) — neither is a
  project error.
- Import generated 7 metadata files the checkout was missing (now committed):
  `.uid` files for the four `test/check_*.gd` scripts and `.import` files for
  `scene/rim_heightmap_128.png` and two gdUnit4 report-template logos.

## Boot test (main scene, as the game launches it)

`godot --headless --path . --quit-after 600` → **exit 0, SCRIPT ERROR: 0, ERROR: 0**

- World came up: `NOMADZ_WORLD ... seed=1337` (sky/ground/fog palette printed).
- CivNPC self-check passed: `CIV_NPC_CHECK spawned=10 expected=10`.
- Rust core generated rim chunks live (mesh + collision per chunk).

## Autotests (project's own conventions)

SceneTree checks (`godot --headless --path . -s test/<name>.gd`):

| Test | Result |
|---|---|
| `test/check_fall_respawn.gd` | **PASS** (exit 0, 0 script errors) |
| `test/check_nomad_fall_respawn.gd` | **PASS** (exit 0, 0 script errors) |
| `test/check_playercharacter_restore.gd` | **PASS** (exit 0, 0 script errors) |
| `test/check_tag_off_bindings.gd` | **PASS** (exit 0, 0 script errors) |

GdUnit4 suites (run via `addons/gdUnit4/bin/GdUnitCmdTool.gd`, reports to /tmp):

| Suite | Result |
|---|---|
| `test/test_uridium_flip.gd` | **PASS** — 5/5 test cases, 0 errors, 0 failures |
| `test/test_chunk_collision.gd` (NOMADZ_RUST_CORE=1) | **PASS** — `CHUNKCOL_RESULT PASS`: 1 body/1 shape per chunk, destroy removed exactly 1 block (205→204) and rebuilt collision faces (514→506) |
| `test/test_chunk_benchmark.gd` | **PASS** — `GDUNIT_BENCH_RESULT PASS`: 16 chunks, 3,156 blocks/pass, ~1.5 ms/chunk, deterministic signatures across 3 passes. Note: the suite's grand-summary line labels the path "per-block" while its per-chunk lines ran `path=rust` — a labeling quirk in the suite's own output, recorded as printed. |

Not run (diagnostic tools, not pass/fail tests): `test/inspect_*.gd`,
`test/swap_diag.*`, and the render probes `test/sol_render_probe.*` /
`test/model_swap_render_probe.*` — those need a display/GPU render pass and
belong to the PC editor session.

**Tally: every shipped pass/fail test passes. 7/7.**

## The project from inside (as loaded, not as filed)

Inspector: a SceneTree script loaded the main scene exactly as the game
does, let it run 10 frames, and dumped the live tree.

### Scene inventory

45 `.tscn` total: **29 project scenes** + 16 gdUnit4 framework internals.

- `scene/` (22): `nomadz_3d.tscn` (**main scene**), `sketchpad.tscn`,
  `hq_hub.tscn`, `hq_stub.tscn`, `hq_return_test.tscn`, `civ_npc_setup.tscn`,
  `civ_npc_test.tscn`, `world_seed.tscn`, `uridium_flip_test.tscn`,
  greyboxes `bayview_greybox`, `naval_station_greybox`, `ocean_view_greybox`,
  world scenes `ancient_civilization_3d`, `arcade_island_3d`,
  `cyber_jungle_3d`, `deep_ocean_3d`, `deep_space_3d`,
  `history_timeline_3d`, `low_orbit_3d`, `ocean_3d`,
  `sim/nomadz_sim.tscn`, `sim/sketchfab_proof_2026-11-30.tscn`
- `prototypes/` (2): `liminal_street_2005.tscn`, `playground_hub_test.tscn`
- `shaders/ascii_city/` (2): `ascii_city_test.tscn`, `ascii_mask_test.tscn`
- `test/` (3): `model_swap_render_probe.tscn`, `sol_render_probe.tscn`,
  `swap_diag.tscn`

### Main scene tree — `scene/nomadz_3d.tscn`, 255 nodes as loaded

Root `Nomadz3D` (Node3D, `scene/world.gd`). Top levels:

- `Sun` (DirectionalLight3D), `Ground` (StaticBody3D + mesh + shape),
  `WorldEnvironment`
- Kenney greybox street: 8 suburban houses (`KenneyHouseWest1–4`,
  `KenneyHouseEast1–4`), 4 industrial buildings, 2 tanks, 6 trees — every
  building also has a matching `StaticBody3D` collider node
- `OuterRim` (Node3D, `scene/terrain.gd`) — procedural voxel rim terrain
- `TagOffSwap` (Node, `scene/tag_off_swap.gd`)
- `Player` (CharacterBody3D, `scene/player_3d.gd`) — see below
- 16 Nomad bodies (CharacterBody3D, `scene/nomad_3d.gd`): Commander_Spiff,
  Merlin, Rook, Sol, Fritz, Jonah, Node, Riahn_Araña, Chem, Benson_Bytze,
  Proxy, Nora, Eli_Bytze, Kaela, Zerah, Xurator
- `CivNPCSpawner` (Node, `scene/civ_npc_spawner.gd`) → `CivNPCs` holding
  CivNPC-0…9 (Node3D, `scene/civ_npc.gd`)

`Player` subtree: `Model` (Sketchfab model + AnimationPlayer), `Hitbox`
(CollisionShape3D), `CameraHolder/Camera3D`, `StateMachine`
(PlayerCharacter addon) with Idle/Walk/Run/Jump/Inair/Fly states visible in
the top 3 levels (Crouch/Dash/Slide/Wallrun state classes are registered
globally), plus 6 RayCast3D checks (Floor, WallrunFloor, SlideFloor, LeftWall,
RightWall, Ceiling).

### What's wired right now

- **Autoloads: 3/3 load clean at boot, 0 errors** — `HQBus`
  (`scene/hq_bus.gd`), `OllamaClient` (`scene/ollama_client.gd`),
  `WorldServer` (`scripts/world_server.gd`). Honest caveat: OllamaClient
  *loads*; no Ollama server runs on this VM, so its calls have nothing to
  talk to here. Loads ≠ connected.
- **Player controller: PRESENT and complete** — `scene/player_3d.gd` on a
  CharacterBody3D driving the PlayerCharacter addon's state machine.
- **Cogito: ABSENT in this worktree.** Zero Cogito references in any `.gd`,
  `.tscn`, or config file; no Cogito addon folder. This copy's interaction
  stack is the PlayerCharacter state machine, not Cogito. (The PC canon
  project carries Cogito — the two copies have diverged here; see below.)
- **Procedural core: LIVE** — `addons/nomadz_procedural_core` (godot-rust
  GDExtension) initializes and generates chunk meshes + collision at boot
  and under test.
- **Input:** `sol_*` action set in project.godot — WASD + joypad axes,
  jump/run/crouch/slide/dash/fly/shoot/flip/hoverboard/bicycle.
- **Addons present:** `PlayerCharacter`, `gdUnit4`, `nomadz_control`
  (editor plugin, enabled), `nomadz_procedural_core` (GDExtension).

### How this build hangs together

`project.godot` (Godot 4.7, Mobile renderer) → `run/main_scene` =
`scene/nomadz_3d.tscn` → root `scene/world.gd` builds the world from
`world_config` (seed 1337): a Kenney greybox street with colliders for
standing/walking, `scene/terrain.gd` grows the procedural voxel rim around
it through the Rust core, the PlayerCharacter-driven `Player` spawns in
with camera + state machine, 16 named Nomad bodies and 10 spawned CivNPCs
populate it, and the three autoloads (HQBus / OllamaClient / WorldServer)
sit underneath as the game's service layer.

## Error classification (all runs combined)

| Class | Count | Detail |
|---|---|---|
| Script errors | **0** | across import, boot, inspector, all 7 tests |
| GDExtension failures | **0** | godot-rust core loaded and worked everywhere |
| Missing resources | **0** | — |
| Warnings — Kenney glb invalid UID → text-path fallback | 15 (import) + repeats at scene load | resources resolve; cosmetic |
| Warnings — `rim_heightmap_128.png` loaded as image file | 1 | would matter at export time, not at run time |

## Verdict

On this VM copy, with the project's own engine version: **the project
imports clean, boots its main scene clean, and passes every shipped
autotest.** That is build *verification* — it is not a shipped build, and
it is not a play pass. No binary was exported.

## Still needs the PC editor (when Anchor comes back)

1. **In-scene development** — the actual "develop in scene in game" work:
   scene editing, visual checks, play pass in the editor (Brett opens it
   and plays it — the only final proof, per the build skill).
2. **Version split** — PC editor is Godot 4.8-rc1; this project declares
   4.7 and was verified on 4.7.2. Pick one engine line for canon.
3. **Cogito divergence** — the PC canon project carries the Cogito stack;
   this worktree has none. Which interaction stack is canon is Brett's
   call before any merge of the two copies.
4. **Export** — `export_presets.cfg` has one Android preset
   (`../nomadz-0-3d-debug.apk`, arm64). No export was run; the
   rim_heightmap image-load warning should be fixed before one is.
5. **Ollama lane** — OllamaClient has no server to reach from the VM;
   the S23/PC Ollama lane is a separate, already-known item.
