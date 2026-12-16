# ART PIPELINE — verified 2026-12-10 (light inventory, no heavy scan)
Hub: Desktop `VULTURE HUB.bat` -> http://127.0.0.1:8790 (C:\Ash\vulture-hub\hub.py, stdlib, allowlist only)

## Verified exes on C: (current F: has NO GAME-DEVELOPMENT folder)
PIXEL: Aseprite (C:\Users\NewUser\Aseprite v1.3.18.2 (x64)\Aseprite\aseprite.exe, 16,064,512 B, hundreds of .aseprite files beside it) · dpixel 0.1.1 (C:\Users\NewUser\dpixel) · Pro Motion NG V8 8.0.5 · pixelbox 2.1.0 · Sprite Builder 1.0 · ZX PearPixel · Nostalgic Assets Workshop · Tiled 1.12.2
PAINT: Krita 5.3.5 · GIMP 3.0.4
3D: Blender 5.2 + 5.1 (5.0 exe gone) · Metasequoia 4.9.0.4 · Poser 13.1 · MakeHuman 1.3.0 · Wings 3D 2.4.1 · Sceelix 1.0 (procedural)
AI/ENGINES: ComfyUI 0.8.25 · Godot 4.8-rc1 · GameMaker 2024.14 · O3DE 26.05 registered C:\O3DE (exe not verified, not in hub) · VULTURE CLI C:\Ash\vulture-cli\vulture2.py (existing, healed into hub)

## NOT found on this C:/F: (likely dead D: / other F: drive)
SPArtAn, Dithering Machine, TextureLab, PixerShaper, Blockbench, DAZ (registered, folder gone).
Pixelorama v1.2.3 registered but its folder is EMPTY. PixiEditor pointed at D:\ (dead).
Documents\Max 8 = Max data folders only (Library/Packages/Styles), no exe found — not 3ds Max proof.
PixelDesign BETA + barebonesanimationv2: Start Menu names only, exe not located in light pass.

## Flow -> Godot (this project)
- Sprites/UI/billboards: Aseprite (or dpixel remaster -> Aseprite) -> PNG sheet + JSON -> `assets/sprites/` (nearest filter)
- Tiles: Pro Motion / Tiled -> PNG + TMX -> `assets/tiles/`
- Textures: Krita/GIMP -> PNG -> `assets/textures/`; pixel-ify pass in dpixel if wanted
- Humans: MakeHuman -> MHX/FBX -> Blender rig/retopo -> GLB -> `assets/models/`; Poser for pose reference
- Low-poly fast: Metasequoia/Wings -> OBJ -> Blender -> GLB
- World: Blender GIS/heightmap + Sceelix procedural ideas -> GLB/heightmap PNG -> `assets/world/` (Terrain3D later)
- ComfyUI: reference/concept only unless Brett orders a deliverable; heavy — never while Godot importing
One piece at a time, save, lock in. No bulk import.

## CLI truth
Aseprite `--version` from SSH session 0: no output, exit 9 — CLI batch UNPROVEN on this copy, not forced while Godot live. Blender/Krita/Tiled have known CLIs, untested this pass.
