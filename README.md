# NOMADZ-0 3D — assembled scene (standalone, Godot 4.7.2)

Standalone minimal project. The real NOMADZ-0 project was never touched,
and no 2D slice file is in this project or its APK.

## Scene — SIMPLIFIED (Nov 2, 2026)

`scene/nomadz_3d.tscn` — one Node3D world, main scene. No new scenes.
Controller: `scene/player_3d.gd` (CharacterBody3D, PlayerCharacter v2 adapter).
Simple city only: Kenney suburban + industrial GLBs, plain-color ground
and plain-color WorldEnvironment sky. Military Post, Spiral City, VACANT /
CLOSED signs, Tantalus prop, and the extremely_fast_atmosphere shader
were REMOVED from the scene (and their asset folders deleted here).
Change colors in `scene/world_config.tres`: sky_color, ground_color,
fog_color, fog_enabled — applied by `scene/world.gd`. No fancy sky system.
Procedural outer rim: `scene/terrain.gd` — seeded (world_seed 1337),
chunked 15 m / 1.5 m voxel blocks, generating around the player outside
the city rectangle, unloading beyond 2 chunks. Destructible: each block
is a StaticBody3D removed on arm-cannon hit (controller button 7 / key E).

## Character — PREDONE RIGGED ANIMATED, NOT REST POSE

- `assets/character/astronaut/astronaut.fbx` — Brett's playground
  Mixamo astronaut (`nomadz-0/playground/third_person/models/astronaut/`,
  hero_astronaut.tscn wiring). 56 bones, no clips in the base file itself.
- Clips merged at runtime by `player_3d.gd` from the three animation FBXs:
  Idle (13.93 s), Walk (1.9 s), Run (0.83 s) — all originally named
  "Take 001", renamed on merge; only tracks naming a bone that exists
  in the 56-bone rig are kept. No jump clip exists in this set, so
  Jump/Inair reuse Walk — stated, not hidden.
- License for the astronaut FBXs: UNCONFIRMED — no license file sits
  alongside the source FBXs. Not claimed as CC-BY or anything else.
