# NOMADZ-0

Godot 4.5 GL Compatibility 3D substrate. Cosmic-key branch.

## Status
- Minimal MainScene.tscn with WASD locomotion, jump, dash, ground collision, and ProceduralSky WorldEnvironment for visible demo render.
- Continuous hourly Linux export via GitHub Actions (Godot 4.5.2).
- Android APK workflow aligned to same Godot version.

## Controls
- WASD / Left Stick: move
- Space / A: jump
- Shift / B: dash
- Enter: Uridium Flip (emits to VultureDrone)

## Export
- Linux/X11 preset: continuous CI artifact
- Android preset: debug APK via workflow_dispatch or push
