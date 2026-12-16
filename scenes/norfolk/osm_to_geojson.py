#!/usr/bin/env python3
"""osm_to_geojson.py — convert Overpass API JSON output to GeoJSON for NorfolkCyberpunkBuilder.

Usage:
    python osm_to_geojson.py norfolk_coastal_buildings.json norfolk_coastal.geojson
    python osm_to_geojson.py -i norfolk_coastal_water.json -o norfolk_coastal_water.geojson

Handles two Overpass output flavors:
  1. `out geom`    — ways carry full node geometry -> Polygon / LineString features.
  2. `out tags center` — ways carry only a centroid -> Point features.
     NorfolkCyberpunkBuilder extrudes Points as default-size boxes (see MAP_CHUNKS.md).

All OSM tags are copied into feature `properties` unchanged.
Stdlib only, so it runs anywhere (VM, PC, phone).
"""

import argparse
import json
import sys


def _props(el):
    p = dict(el.get("tags", {}) or {})
    p["osm_type"] = el.get("type")
    p["osm_id"] = el.get("id")
    return p


def _node_index(elements):
    """Map node id -> [lon, lat] for nodes that carry coordinates."""
    idx = {}
    for el in elements:
        if el.get("type") == "node" and "lat" in el and "lon" in el:
            idx[el["id"]] = [el["lon"], el["lat"]]
    return idx


def _way_ring(el, idx):
    """Return the closed ring of [lon, lat] for a way, or None if incomplete."""
    geom = el.get("geometry")
    if geom:
        return [[g["lon"], g["lat"]] for g in geom]
    nodes = el.get("nodes")
    if nodes:
        ring = [idx[n] for n in nodes if n in idx]
        if len(ring) == len(nodes):
            return ring
    return None


def convert(data):
    elements = data.get("elements", [])
    idx = _node_index(elements)
    features = []

    for el in elements:
        etype = el.get("type")
        props = _props(el)

        if etype == "node":
            # Bare constituent nodes carry no tags — only emit tagged POIs.
            if el.get("tags") and "lat" in el and "lon" in el:
                features.append({
                    "type": "Feature",
                    "geometry": {"type": "Point", "coordinates": [el["lon"], el["lat"]]},
                    "properties": props,
                })
            continue

        if etype == "way":
            # centroid-only output (out tags center) -> Point feature
            if not el.get("geometry") and not el.get("nodes") and el.get("center"):
                c = el["center"]
                features.append({
                    "type": "Feature",
                    "geometry": {"type": "Point", "coordinates": [c["lon"], c["lat"]]},
                    "properties": props,
                })
                continue
            ring = _way_ring(el, idx)
            if ring and len(ring) >= 3 and ring[0] == ring[-1]:
                features.append({
                    "type": "Feature",
                    "geometry": {"type": "Polygon", "coordinates": [ring]},
                    "properties": props,
                })
            elif ring and len(ring) >= 2:
                features.append({
                    "type": "Feature",
                    "geometry": {"type": "LineString", "coordinates": ring},
                    "properties": props,
                })
            continue

        if etype == "relation":
            tags = el.get("tags", {}) or {}
            if tags.get("type") != "multipolygon":
                continue
            members = el.get("members", [])
            if not all("geometry" in m for m in members):
                continue  # need member geometry to assemble rings
            outers, inners = [], []
            for m in members:
                if m.get("type") != "way":
                    continue
                ring = [[g["lon"], g["lat"]] for g in m["geometry"]]
                if len(ring) >= 3 and ring[0] == ring[-1]:
                    (outers if m.get("role") == "outer" else inners).append([ring])
            if outers:
                polys = [[o[0]] + [i[0] for i in inners] for o in outers]
                features.append({
                    "type": "Feature",
                    "geometry": {"type": "MultiPolygon", "coordinates": polys},
                    "properties": props,
                })

    return {"type": "FeatureCollection", "features": features}


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("input", nargs="?", help="Overpass JSON file (default: stdin)")
    ap.add_argument("output", nargs="?", help="GeoJSON file (default: stdout)")
    ap.add_argument("-i", "--infile", dest="infile")
    ap.add_argument("-o", "--outfile", dest="outfile")
    args = ap.parse_args()

    infile = args.infile or args.input
    outfile = args.outfile or args.output

    data = json.load(open(infile) if infile else sys.stdin)
    fc = convert(data)
    text = json.dumps(fc, separators=(",", ":"))

    if outfile:
        with open(outfile, "w") as f:
            f.write(text)
    else:
        sys.stdout.write(text)

    polys = sum(1 for f in fc["features"] if f["geometry"]["type"] in ("Polygon", "MultiPolygon"))
    pts = sum(1 for f in fc["features"] if f["geometry"]["type"] == "Point")
    lines = sum(1 for f in fc["features"] if f["geometry"]["type"] == "LineString")
    print(f"osm_to_geojson: {len(fc['features'])} features "
          f"({polys} polygons, {lines} lines, {pts} points)", file=sys.stderr)


if __name__ == "__main__":
    main()