- Cooper (`assets/character/cooper/cooper_1_vgg5.glb`, Sketchfab
  "Cooper" by Julien Honda, CC-BY-SA-4.0, copied from Brett's upload)
  was NOT fitted over this rig: it is a static mesh (0 skins, 0 clips,
  3 mesh parts under one parent, no limb nodes to skin to bones).
  Parenting it whole would be a rigid statue over the animated skeleton.
  It is kept in the project as the uploaded look, not used as the character.
- Quaternius Universal Animation Library: NOT used — no Quaternius files
  are on disk locally (only a mention in the playground's
  PLAYABLE_CHARACTER.md). It still needs a free Godot Asset Store
  download (CC0, no purchase); no CGTrader model was downloaded and no
  paid model was bought — money wall held.
  Cope_Head.glb + playground iron_man and the SpaceX Dragon suit glTF
  were not used in this build.
- Licensing note: the Copebuster assembly includes an Ironman_Chassis
  shell component (Marvel). This is Brett's own assembly as briefed;
  it is NOT a clean public base on that component alone. The Dragon
  suit (CC-BY-4.0, Diuis) remains the clean public character base.

## Environment — ASSEMBLED FROM EXISTING ASSETS, NOT PRIMITIVE BOXES

- `assets/military_post/Military_Post.glb` (5.6 MB, 55 nodes/meshes)
  from `~/workspace/nomadz-0/assets-library/models-player1/game-ready-military-base-asset-pack/source/Military_Post.zip`,
  instanced twice (second mirrored) as the street/post. Its textures are
  EMBEDDED in the GLB: Military_Post_Basecolor, Military_Post_Normal_Map,
  Military_Post_Metallic, plus an emissive "Light" material. Those are
  the real textures you see on the barriers, garages and fences.
  No license file was found in that zip — author not recorded in the
  zip, credit pending; do NOT present it as a verified public base
  until the author is confirmed.
- `assets/spiral_city/spiral_city_0.fbx` (4.3 MB) from
  `~/workspace/nomadz-0/assets-library/models-player1/spiral-city-alpha.zip`
  (inner `source/spiral_city_0.zip`), scaled 0.35 and placed at
  (-70, 0, -70) as a background skyline.
- Ground plane: 220x220 m, textured with Spiral City's real
  `ground_texture.png` (repeated 24x), with a BoxShape collision floor.
  `streets_texture.png` and `scifi_texture_day.jpeg` from the same pack
  are copied into the project but are NOT the ground material.
- Sky/shader: `addons/extremely_fast_atmosphere/atmosphere/atmosphere.tscn`
  — the real addon shader (atmosphere_fbcosentino.gdshader, dusk
  magenta/purple gradient) plus its WorldEnvironment, instanced as-is.
  No procedural-sky placeholder.
- Signs: two Label3D signs, "VACANT" and "CLOSED" (generic words, no
  brand names). One is partly visible in the render stills.
- Lighting: DirectionalLight3D (energy 1.0) + the atmosphere
  environment's ambient. Shadows off (mobile renderer).

## Add-ons — what was actually used, and what was not

USED:
- extremely_fast_atmosphere (above) — instanced, rendering.
- PlayerCharacter — COPIED into `addons/PlayerCharacter/` and used as
  the movement reference (walk ~5 m/s, run ~9 m/s, jump height ~2 m).
  Its own first-person state-machine script was NOT attached: it
  requires a first-person node tree ($Model MeshInstance3D, $StateMachine,
  $HUD, raycasts) and a mouse-captured camera, which does not fit a
  third-person follow character. Forcing it in would have broken the
  scene. Its camera script was likewise not used, for the same reason.

EVALUATED, NOT USED (named, not silently dropped):
- Map (MovementModifiers only: conveyor/gravity/jump-pad zones) — not a
  map/terrain system, nothing in it fits this one scene.
- OpenStylized3D (wave/grouped scatter editor plugin) — scatter tool,
  not needed for a fixed assembled street.
- asset_placer (editor placement tool) — editor-only, no runtime role.
- limboai, ldtk-importer, flight_navigation_3d — new systems, out of
  scope for one assembled scene.
- Drive addons (road-generator, procedural-generation, orchestrator,
  cesium_godot, etc., folders 1qHVNUUJ_mPAAaFNzrbJlnPVNAcuA7WDt /
  1vHlRQD220Le8b2Wep0sa48MFFJoMv1Vz) — read-only inventory only;
  nothing was copied from Drive in this build, because the local
  Military Post + Spiral City already filled the scene.

## Textures / materials / shaders actually applied

- Military Post embedded PBR set (basecolor + normal + metallic,
  roughness 0.5, emissive lights) — on every post mesh.
- Ground: `spiral_city/ground_texture.png` as a StandardMaterial3D
  albedo texture on the 220 m plane.
- Sol portrait texture embedded in sol_copebuster_v1.glb (head mesh).
- Sky: extremely_fast_atmosphere shader material (see above).

## FAILED LOADS — named, not hidden

- Spiral City `scifi_texture_day`: the FBX references the author's own
  path `Mac/Home/Desktop/scifi_texture_day.jpg`, which is not in the
  zip. Godot import warns "Image index '0' couldn't be loaded" and
  skips it. Result: the city renders WHITE/untextured. It is kept only
  as a distant skyline at 0.35 scale; it is NOT presented as textured.
  The copied `scifi_texture_day.jpeg` in the project does not repair
  it, because the FBX material points at the Mac path, not the copy.
- First camera attempt (SpringArm3D, arm runs -Z): put the camera in
  FRONT of the character, so the first render showed the world but not
  Sol. Replaced with an explicit follow Camera3D at (0, 0.4, 4.0)
  relative to the player pivot, FOV 60. The SpringArm node is gone
  from the scene; the follow offset is SpringArm-style in function
  (behind the character) but does not collide with buildings yet.
- First Xvfb capture at 3 s was the Godot splash screen only (game
  still loading). Final video was captured after a 4 s settle.

## Movement — what works (proven)

- CharacterBody3D, gravity 22, walk 5 m/s, run 9 m/s (right shoulder /
  Shift), jump velocity 8.5 (joypad South button / Space).
- Left stick moves, right stick turns the follow camera, keyboard is
  fallback only. Input actions are created in code if missing.
- Headless autotest (NOMADZ_AUTOTEST=1): `NOMADZ_3D_RESULT PASS` —
  moved 39 m, max height 2.3 (jump), was_air true, on_floor true at
  check. Floor detection works (unlike the phone SEQ-363 log's
  On Floor false, which lives in the phone project, not this one).
- Xvfb + Mesa render: 18 s video + stills show the actual 3D model
  standing/walking in the assembled environment from the follow
  camera, with lighting visible.

## What does NOT work yet — plainly

- NO animation clips: rest-pose only, no walk cycle, no limb motion.
- NO building collision: only the ground plane collides. The character
  can walk through post/city meshes. Building collision is not done.
- NO camera collision: the follow camera does not shorten behind
  walls (SpringArm was removed for the framing bug above).
- NO real-controller proof: this VM has no joypad device. Controller
  proof is Brett's APK playtest only.
- NO phone play pass yet: the APK below is built and verified, not
  played on a phone.
- Spiral City texture failure (above) and Military Post author
  unconfirmed (above).

## Proof files

- Video: `~/workspace/nomadz-0/builds/nomadz-0-3d-assembled-preview.mp4`
  (18 s, 1280x720, H.264)
- Stills: `~/workspace/nomadz-0/builds/assembled-still-8s.png`,
  `assembled-still-14s.png` (final camera), `assembled-still-6s.png`
  (first follow-camera framing)
- APK: `~/workspace/nomadz-0/builds/nomadz-0-3d-assembled/nomadz-0-3d-debug.apk`
  (43 MB, package com.nmadz.nomadz3d — distinct from the 2D slice's
  com.nmadz.nomadz0, so it installs alongside it)
- Project: `~/workspace/nomadz-0/builds/nomadz-0-3d-assembled/project/`

## v2 — wired the unused addons (Nov 2 2026, this build)

### WIRED IN (with source path and how it is used)

- **PlayerCharacter — DRIVES Sol now (derived, stated plainly).**
  Source: `~/workspace/nomadz-0/nomadz-0/addons/PlayerCharacter/`
  (already copied in `project/addons/PlayerCharacter/`).
  The original `player_character_script.gd` was NOT attached: it hard-requires
  a first-person tree ($Model MeshInstance3D, $HUD with ~20 unique-name
  labels, mouse-captured CameraObject). Sol's $Model is a GLB scene instance
  (Node3D), not a MeshInstance3D, and this is a third-person follow camera.
  What drives Sol instead: `scene/player_3d.gd` is a third-person adapter
  that declares every field the addon's state scripts read, and the scene
  runs the addon's VERBATIM, unedited state scripts — IdleState, WalkState,
  RunState, JumpState, InairState — plus its VERBATIM StateMachine script.
  State nodes are named IdleState/WalkState/etc. because the state machine
  keys states by node name and the states emit "WalkState"/"RunState" names
  (naming them Idle/Walk silently broke every transition — found and fixed
  in testing). CameraPivot was renamed CameraHolder because the states read
  movement through `cam_holder.global_basis`. Tuning: walk 5 / run 9 m/s
  (previous scene's feel, NOT the addon's 9/12 defaults), addon accel/decel,
  jump height 2.0 m / time-to-peak 0.4 s (jump velocity 10.0). Two adapter
  traps, documented in the script: `can_wallrun` is inverted in the addon
  (false = was wallrunning, so Jump called walljump at 8.0 m/s until set
  true), and `continious_run`/`priority_over_crouch` must be declared or
  RunState errors every frame. Excluded addon states (Crouch/Dash/Slide/
  Fly/Wallrun) are NOT in the scene; their transitions are no-ops, dash
  count is 0, WallrunState does not exist. The addon's first-person camera
  script and HUD script are NOT used; a one-line DebugLabel shows
  state/speed/floor instead.
- **Kenney City Kit suburban + industrial — the street/city (CC0, Kenney).**
  Source: `~/workspace/nomadz-0/nomadz-0/citykit/assets/example_assets/
  kenney_city-kit-suburban_20/` and `kenney_city-kit-industrial_1.0/`
  (`Models/GLB format/`). Copied to `project/assets/kenney/suburban/` and
  `project/assets/kenney/industrial/` (8 houses building-type-a..h, 4
  industrial building-a..d, detail-tank x2, tree-large/small x6 = 20
  instances). Kenney GLBs are ~2 m tiles that reference an EXTERNAL
  `Textures/colormap.png` — that texture file is copied alongside each kit
  (without it the buildings render white, the same failure as Spiral City).
  Scale: x7 for every Kenney piece (house ~9 m wide / ~6-9 m tall vs Sol
  ~1.95 m; trees ~5.4 m). Layout: houses at x=±12, z=-6/-22/-38/-54 facing
  the street; industrial at x=±24, z=-18/-40; tanks at x=±20; trees at
  x=±7.5. Each building/tank gets a StaticBody3D + BoxShape3D collider
  sized from the GLB's real POSITION bounds (x/z swapped for 90-degree
  rotations) — Kenney buildings now collide; this is a real fix over v1.
  License: CC0 per each kit's License.txt (credit to Kenney optional).
