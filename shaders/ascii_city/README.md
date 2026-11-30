# ASCII city — corruption mask

The ASCII post pass (`ascii_post.gdshader`) turns the whole frame into
glyphs. The corruption mask (`ascii_corruption_mask.gd`) makes it partial:
only the buildings Brett picks go ASCII, everything else stays clean.

## How it works

- Each corrupted mesh gets a hidden proxy (same geometry, flat unshaded
  material, brightness = its corruption strength) on visual layer 9.
- A SubViewport renders only layer 9 with a camera synced to the main
  camera. That render is the mask texture: grayscale silhouettes of the
  corrupted meshes, black everywhere else.
- The post shader samples the mask per pixel and multiplies it into the
  ASCII strength. `ascii_strength` and `glitch_amount` still work exactly
  as before — the mask scales the effect, it does not replace the controls.
- `mask_softness` blurs the mask a few texels for soft patch edges;
  `mask_edge_flicker` makes boundary pixels shimmer over time.

## Picking buildings

Editor: add an `AsciiCorruptionMask` node to the scene, drag meshes into
**Corrupted Meshes**, set a matching value in **Corrupted Strengths**
(0.0 = clean, 1.0 = fully ASCII), and drag the ASCII overlay's
ShaderMaterial into **Post Materials**.

Code, one line:

```gdscript
mask.corrupt($BuildingA)            # full strength
mask.corrupt($BuildingB, 0.5)       # half corrupted
mask.spread_to($BuildingC, 1.0, 3.0)  # grows to full over 3 seconds
mask.set_strength($BuildingB, 0.25)
mask.uncorrupt($BuildingA)          # back to clean
```

## Test scenes

- `ascii_city_test.tscn` — the original whole-screen test (mask off,
  unchanged behavior).
- `ascii_mask_test.tscn` — 3D test: building A fully corrupted, B half,
  C clean, camera slowly orbiting. The driver (`ascii_mask_test.gd`)
  reads the mask texture back at frame 30 and asserts A ~1.0, B ~0.5,
  C ~0.0, then quits after 240 frames. Run it headless:
  `Godot_v4.7.2-stable_linux.x86_64 --headless --path . res://shaders/ascii_city/ascii_mask_test.tscn`

## Notes / limits

- Mask proxies are created at runtime only, so the editor stays clean.
  In the editor the overlay shows the old whole-screen look.
- The mask viewport follows the main viewport size.
- Corrupted Meshes is a NodePath list (Godot 4.7 does not round-trip node
  arrays from scenes); pick or drag meshes in, the manager resolves them.
- Layer 9 is the default mask layer (unused by the project). It can be
  changed on the node; name it in Project Settings > Layer Names > 3D
  Render if you want it labelled.
- Headless runs prove the mask values and the scene runs clean. The
  actual look still needs an in-editor run on the PC — headless cannot
  screenshot.
