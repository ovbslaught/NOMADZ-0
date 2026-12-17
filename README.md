# NOMADZ-0

**NOMADZ-0** is Brett's unified Godot `4.8` 3D / 2.5D surreal world substrate — real GIS Norfolk, Virginia (Ocean View, Bay View, Willoughby Spit / HRBT, Naval Station Norfolk, Chesapeake Bay Impact Crater) connected seamlessly to deep-ocean submersible exploration, volumetric deep-space star nursery, and floating **Arcade Island** (Animal Well-inspired HD-2D pixel-lighting + RetroArch multi-core cabinets + ML/RL survival agents).

## Architecture (VULTURE Core)
- **One Entry (`res://entry.tscn`)**: dark-theme `PLAY` launch straight into the unified world (`norfolk_graybox.tscn`).
- **Controller-First (`scripts/player_controller.gd`)**: Switch Pro Controller + keyboard/mouse support — run, crawl, double jump, double dash, wall-run, 3D pitch-steered ocean swim/dive/breach, submersible & ship piloting, Beat 'Em Up / Proton Blade / Cyber Sword / Blaster / Arm Cannon combat, Harmonic Spells, and automatic **3D → 2.5D extruded character mode** on Arcade Island.
- **Arcade Island (`arcade_island.tscn`)**: Brett's `island.glb`, 8 RetroArch-wired arcade cabinets (`autoloads/RetroArchBridge.gd` with in-game ROM/homebrew folder browser across Atari 2600 → PS1 cores), and Tabular Q-Learning ML/RL survival agents (`scripts/arcade_agent.gd`, directive: `LIVE / SURVIVE`, policy saved to `user://arcade_island_rl.json`).
- **VULTURE:AI Matrix Copilot (`autoloads/VultureCopilot.gd` + `addons/vulture_ai/`)**: Press **`F9`** in-game (or use the `VULTURE:AI` Godot Editor dock) to talk directly to local **Ollama** (`127.0.0.1:11434`) or a remote Colab/Kaggle GPU endpoint for live Matrix-style world spawning, shader switching, and GDScript execution.
- **Visual Shaders**: Atomic-Age × 80s Arcade fever-dream sky & neon voxel post-process in Norfolk + Animal Well HD-2D pixel-lighting on Arcade Island (`scripts/fever_dream_post.gd`, toggle `F8`) + translucent retro pixel ghosts in Norfolk (`scripts/norfolk_landmarks.gd`).

## Credits & Third-Party Notes
- Incorporates selected open-source controller/camera ideas and assets alongside Brett's original NOMADZ assets, BlendKit models, GIS Norfolk data, and custom VULTURE code (Godot 4.8 GL Compatibility).