- **Tantalus pilot — background prop only, NOT a character.**
  Source: `~/workspace/nomadz-0/assets-library/models-assets/
  tantalus-pilot-rigged.zip` → `source/tantalus-pilot-rigged-02.glb`
  (28 MB, textures EMBEDDED, 1 animation clip, left in rest pose).
  Copied to `project/assets/props/`, placed at (3, 0, -14) in the street
  view. Renders dark under this lighting but is a recognizable pilot
  figure (see assembled-v2-still-5s.png). NO license file was in the zip —
  author unconfirmed, credit pending; prop only, NOT a public base.
  NOT swapped for Sol, NOT animated.
- **extremely_fast_atmosphere — still wired** (sky shader, as in v1).

### LAYOUT FIXES (found by the render, not by logs)

- Military Post is 53 x 37 m. In v1 it sat at (18, 0, -14), covering the
  whole east street and the spawn corridor; v2's street walk drove the
  camera inside its walls. Moved to (0, 0, -88) as the street-end landmark
  and (60, 0, -60) mirrored. Kept, twice, as briefed.
- Tantalus first landed inside east house 1's footprint; moved into the
  street view at (3, 0, -14).
- Spiral City moved from (-70, 0, -70) to (-200, 0, -200): at the old spot
  its untextured slabs loomed over the street; now it reads as a distant
  white skyline. It is STILL white/untextured (FBX points at the author's
  Mac Desktop path) — not presented as textured.
