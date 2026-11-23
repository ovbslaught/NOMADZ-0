# Bayview greybox — data sources & attribution

Playable greybox of Bayview, Norfolk, Virginia, in the NOMADZ-0 canon
project (`res://scene/bayview_greybox.tscn`). Built 2026-11-22.

## Elevation — USGS 3DEP 1 metre DEM

- Source: U.S. Geological Survey, 3D Elevation Program (3DEP), 1-meter DEM.
- Project: **VA_HamptonRoads_B23** (2023 lidar collection), public domain.
- Tiles used (2): `USGS_1M_18_x38y409`, `x39y409`
  (UTM Zone 18N, NAD83, NAVD88 vertical datum, bare-earth surface).
- Coverage bbox: the bounding box of the City of Norfolk "Bayview" Civic
  League polygon (Norfolk Open GIS Data, OpenData/Maps FeatureServer/12,
  LEAGUE = "Bayview"; 189-vertex polygon, area 37,467,808 sq ft = 1.341 sq
  mi, matching the city's published Bayview neighbourhood area). OSM has no
  Bayview suburb/neighbourhood boundary polygon (Nominatim returns only
  Bayview Boulevard road segments), so the city's own GIS polygon is the
  authoritative boundary used here.
  lon -76.2458005 to -76.2157373, lat 36.9267414 to 36.9486394.
  Snapped to the integer UTM 18N grid: E 389044–391754, N 4087470–4089866
  (2710 × 2396 m).
- Resolution: **1 m source**. Fetched by HTTP Range request — only the 35
  internal 512×512 LZW tiles overlapping the bbox were downloaded.
  Tile seam checked (E-only, single y409 tile): median step 0.091 m.
- Terrain in the scene is the DEM decimated to **4 m spacing by 4×4 block
  mean** (599×678 grid). No heights invented. Elevations in the crop:
  min -0.67 m, max 13.04 m, mean 2.56 m, median 3.28 m. The bay (north
  edge) is 10.0% nodata in the DEM and is filled to -1.0 m, under the y=0
  water plane; the hydro-flattened water the DEM does carry sits at
  about -0.67 m, also below the plane.
- Pipeline: `~/workspace/nomadz-0/norfolk-greybox/fetch_dem_bv.py`
  (range fetch + assemble) and `process_osm_bv.py` (decimate + heightmap
  + OSM + spawn).
- Overlap note: this bbox overlaps the Ocean View district bbox (its
  south-east corner) — the Ocean View bbox is a Nominatim bounding
  rectangle, not the true suburb shape, and both districts are built from
  the same real DEM/OSM data, so the shared ground is identical, not
  invented twice.

## Map — OpenStreetMap (ODbL)

- Source: OpenStreetMap contributors, Open Database License (ODbL).
  © OpenStreetMap contributors. Data fetched 2026-11-22 via Overpass API
  (overpass-api.de, HTTP 200, 5,065,537 bytes, OSM base 2026-11-22T15:57:02Z).
- Same bbox as above. 5,851 elements: **5,387 building footprints** and
  464 highway ways (437 kept as street ribbons).
- Buildings: **no height data in OSM for this bbox** (0 `height` tags,
  6 `building:levels` tags), so every building is one uniform **5 m**
  greybox extruded from its real footprint, based at the real DEM ground
  height at its centroid. That height is a placeholder, stated plainly.
- Streets: centreline ribbons at real DEM ground height + 0.06 m, width by
  highway class (motorway 14 m, primary 12 m, secondary 10 m, tertiary 9 m,
  residential 7 m, service 6 m). Footways/paths/steps not drawn.
- Spawn: on **East Ocean View Avenue** (midpoint of the longest OSM
  East Ocean View Avenue way), local (390.76, -207.97), ground 2.15 m.
  (First candidate, East Bayview Boulevard, was skipped: its longest way
  runs west out of the district and its midpoint falls outside the bbox.)
