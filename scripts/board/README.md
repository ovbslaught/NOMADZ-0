# BOARD — first fracture-stream chunk

The hoverboard works. Open `board_test.tscn`, press play, fly.

## Controls

- **W / S** — thrust forward / brake-reverse
- **A / D** — steer (board banks into turns)
- **Space** — climb, **C** — descend
- **Shift** — boost
- **Mouse** — orbit camera, **Esc** — free the mouse

## What's in the chunk

Purple-nebula sky, ground plane, 4 neon pillars to weave through,
3 floating platforms climbing to y=52. Fly up to the top one —
that's the "ground to sky" loop in miniature.

## Known rough edges

- Surfer is static (no rig) — he stands stiff on the board. Fine for now.
- Surfer FBX textures need manual assignment in Godot (see HEROES.md).
- No hover spring yet — it's direct flight, arcade-style. Add ground-effect later if you want it.

## Next chunks

1. Swap the placeholder rider for a rigged + animated hero (Deadpool + Mixamo).
2. Chunk #2: cyber-jungle or Norfolk-styled street using the city kits.
3. Chunk-stream transitions: warp effect between chunks (the fiction IS the loading).