- VACANT sign moved to (0, 4.0, -16) over the street (it was inside a
  Kenney house). CLOSED unchanged.

### EVALUATED AND NOT WIRED (one line each — nothing silently dropped)

- Arts — font/crosshair art assets, no scene role.
- Control3D — editor 3D-control gizmo, editor-only.
- DragNDropNodes — editor drag-and-drop helper, editor-only.
- FreeControl — free-camera editor control, not a runtime follow camera.
- GitGodot — in-editor git UI, dev tool, no runtime role.
- Gizmo3DScript — custom gizmo scripting, editor-only.
- Gizmo3DSharp — C# gizmos, editor-only and C# is not used here.
- GodAgent — AI assistant hub; a new AI/chat system, not a scene fit.
- GodotGoogleSignIn — Google sign-in, accounts/network, no fit.
- LaserBeam Node — laser beam effect node; no combat in this scene, not forced in.
- MagicaVoxel_Importer_with_Extensions — voxel importer, no voxel assets here.
- Map — MovementModifiers zones only (conveyor/gravity/jump-pad); a gameplay
  modifier system, not needed for a street walk, not invented into one.
- OpenStylized3D — grouped scatter editor plugin; fixed street needs no scatter.
- SilverSurfer_Project — a whole project folder, not an addon; and Silver
  Surfer is Marvel-licensed, so not used at all.
