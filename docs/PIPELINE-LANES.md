# 90% own data + procedural on the fly (Brett, 2026-12-10)
Rule: pull from Brett's actual data first, procedural around it, small pieces only, watch gigs. No GB dumps, no bulk addons, no duplicate trees. Inventory: VM.md + PC-DRIVE.md in this folder.
Already in game from own data: USGS Bayview terrain, OSM buildings/streets (1 merged mesh), nebula shader, ocean shader, cyberpunk coat guy, controller, GitHub shaders/scripts.
Next small queue (940 KB total, transfer lane stalled 2026-12-10, NOT in yet): sol_x_forge7.glb 385,936 (106 joints, idle/run, CC-BY base), robot.glb 145,044, cyberpunk_katana.glb 273,560 (license unknown, private), 8 CR_* props ~137 KB.
Then one at a time: CC0 Universal bases, gargoyles, dragon 1.1 MB, textures from F: (below), procedural trees/lamps/windows as MultiMesh/merged - never thousands of nodes.
Avoid: city.glb 103 MB, cyberpunk-city 232 MB, mercenary zip 693 MB, ASH.glb 74 MB, other-IP stock.

## F: check 2026-12-10 ~15:57 EST
Current F: = exFAT 512 GB, no label, 16.8 GB free, OV/NOMO/FYL/DB-/Documents/=MEDIA=/ASH. NOT the PS4 drive. No F:\GAME-DEVELOPMENT root - it is F:\NOMO\GAME-DEVELOPMENT (79 dirs, 53 root files 4.56 GB mostly installers). Useful: ASSET_LIBRARY, BLENDER, textures, MatCaps, Studio Lights, Brushes, ENVIROMENT, TEX, TEXTURES-TILES-, MATERIA, VFX, SCI-FI, Characters_psx, Universal Base Characters, NOMADZ-0 / NOMADZ-0_MERGED / NOMADZ-0-Cosmic-key, GODOT, =ENGINES=, -PIXEL-, UI, Audio, SPArtAn v1-2, PixerShaper_win, dither_machine, Materials_* zips (226-432 MB each - extract single textures only, never dump).

## Inference lanes - verified light 2026-12-10 ~15:57 EST, no stupid shit
- PC Ollama LIVE: 127.0.0.1:11434, qwen2.5-coder:3b + qwen3:0.6b. In-editor GDLLM + OpenCode lane. Do not run heavy inference while Brett is playing/editing (editor struggles).
- S23 (ultimo1): SSH proxy closed - UNREACHABLE at check. When up: file grabs, small Ollama, distribution.
- Ultimo 2: SSH banner timeout - UNREACHABLE at check. Limited gov data anyway; tiny models only.
- VM Ollama: DOWN.
- Groq: free tier on file in memory, key/liveness NOT verified this pass - do not claim.
- Colab/Kaggle: burst heavy inference only while notebooks actually run; not editor control, not claimed live.
Distribution: editor/game = PC only; code assist = PC Ollama small; heavy renders/training = Colab/Kaggle burst; file/inventory = VM; phones = light grabs when reachable. One bridge edits a scene at a time.
