# NOMADZ-0 native templates — LATER, unbuilt / untested (2026-12-10)

Scaffolds only. No installs, no builds, no scene edits, no addon dump.
Nothing here has been compiled. Direct code, one job at a time, when Brett says.

## Toolchains actually checked (names/versions only, 2026-12-10 ~16:47 EST)

PC (SSH `anchor-pc`, read-only version/dir checks):
- `dotnet --version` = **10.0.405** (`C:\Program Files\dotnet\dotnet.exe`).
  Note: 10.0.404 was the reported figure; the machine answers 10.0.405.
- `rustc 1.98.1 (48a229cea 2026-09-01)`, host `x86_64-pc-windows-msvc`,
  LLVM 22.1.8; `cargo 1.98.1`. In `C:\Program Files\Rust stable MSVC 1.98\bin\`.
- `g++` not on PATH; `cl` / `scons` not on PATH (normal for MSVC — needs a
  VS developer shell / vcvars). Installed: VS 2022 BuildTools (MSVC
  14.44.35207) and VS 18 Community (MSVC 14.51.36231), per vswhere + dir names.
- Godot: `Desktop\Godot-4.8\Godot_v4.8-rc1_win64.exe` (standard) plus
  `Godot_v4.8-rc1_mono_win64\` (.NET editor + GodotSharp) and an
  rc2_mono folder. Which editor is running was not checked in this lane.
- New Game Project: no `.csproj` / `.sln` / `.cs` in the root yet.
  GDExtensions already present (proof the route loads in principle, not that
  ours will): godot-vlc, godot-sqlite, terrain_3d, PathMesh3D,
  bounded_buoyancy_native, local_assets, vertex_studio.
- Python on PATH: 3.11 and 3.14 (godot-cpp's SCons would need scons installed
  later — not done).

VM: `g++ 13.3.0` only; no dotnet, rustc, or cargo. Native builds are PC work.

## When to use what

1. **GDScript — default, now.** Gameplay, scenes, UI, glue, black-box logging
   v1. If it is not proven slow, it stays GDScript. See `gdscript/`.
2. **C# — gameplay systems that outgrow GDScript.** Only in the .NET (mono)
   editor, and let that editor generate the `.csproj`/`.sln` (SDK version must
   match the exact 4.8 build — do not hand-guess it). Good for: save/data
   models, GIS/LiDAR parsing, big inventories. Cost: .NET editor lock-in,
   slower iteration. See `csharp/`.
3. **Rust GDExtension — later, perf islands.** Voxel meshing, procedural
   worldgen hot loops, black-box core if it ever needs to be bulletproof.
   Blocker to verify first: the `godot` (gdext) crate version that supports
   Godot 4.8-rc — untested, do not pin blind. See `rust/`.
4. **C++ GDExtension — later, only if Rust can't reach a library.**
   godot-cpp + SCons + MSVC; heaviest setup, easiest to freeze a near-full PC.
   Prefer Rust unless a C++-only lib (physics/voxel) forces it. See `cpp/`.

## Gates before any native lane opens

- A profiled GDScript bottleneck with numbers, not a feeling.
- One tiny extension that loads and logs one line, built alone, PC watched.
- Version match proven against the exact editor Brett is running.
- No new addons to "help" — direct code, canonical home, proof or it didn't happen.