- ai_autonomous_agent — AI agent hub; a new AI system, out of scope.
- asset_placer — editor placement tool, editor-only.
- curved_lines_2d — 2D line drawing, wrong dimension for a 3D scene.
- debug_draw_3d — native GDExtension debug drawing; rejected because the
  native lib's Android path is uncertain and a plain Label readout already
  covers state/speed with no native risk.
- fetchmyscript — not an addon at all; it holds a Deadpool/Wolverine rigged
  GLB (Marvel-licensed), not used.
- flight_navigation_3d — voxel flight-navigation editor plugin; no flight
  in this scene (per brief, not forced in).
- fuku — UI toolkit with backend controls; the scene needs only a debug
  label, no UI framework.
- func_godot — Quake-style .map importer; no .map assets in this scene.
- ghost_mesh_node — C# ghost-mesh effect node; C# is not used here.
- github_to_itch — GitHub-to-itch publishing tool, dev tool, no runtime
  role; GitHub touch is parked anyway.
- gmaps — Google Maps editor plugin; needs network/API, no fit for an
  offline assembled street.
- godot-git-plugin — git VCS plugin, dev tool, no runtime role.
- godot_3d_cursor — 3D cursor node for mouse use; this scene is
  controller-first, no fit.
- gpu_texture_painter — texture painting authoring tool, no runtime role.
- guide — input-mapping/remapping addon; input actions are already created
  in code and controller-first, replacing that with a new input system
  buys nothing here.
- itch-oauth — itch.io OAuth, accounts/network, no fit.
- json-atlas — JSON atlas-texture helper; no atlas assets in this scene.
- ldtk-importer — LDtk 2D level importer, wrong dimension (per brief,
  not forced in).
- limboai — AI behaviour trees; no NPC AI in this scene (per brief,
  not forced in).
- localization_sync — localization sync tool; single-language scene,
  nothing to sync.
- message_formatter.gd / openai_backend.gd — loose scripts (chat formatting
  + OpenAI backend); a chat/AI backend needs API keys and network, no fit.
- penetration_system — bullet penetration combat system; no combat here.
- playercharacter3d_template — script templates for authoring new
  characters (incl. first-person templates), not runtime code; the
  PlayerCharacter addon itself was used instead.
- py4godot — Python bindings/CPython runtime; a new runtime system, no
  Python logic in this scene.
- real_equation_solver — equation-solver plugin, math tool, no scene role.
- rios — motorcycle physics system (RayCast wheels, follow camera, touch
  controls); Sol is on foot, no vehicle in this scene.
- rust-gdextension — Rust GDExtension scaffold; no Rust code in this scene.
- rust_tools — Rust build tooling, dev tool, no Rust code here.
- wigglebone — jiggle-bone animation plugin; Sol has 0 clips and no jiggle
  bones set up, decoration on a rest-pose rig, not wired.

### PROPS EVALUATED AND NOT ADDED

- meka — only a `.glb.import` file exists in assets-library; the GLB
  itself is missing, so it cannot load. Named, skipped.
- alien_fish_animated.glb — loads, but a swimming alien fish has no place
  on a suburban street; not forced in.
- Iron Man / Spider-Man / Human Torch / Deadpool / Robin GLBs and zips —
  Marvel-licensed characters; NOT added as props or bases, per brief and
  per Brett's licensing ethic. (Sol/Copebuster itself contains an
  Ironman_Chassis shell component from Brett's own assembly — that
  pre-existing fact is unchanged and is still flagged: it is NOT a clean
  public base on that component alone; the Dragon suit remains the clean
  public character base.)
