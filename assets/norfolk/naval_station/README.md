# Naval Station greybox — data sources & attribution

Playable greybox of Naval Station Norfolk, Virginia, in the NOMADZ-0 canon
project (`res://scene/naval_station_greybox.tscn`). Built 2026-11-22
(resume of the build blocked 2026-11-22 ~10:44 EST by an Overpass outage;
fetch succeeded on the resume attempt the same day).

## Elevation — USGS 3DEP 1 metre DEM

- Source: U.S. Geological Survey, 3D Elevation Program (3DEP), 1-meter DEM.
- Project: **VA_HamptonRoads_B23** (2023 lidar collection), public domain.
- Tiles used (2): `USGS_1M_18_x38y409`, `x38y410`
  (UTM Zone 18N, NAD83, NAVD88 vertical datum, bare-earth surface).
- Coverage bbox (verified against OpenStreetMap, relation 392665,
  landuse=military "Naval Station Norfolk"):
  lon -76.3307481 to -76.2645868, lat 36.9193494 to 36.9639905.
  Snapped to the integer UTM 18N grid: E 381467–387427, N 4086752–4091625
  (5960 × 4873 m).
- Resolution: **1 m source**. Fetched by HTTP Range request — only the 143
  internal 512×512 LZW tiles overlapping the bbox were downloaded.
  Tile seam checked (N-only, single x38 tile): median step 0.011 m.
- Terrain in the scene is the DEM decimated to **4 m spacing by 4×4 block
  mean** (1219×1490 grid). No heights invented. Elevations in the crop:
  min -2.61 m, max 13.11 m, mean 1.87 m, median 2.49 m. The DEM has
  **zero nodata cells** (unlike Ocean View's 27.6% bay nodata) — the
  Elizabeth River (west edge) and Willoughby Bay (north edge) are
  hydro-flattened in the DEM itself at about -0.67 m, below the y=0 water
  plane, so no -1.0 m fill is applied.
- Pipeline: `~/workspace/nomadz-0/norfolk-greybox/fetch_dem_ns.py`
  (range fetch + assemble) and `process_osm_ns.py` (decimate + heightmap
  + OSM + spawn).

## Map — OpenStreetMap (ODbL)

- Source: OpenStreetMap contributors, Open Database License (ODbL).
  © OpenStreetMap contributors. Data fetched 2026-11-22 via Overpass API
  (overpass-api.de, HTTP 200, 5,173,234 bytes, OSM base 2026-11-22T15:49:49Z).
- Same bbox as above. 6,218 elements: **3,152 building footprints** and
  3,066 highway ways (2,744 kept as street ribbons).
- Buildings: **no height data in OSM for this bbox** (0 `height` tags,
  223 `building:levels` tags), so every building is one uniform **5 m**
  greybox extruded from its real footprint, based at the real DEM ground
  height at its centroid. That height is a placeholder, stated plainly.
- Streets: centreline ribbons at real DEM ground height + 0.06 m, width by
  highway class (motorway 14 m, primary 12 m, secondary 10 m, tertiary 9 m,
  residential 7 m, service 6 m). Footways/paths/steps not drawn.
- Spawn: on **B Avenue** inside the base (midpoint of the longest OSM
  B Avenue way), local (-2555.41, 488.25), ground 2.76 m.
- Blank areas: OSM coverage of a military base may be partial — areas with
  no mapped buildings/streets are left blank, not invented.
