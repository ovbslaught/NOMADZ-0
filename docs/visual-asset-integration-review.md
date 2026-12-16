# NOMADZ-0 Visual / Asset Integration Review

Date: 2026-12-08
Scope: Canonical project `C:\Users\NewUser\Documents\NOMADZ-0` and reference library `F:\GAME-DEVELOPMENT`.

## Executive finding

The canonical launch scene is a compact procedural-planet presentation. The supplied reference material contains useful visual candidates, but it is not directly compatible as a drop-in integration set. No scene or asset edits were made because the safe path requires deliberate import, licensing review, and runtime validation in Godot.

## Canonical root evidence

- `project.godot` declares Godot `4.8`, GL Compatibility, and launches `res://main.tscn`.
- `main.tscn` contains `PlanetCamera`, procedural `Planet`, `Example`, and `WorldEnvironment` nodes.
- `main.tscn` directly references only `textures/stars.jpg`, `scripts/planet.gd`, `scripts/planet_camera.gd`, and `scripts/example.gd`.
- `scripts/planet.gd` loads `materials/terrain.tres` and `materials/atmosphere.tres` at runtime; those materials resolve to canonical `shaders/terrain.gdshader`, `shaders/atmosphere.gdshader`, and canonical terrain textures.
- The canonical tree already contains `shaders/fritz_glitch.gdshader`, but the active `main.tscn` does not instantiate a Fritz/player scene or any material using that shader.

## Reference-root compatibility findings

### 1. Reference project is not canonical

`F:\GAME-DEVELOPMENT\NOMADZ-0\project.godot` launches `res://01_CORE/scenes/TestScene.tscn`, declares Godot `4.6`, and uses a separate `01_CORE` tree. Its `TestScene.tscn` is a camera plus CSG cube test scene. This is materially different from the active canonical root and must not replace or be merged into it automatically.

### 2. Reference player scene is incomplete outside its project

`F:\GAME-DEVELOPMENT\NOMADZ-0\01_CORE\scenes\assets\PLAYER-1\controllers\Player.tscn` references scripts and model/texture paths under `res://scripts/...` and `res://assets/models/bleeding_edge/...`. Those paths do not exist in the canonical project in the same layout, and the scene is not a safe external-resource reference from the canonical project. It should remain a reference until its complete dependency closure is intentionally imported and tested.

### 3. Reference asset candidates with visual value

- `F:\GAME-DEVELOPMENT\NOMADZ-0\01_CORE\assets\assets\ASH.glb` plus `ASH_0.png`, `ASH_1.png`, and `ASH_2.png`: possible character/presentation reference, but requires model import review and a canonical scene integration decision.
- `F:\GAME-DEVELOPMENT\NOMADZ-0\01_CORE\assets\assets\PLAYER-1\models\alien_fish_animated.glb`: possible creature reference; not relevant to the current launch presentation without a gameplay/encounter scene.
- `F:\GAME-DEVELOPMENT\NOMADZ-0\01_CORE\assets\assets\PIXEL_ART_25D\CHARACTERS\SCIFI_DROID_25D_SPRITESHEET.png`: 2.5D character reference; style and projection do not match the active 3D planet camera without a defined presentation layer.
- `F:\GAME-DEVELOPMENT\UI\Complete_UI_Essential_Pack_Free\Complete_UI_Essential_Pack_Free\01_Flat_Theme\Spritesheets\Spritesheet_UI_Flat.png`: UI frame/icon source that could support a HUD pass, but the active `main.tscn` contains no HUD/Control hierarchy to receive it.
- `F:\GAME-DEVELOPMENT\GODOT\ROSTER\Super Pixel Effects Gigapack (Free Version) v2.4.0\...\directional_impact_001_large_blue\frame0000.png` through `frame0006.png`: blue effects are thematically compatible with Fritz's blue glitch language, but they are 2D sprite frames and need a deliberate billboard/particle implementation.
- `F:\GAME-DEVELOPMENT\ENVIROMENT\BACKGROUNZ\blackhole6_version1_1.png`: possible menu/transition/background reference only; it should not replace the canonical procedural star panorama without a defined art direction decision.

## Integration blockers and risks

- No asset was copied or imported, so no external reference has been introduced into the canonical project.
- Reference assets have mixed formats, project assumptions, and likely licensing conditions; the source folder alone is not proof of redistribution rights.
- A bulk import would increase project size and could introduce broken `.import` state, missing dependencies, or renderer incompatibilities.
- The canonical root's runtime visual result remains unverified because no Godot runtime/render evidence was available in this review.

## Recommended next safe pass

1. Keep `main.tscn` and `project.godot` unchanged as the canonical launch path.
2. Choose exactly one visual slice for a controlled prototype: either a Fritz effect test, a HUD skin test, or a character presentation test.
3. Copy only the minimum source files for that slice into a clearly named canonical staging directory after license/ownership review.
4. Add a separate prototype scene rather than modifying the launch scene first.
5. Validate imports, shader compilation, and framing in Godot before promoting any asset into `main.tscn`.

## Result

No canonical edits were necessary or safe to make from static inspection alone. The current launch presentation remains intact, and the reference library is documented for a controlled, non-bulk follow-up integration pass.