- Dragon suit (CC-BY-4.0, Diuis) — deliberately NOT added here: it is a
  character, and the brief forbids swapping Brett's character.

### PROOF (v2, new files — not the v1 render reused)

- Headless autotest (NOMADZ_AUTOTEST=1, final shipped scene):
  `NOMADZ_3D_RESULT PASS` — moved 33.2 m, max_height 2.7, floor_y 0.6,
  jump_gain 2.1 m (addon theory 2.0 m), was_air true, on_floor true,
  pc_state Idle at check, 0 script errors. Walk speed 5.0 logged in
  earlier runs; run speed 9.0 logged at t=10 (state=Run, speed=9.0).
- Xvfb + Mesa render: `~/workspace/nomadz-0/builds/
  nomadz-0-3d-assembled-v2-preview.mp4` (18 s, 1280x720) + stills
  `assembled-v2-still-4s.png`, `-5s.png` (Tantalus prop in the street,
  Sol bottom-center, Kenney houses both sides, distant white Spiral
  skyline), `-9s.png`, `-14s.png`, `-16s.png` (passing under VACANT).
  Sol is seen from behind in rest pose; the DebugLabel reads
  "PC: Walk speed 5.0 floor true".
- APK rebuilt: `~/workspace/nomadz-0/builds/nomadz-0-3d-assembled/
  nomadz-0-3d-debug.apk` (102.7 MB, was 44 MB — Tantalus 4K textures are
  most of the growth), package com.nmadz.nomadz3d, apksigner verify:
  v2 true, v3 true, 1 signer. Contents verified: nomadz_3d scene, Sol GLB,
  all 15 Kenney GLBs + both colormap.png files, Tantalus GLB + its
  textures, PlayerCharacter state scripts (compiled), atmosphere, Military
  Post. No 2D slice files (searched: slice, tilemap, dragon_suit,
  side-scroller terms — none). V1 APK backed up at
  `~/workspace/nomadz-0/builds/nomadz-0-3d-debug-v1.apk`.

### WHAT STILL DOES NOT WORK (plainly, v2)

- NO animation clips: Sol rest pose only, no walk cycle, no limb motion.
  Tantalus likewise rest pose (its 1 clip is not played).
- Building collision is PARTIAL: Kenney buildings/tanks collide (new).
  Military Post still has no collision (its 55 meshes ship none) — the
  player can walk through it. Spiral City has none either (distant).
  Trees have no colliders (walk-through foliage).
- NO camera collision: the follow camera does not shorten behind walls
  (SpringArm was removed in v1 for a framing bug and not re-added).
- NO real-controller proof: this VM has no joypad. Controller proof is
  Brett's APK playtest only. Keyboard fallback exists in code.
- Spiral City STILL white/untextured (Mac-path FBX texture failure,
  unchanged). Tantalus renders dark under this lighting (recognizable
  pilot figure, but dark — see 5s still).
- Sky renders as a dark dusk in the Mesa render (atmosphere shader state
  as-is); not investigated further in this pass.
- Tantalus and Military Post authors are unconfirmed (no license files
  in their zips) — props/environment only, not clean public bases.

## NOMAD AGENTS + SWIPITY SWAP (Nov 3, 2026 — canon scene only)

Animal Crossing-style living nomads in the Kenney city, with
player-swap. No APK/EXE/video built for this system; proof is the
headless autotest text output below.

### Agents and roster
- Roster file (single source of truth in-project):
  `scene/nomads_roster.json` — 15 agents from the Oct 16 roster:
  Commander Spiff, Merlin, Rook, Sol, Fritz, Jonah, Node,
  Riahn 'Araña', Chem, Benson Bytze, Proxy, Nora, Eli Bytze,
  Kaela, Zerah. Each entry carries name, role, faction, world,
  source (which Perplexity salvage index), a source_gap flag, and a
  note. Agent data/state ONLY — this file is NOT trained model
  weights, and must never be described as such.
