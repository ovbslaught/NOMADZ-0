@tool
extends MeshInstance3D
# Bayview city: Brett's processed OSM data, ONE merged mesh (buildings + streets).
# 800 m around spawn first (1282 buildings of 5387) so the editor stays light.
# No collision yet. Real metres; terrain heights are x5, buildings keep their 5 m.
const W := 2710.0
const D := 2396.0
const STEP := 3
var _img: Image
var _nx := 1
var _nz := 1

func _ready() -> void:
    _build()

func _notification(what: int) -> void:
    if what == NOTIFICATION_EDITOR_PRE_SAVE:
        mesh = null
        material_override = null
    elif what == NOTIFICATION_EDITOR_POST_SAVE:
        _build()

func _v(i: int, j: int) -> float:
    return lerpf(-3.0, 14.0, _img.get_pixel(clampi(i, 0, _nx - 1) * STEP, clampi(j, 0, _nz - 1) * STEP).r) * 5.0

func _ground(x: float, z: float) -> float:
    # Match the terrain MESH (STEP 3 vertices, bilinear), not raw DEM pixels:
    # the DEM has rooftop/tree spikes that made buildings float.
    var fx := clampf((x + W / 2.0) / W * float(_nx - 1), 0.0, float(_nx - 1) - 0.001)
    var fz := clampf((z + D / 2.0) / D * float(_nz - 1), 0.0, float(_nz - 1) - 0.001)
    var i := int(fx); var j := int(fz)
    return lerpf(lerpf(_v(i,j), _v(i+1,j), fx-i), lerpf(_v(i,j+1), _v(i+1,j+1), fx-i), fz-j)

func _tri(st: SurfaceTool, c: Color, n: Vector3, a: Vector3, b: Vector3, d: Vector3) -> void:
    st.set_color(c); st.set_normal(n)
    st.add_vertex(a); st.add_vertex(b); st.add_vertex(d)

func _build() -> void:
    var tex := load("res://assets/norfolk/bayview-heightmap.png") as Texture2D
    _img = tex.get_image() if tex != null else null
    _nx = _img.get_width() / STEP if _img != null else 0
    _nz = _img.get_height() / STEP if _img != null else 0
    var f := FileAccess.open("res://assets/norfolk/bayview-city.json", FileAccess.READ)
    if _img == null or _nx < 2 or _nz < 2 or f == null:
        push_error("Bayview city data missing or heightmap too small")
        return
    var data: Dictionary = JSON.parse_string(f.get_as_text())
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var walls := [Color(0.72,0.66,0.58), Color(0.62,0.58,0.55), Color(0.78,0.70,0.60), Color(0.58,0.55,0.58), Color(0.70,0.60,0.52)]
    var i := 0
    for b in data.buildings:
        i += 1
        var pts: Array = b[1]
        var poly := PackedVector2Array()
        var g := 1e9
        for q in pts:
            poly.append(Vector2(q[0], q[1]))
            g = minf(g, _ground(q[0], q[1]))
        var base := g - 1.2
        var top := g + float(b[0])
        var c: Color = walls[i % walls.size()]
        for k in poly.size():
            var a2 := poly[k]
            var b2 := poly[(k + 1) % poly.size()]
            var e := (b2 - a2).normalized()
            var n := Vector3(e.y, 0, -e.x)
            var a := Vector3(a2.x, base, a2.y); var bb := Vector3(b2.x, base, b2.y)
            var at := Vector3(a2.x, top, a2.y); var bt := Vector3(b2.x, top, b2.y)
            _tri(st, c, n, a, bb, bt)
            _tri(st, c, n, a, bt, at)
        var idx := Geometry2D.triangulate_polygon(poly)
        for k in range(0, idx.size(), 3):
            var v := []
            for j in 3:
                var q := poly[idx[k + j]]
                v.append(Vector3(q.x, top, q.y))
            _tri(st, Color(0.30,0.28,0.30), Vector3.UP, v[0], v[1], v[2])
    for s in data.streets:
        var hw := float(s[0]) / 2.0
        var pts: Array = s[1]
        for k in pts.size() - 1:
            var a2 := Vector2(pts[k][0], pts[k][1])
            var b2 := Vector2(pts[k+1][0], pts[k+1][1])
            if a2.distance_to(b2) < 0.1: continue
            var side := (b2 - a2).normalized().orthogonal() * hw
            var v := []
            for q in [a2 - side, a2 + side, b2 + side, b2 - side]:
                v.append(Vector3(q.x, _ground(q.x, q.y) + 0.25, q.y))
            _tri(st, Color(0.16,0.16,0.18), Vector3.UP, v[0], v[1], v[2])
            _tri(st, Color(0.16,0.16,0.18), Vector3.UP, v[0], v[2], v[3])
    mesh = st.commit()
    var m := StandardMaterial3D.new()
    m.vertex_color_use_as_albedo = true
    m.roughness = 0.95
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    material_override = m
