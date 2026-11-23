extends Resource
class_name WorldConfig
# SIMPLE world knobs for Brett to change himself. No fancy sky system:
# sky/ground/fog are plain colors applied by scene/world.gd to a plain
# WorldEnvironment background, the flat ground plane, and (optionally) fog.
# Edit the values in scene/world_config.tres, or these defaults here.
@export var sky_color: Color = Color(0.55, 0.75, 0.95, 1.0)
@export var ground_color: Color = Color(0.42, 0.52, 0.38, 1.0)
@export var fog_color: Color = Color(0.65, 0.78, 0.9, 1.0)
@export var fog_enabled: bool = false
# Procedural outer rim (see scene/terrain.gd): seeded noise, chunked.
@export var world_seed: int = 1337
@export var chunk_size: float = 15.0
@export var block_size: float = 1.5
# Rust procedural core (see scene/terrain.gd generate_chunk_rust):
# one culled ArrayMesh per chunk instead of one node per block.
# Default OFF — the per-block path stays the default until the Rust
# path has passed a play pass. Never flip this ON by hand in the .tres
# without a passing autotest on both paths.
@export var use_rust_core: bool = false