- Agent store copy: `~/workspace/identities/father-brain/weights/
  nomads_roster.json` (byte copy of the in-project roster, same
  caveat: agent data/state, not weights).
- Roles/factions/worlds come from the Perplexity salvage indexes
  FIRST (P2 HERE BE MONSTERS, P3 PARALAX, P4 ECHO CHAMBER, P5 OMEGA,
  P6 COSMIC, P7 GRAVITY, P8 NOMADZ:ARK — summary-index level only,
  paraphrased, never quoted beyond 50 words of any one work). The
  Drive wiki/manuscript and GitHub (read-only, no push) were NOT
  used to fill a Perplexity gap. Any agent whose role or world the
  indexes do not state is left as "missing" in the roster — no lore
  was invented to fill a gap.
- Source conflicts are FLAGGED, not silently merged (roster names
  kept): Riahn 'Araña' vs COSMIC's Rian/Rhian + Aranya; Eli Bytze
  vs COSMIC's Eli Bites / Eli Bytez (surname reveal reserved for a
  later branch per the index); Benson Bytze vs GRAVITY's Benson
  Bytez; Nora vs COSMIC's Nora Volkov (surname from COSMIC only).
  P2 and P3 contributed no agent roles in the indexes checked; P5
  contributed only a Node roster-table correction already covered
  by P6. ARK is staged for the NOMADZ BIBLE, not in it (the Bible
  holds only PARALAX, ECHO CHAMBER, OMEGA, COSMIC, GRAVITY).

### Bodies, models, licences — read this before reusing anything
- ROUTE TAKEN: animate his existing models. No new model was
  downloaded in this session and no Asset Store/itch fetch was
  made. Every nomad body is the in-project predone Mixamo
  astronaut (`assets/character/astronaut/astronaut.fbx`, 56 bones)
  with Idle/Walk/Run clips merged at runtime from the three Mixamo
  animation FBXs — the same merge `player_3d.gd` uses for Sol.
  The merged clips are built ONCE (static shared library in
  `scene/nomad_3d.gd`) and shared by all 15 nomads.
- LICENCE, plainly: the Mixamo astronaut's licence is UNCONFIRMED
  — no licence file sits beside the source FBXs. It is used here
  ONLY because Brett explicitly allowed the in-project model. Do
  NOT ship it as a clean public base and do NOT claim a licence
  for it. Mixamo's own terms (free with an Adobe account; use in
  a game is fine, redistributing raw clips is not) were noted from
  a third-party summary, not verified against Adobe's terms.
- VERIFIED CLEAN NEXT BASE (not downloaded): Quaternius Universal
  Animation Library (120+ animations, universal humanoid rig,
  Godot/Unity/Unreal exports, retargets to Mixamo rigs) and
  Quaternius Universal Base Characters (6 humanoid bases) are
  CC0 — free for personal and commercial use, no attribution
  required (credit given here anyway: Quaternius). Confirmed via
  the Godot Asset Store page and Quaternius's itch pages, Nov 3.
  NOT in the project because the itch download needs a manual $0
  checkout (session key) that this session cannot perform — a
  browser/manual step for the parent, not a claim of possession.
  Swapping the nomads onto a Quaternius base + its library via
  Godot's humanoid profile is the recorded next step, not done.
- NO IP PARTS: no Ironman_Chassis, no Cope head as a character, no
  Marvel props, no paid models, no unverified licence shipped as
  clean. Cooper (Sketchfab, CC-BY-SA-4.0, Julien Honda) stays an
  unused static look — it has no rig and was not fitted.
  Tantalus pilot stays a background prop only (no licence file).
- NOMADZ LOOK, not IP: each nomad's suit is tinted by its roster
  hue (surface materials duplicated per nomad, albedo multiplied
  so suit textures survive), and each chest carries a plain
  stylised letter-N emblem drawn procedurally at runtime (two
  bars + diagonal, an original mark, not a copied logo). No copied
  logo, no IP silhouette.

