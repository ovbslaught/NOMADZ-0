# Ocean View greybox — data sources & attribution

Playable greybox of Ocean View, Norfolk, Virginia, in the NOMADZ-0 canon
project (`res://scene/ocean_view_greybox.tscn`). Built 2026-11-20.

## Elevation — USGS 3DEP 1 metre DEM

- Source: U.S. Geological Survey, 3D Elevation Program (3DEP), 1-meter DEM.
- Project: **VA_HamptonRoads_B23** (2023 lidar collection), public domain.
- Tiles used (4): `USGS_1M_18_x38y409`, `x38y410`, `x39y409`, `x39y410`
  (UTM Zone 18N, NAD83, NAVD88 vertical datum, bare-earth surface).
- Coverage bbox (verified against OpenStreetMap, suburb "Ocean View"):
  lon -76.2665173 to -76.2265173, lat 36.9300560 to 36.9700560.
  Snapped to the integer UTM 18N grid: E 387204–390825, N 4087862–4092254.
- Resolution: **1 m source** (10012×10012 px per tile). Fetched by HTTP
  Range request — only the 80 internal 512×512 LZW tiles overlapping the
  bbox were downloaded (full tiles are ~400 MB each; the crop is 3621×4392).
  Tile seams checked: median step 0.06 m (E) / 0.02 m (N) — seamless.
- Terrain in the scene is the DEM decimated to **4 m spacing by 4×4 block
  mean** (906×1098 grid). No heights invented. Elevations in the crop:
  min -2.86 m, max 13.57 m, median 3.37 m. The bay (27.6% of the bbox) has
  no bare-earth returns — those cells are set to -1.0 m and a water plane
  sits at y = 0.0 (NAVD88 mean sea level).
- Pipeline: `~/workspace/nomadz-0/norfolk-greybox/fetch_dem.py` (range fetch
  + assemble) and `process_osm.py` (decimate + heightmap + OSM + spawn).
  Repeat for the next district by changing the bbox + tile names.

## Map — OpenStreetMap (ODbL)

- Source: OpenStreetMap contributors, Open Database License (ODbL).
  © OpenStreetMap contributors. Data fetched 2026-11-20 via Overpass API.
- Same bbox as above. 10,562 elements: **9,189 building footprints** and
  1,373 highway ways (1,065 kept as street ribbons).
- Buildings: **no height data in OSM for this bbox** (0 `height` tags,
  1 `building:levels` tag), so every building is one uniform **5 m**
  greybox extruded from its real footprint, based at the real DEM ground
  height at its centroid. That height is a placeholder, stated plainly.
- Streets: centreline ribbons at real DEM ground height + 0.06 m, width by
  highway class (motorway 14 m, primary 12 m, secondary 10 m, tertiary 9 m,
  residential 7 m, service 6 m). Footways/paths/steps not drawn.
- Spawn: E Ocean View Ave by the Ocean View Fishing Pier
  (lon -76.2515, lat 36.9535; ground 3.51 m).

## Files in this folder

- `ocean-view-heightmap-4m.png` — 16-bit heightmap, 906×1098, -3 to 14 m.
- `ocean-view-heightmap-4m.bin` — same grid as raw float32 (fallback).
- `ocean-view-heightmap-4m.json` — grid metadata (spacing, bounds, datum).
- `ocean-view-buildings.json` — 9,189 footprints, local coords, 5 m height.
- `ocean-view-streets.json` — 1,065 street centrelines + widths.
- `ocean-view-spawn.json` — spawn lon/lat, local coords, ground height.
- Raw downloads + scripts live in `~/workspace/nomadz-0/norfolk-greybox/`.
