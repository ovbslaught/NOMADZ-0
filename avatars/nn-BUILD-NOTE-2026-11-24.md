# nn.png build note — 2026-11-24
# Sheet for the n agent billboard: res://avatars/nn.png, 256x192,
# 8 columns (directions) x 4 rows (walk frames), 32x48 cells.
# Shader: res://shaders/billboard_2dhd.gdshader (h_frames=8, v_frames=4).

## Source (copied, never moved or modified)
- /tmp/pxsuite/CHARACTERS/SOL_COPE_25D_SPRITESHEET.png (CC0, from the
  NOMADZ pixel-art suite; catalog: NOMADZ_PIXEL_ART_CATALOG.json)
  Chosen over the disk copy
  (assets-library/models-player1/NOMADZ_OPERATIVE_SOL_25D_SPRITESHEET.png)
  because it is cleaner: 4386 opaque px vs 3060, and its run frames are
  genuinely distinct poses (154-159 px differ between consecutive frames).
- Catalog says: frames 0-3 idle_breathe, frames 4-7 run_cycle.
  Rows use the run cycle only: row 0 = frame 4, row 1 = frame 5,
  row 2 = frame 6, row 3 = frame 7.

## Palette (source, unchanged)
- Slate/charcoal body: (44,50,60), (22,24,29), (10,11,14), (74,82,96)
- Neon orange accent: (255,85,0) / amber (245,158,11)
- Cyan accent: (0,240,255)

## Direction transforms (hand transforms only: mirror + RGB shade)
- col 0 S:  as-is
- col 1 SE: as-is
- col 2 E:  mirrored
- col 3 NE: mirrored + shaded 0.80
- col 4 N:  shaded 0.65
- col 5 NW: shaded 0.80
- col 6 W:  mirrored
- col 7 SW: as-is

## Honest limits (prototype sheet)
- The source strip is 8 FRAMES, not 8 directions — all 8 figures face the
  same way. Directions are derived by mirror + shade only, so E and W are
  the same mirrored image, SE/SW are the same front image, and the back
  views (N, NE, NW) are shaded front frames, NOT true back art. The source
  figure is near-symmetric, so mirrored columns look near-identical.
- Walk cycle is 4 frames but only 2 distinct leg poses alternate
  (frame 4 ~ frame 6, frame 5 ~ frame 7 by pixel diff) — it reads as a
  2-step walk. Good enough for a prototype; a true 4-pose cycle needs new art.
- No AI image generation was used anywhere in this sheet. Built with PIL.

## Still missing
- True back-view art (hood/backpack from behind) for N/NE/NW.
- A distinct 4-pose walk cycle (currently 2 poses alternating).
- codex/nn.yaml (nn.py references it; not needed for the billboard).