### Proportions and smoothness (Brett's two look corrections)
- NOT LANKY: player astronaut model scale is now (0.0115, 0.0092,
  0.0115) — wider, shorter than the old uniform 0.01 — and every
  nomad uses the same scale. Player and nomad capsules are stocky:
  radius 0.5, height 1.0, centre y 1.0 (total height 2.0, width 1.0,
  bottom exactly on the floor). The old 0.38/1.2 capsule sat 8 cm
  into the floor; that is fixed.
- NOT JANKY: nomad velocity eases toward its target (no snap on
  direction change), facing turns with lerp_angle, clips crossfade
  0.25 s on the player AND the nomads (the old hard `play()` cut
  was the animation-pop root), swap zeroes both bodies' velocities
  and carries the camera yaw across (no view whip), nomads wander
  only the street corridor (x -5..5, z -56..4) clear of house
  colliders, and a blocked nomad (>1 s) picks a new target.
  Nomad movement is measured horizontally only, so settling to the
  floor never counts as AI movement.

### Swap control (exact)
- Joypad button 8 — press near a nomad (within 6.0 m) to take over
  that body; the old body becomes an AI nomad with the same wander
  AI. Press again near any body (including your old one) to swap
  back the same way. Keyboard Tab is the fallback only.
  Camera follows whichever body is currently player-controlled.
  In the autotest the swap is scripted at ~12.5 s through the same
  `_swap_to` path the button uses.

### Autotest proof (headless, Nov 3, second clean run)
- `NOMADZ_NOMAD_RESULT PASS` and `NOMADZ_3D_RESULT PASS`, 0 script
  errors, 0 engine errors, no model fallbacks.
- Spawned 15, distinct names 15 (all roster names above),
  rigged bodies 15 (every nomad has a Model node), moved_any true
  (AI movement in-city before the 8 s teleport), scripted swap
  Player -> Jonah (target varies run to run: nearest nomad at
  12.5 s; first run swapped to Fritz), old_body_ai true,
  controlled_now Jonah.
- Existing systems still passing in the same run: city moved 22.9,
  jump_gain 1.6, was_air true; rim moved 10.3, on_floor true,
  chunks 12, blocks 2441, signature_match true; voxel destroy
  1822 -> 1821 exactly one; player clips Idle/Run/Walk, Walk seen.
- Bugs caught and fixed during this run (not hidden): the roster
  load used a FileAccess string method this build does not have
  (now read as bytes + UTF-8 decode); a GDScript type-inference
  failure on the emblem booleans (now explicitly typed); setting
  global_position before add_child threw 15 !is_inside_tree
  errors (now local position pre-add).

### WHAT STILL DOES NOT WORK / GAPS (plainly, nomad system)
- Mixamo astronaut licence unconfirmed (see above) — the clean
  public base is still Quaternius, not yet downloaded.
- Roster gaps left as "missing", not invented: Merlin has no role,
  faction or world in the P2-P8 indexes checked; Benson Bytze has
  no role beyond being the subject of a GRAVITY probe chapter;
  Riahn 'Araña' has no world in the indexes checked. The wiki,
  manuscript and repo were deliberately NOT used to fill these.
- Nomad animation is Idle/Walk only (Run clip is merged but the
  nomad driver never selects it; no jump clip exists for anyone —
  Jump/Inair reuse Walk on the player). No per-nomad gesture, sit,
  emote, or combat animation.
- The N emblem is a flat unshaded plane floating just off the
  chest, not a texture painted onto the suit — it will read as a
  decal at close range and may clip the suit at extreme angles.
- A swapped-out astronaut body AI-drives toward the city corridor
  with no pathfinding: on the voxel rim it can push against voxel
  blocks until its target changes; it does not path around them.
- No camera collision anywhere (unchanged from v2); no
  real-controller proof (this VM has no joypad — swap on a real
  pad is Brett's playtest only); no play pass by Brett yet.
  Everything above is VM-side autotest proof only.
