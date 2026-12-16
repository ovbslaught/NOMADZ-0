@tool
extends MeshInstance3D
# Bayview city: Brett's processed OSM data, ONE merged mesh (buildings + streets).
# 800 m around spawn first (1282 buildings of 5387) so the editor stays light.
# No collision yet. TRUE 1:1 metres (Dec 12 2026 scale fix): DEM was x5
# while footprints/5 m buildings/Sol stayed 1:1 and roofs anchored to the
# LOWEST footprint vertex, so slopes swallowed buildings (17 roofs at or
# below high grade, median exposed 4.204 m). Not sunken yet: foundation
# below low grade, full data height above HIGH grade, intact roofs.
# 2026-12-16: height field b[0] is uniform 5.0 for all 13,561 north-
# Norfolk buildings (file note: no OSM heights; no levels/ids in the
# JSON) -- placeholder, NOT real heights, and none are invented here.
# Footprints are unshrunk UTM18N metres. Ground sampling now matches
# the fixed terrain grid (last DEM pixel included, no stretch) and
# building grade is sampled along footprint edges every <=8 m, not
# vertices only. Vertex order/count unchanged (real_scenes replay).
# Brett textures: hub plaster walls / hub roof / hub rock streets, one
# merged surface in the SAME vertex order + colour classes as before
# (walls r>=0.58, roofs 0.30, streets 0.16), so real_scenes.gd collision
# + UV replay still match; that scene then applies its facade shader.
@export var W := 2710.0
@export var D := 2396.0
@export var STEP := 3
@export var heightmap_file := "bayview-heightmap.png"
@export var city_file := "bayview-city.json"
var _img: Image
var _nx := 1
var _nz := 1
var build_stats := {}

func _texture(file: String) -> Texture2D:
    var path := "res://assets/textures/" + file
    if not FileAccess.file_exists(path): path = "res://" + file
    var img := Image.load_from_file(ProjectSettings.globalize_path(path))
    return ImageTexture.create_from_image(img) if img != null else null

func _city_material() -> Material:
    var wall := _texture("Texture/T_Plaster_BaseColor.png") # Brett plaster base, 2026-12-16; custom tint shader has no Normal/ORM slots
    var roof := _texture("nomadz-hub-roof.png")
    var road := _texture("nomadz-hub-rock.png")
    if wall == null or roof == null or road == null:
        var m := StandardMaterial3D.new()
        m.vertex_color_use_as_albedo = true; m.roughness = 0.95
        m.cull_mode = BaseMaterial3D.CULL_DISABLED
        return m
    var sh := Shader.new()
    sh.code = "shader_type spatial;\nrender_mode cull_disabled;\nuniform sampler2D wall_tex : repeat_enable, filter_nearest_mipmap;\nuniform sampler2D roof_tex : repeat_enable, filter_nearest_mipmap;\nuniform sampler2D road_tex : repeat_enable, filter_nearest_mipmap;\nvarying vec3 tint;\nvoid vertex() { tint = COLOR.rgb; }\nvoid fragment() { vec3 col; if (tint.r > 0.5) { col = texture(wall_tex, UV).rgb * tint * 1.2; } else if (tint.r > 0.23) { col = texture(roof_tex, UV).rgb; } else { col = texture(road_tex, UV).rgb * vec3(0.36, 0.35, 0.42); } ALBEDO = col; ROUGHNESS = 0.95; }\n"
    var sm := ShaderMaterial.new(); sm.shader = sh
    sm.set_shader_parameter("wall_tex", wall)
    sm.set_shader_parameter("roof_tex", roof)
    sm.set_shader_parameter("road_tex", road)
    return sm

func _ready() -> void:
    _build()

func _notification(what: int) -> void:
    if what == NOTIFICATION_EDITOR_PRE_SAVE:
        mesh = null
        material_override = null
    elif what == NOTIFICATION_EDITOR_POST_SAVE:
        _build()

func _v(i: int, j: int) -> float:
    return lerpf(-3.0, 14.0, _img.get_pixel(mini(clampi(i, 0, _nx - 1) * STEP, _img.get_width() - 1), mini(clampi(j, 0, _nz - 1) * STEP, _img.get_height() - 1)).r) # true metres, HEIGHT_SCALE 1.0 in norfolk_graybox.gd

func _ground(x: float, z: float) -> float:
    # Match the terrain MESH vertices (bilinear), not raw DEM pixels:
    # the DEM has rooftop/tree spikes that made buildings float. Pixel
    # space, same last-pixel grid as norfolk_graybox.gd (2026-12-16);
    # the final grid cell can be narrower than STEP.
    var px := clampf((x + W / 2.0) / W * float(_img.get_width() - 1), 0.0, float(_img.get_width() - 1))
    var pz := clampf((z + D / 2.0) / D * float(_img.get_height() - 1), 0.0, float(_img.get_height() - 1))
    var i := mini(int(px / float(STEP)), _nx - 2)
    var j := mini(int(pz / float(STEP)), _nz - 2)
    var x0 := float(i * STEP); var x1 := float(mini((i + 1) * STEP, _img.get_width() - 1))
    var z0 := float(j * STEP); var z1 := float(mini((j + 1) * STEP, _img.get_height() - 1))
    var a := (px - x0) / maxf(x1 - x0, 0.001)
    var b := (pz - z0) / maxf(z1 - z0, 0.001)
    return lerpf(lerpf(_v(i,j), _v(i+1,j), a), lerpf(_v(i,j+1), _v(i+1,j+1), a), b)

func _tri(st: SurfaceTool, c: Color, n: Vector3, a: Vector3, b: Vector3, d: Vector3, uvs: Array) -> void:
    st.set_color(c); st.set_normal(n)
    var pts := [a, b, d]
    for k in 3:
        st.set_uv(uvs[k]); st.add_vertex(pts[k])

func _build() -> void:
    var base_path := "res://assets/norfolk/" if FileAccess.file_exists("res://assets/norfolk/" + city_file) else "res://"
    _img = Image.load_from_file(ProjectSettings.globalize_path(base_path + heightmap_file))
    var eff_step: int = maxi(STEP, 12) if Engine.is_editor_hint() else STEP
    _nx = int(ceil(float(_img.get_width() - 1) / float(eff_step))) + 1 if _img != null else 0
    _nz = int(ceil(float(_img.get_height() - 1) / float(eff_step))) + 1 if _img != null else 0
    var f := FileAccess.open(base_path + city_file, FileAccess.READ)
    if _img == null or _nx < 2 or _nz < 2 or f == null:
        push_error("Bayview city data missing or heightmap too small")
        return
    var parsed: Variant = JSON.parse_string(f.get_as_text())
    if not (parsed is Dictionary) or not parsed.has("buildings") or not parsed.has("streets"):
        push_error("Bayview city JSON invalid or malformed: %s" % (base_path + city_file))
        return
    var data: Dictionary = parsed
    var st := SurfaceTool.new()
    if st == null:
        return
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var walls := [Color(0.72,0.66,0.58), Color(0.62,0.58,0.55), Color(0.78,0.70,0.60), Color(0.58,0.55,0.58), Color(0.70,0.60,0.52)]
    var i := 0
    var roofed := 0; var min_exposed := 1e9; var max_grade_range := 0.0
    var ed_only := Engine.is_editor_hint()
    var ed_center := Vector2(-position.x, -300.0 - position.z)
    for b in data.buildings:
        i += 1
        var pts: Array = b[1]
        if ed_only and not pts.is_empty():
            if Vector2(pts[0][0], pts[0][1]).distance_to(ed_center) > 900.0:
                continue
        var poly := PackedVector2Array()
        var g_min := 1e9; var g_max := -1e9
        for q in pts:
            poly.append(Vector2(q[0], q[1]))
            var gy := _ground(q[0], q[1]); g_min = minf(g_min, gy); g_max = maxf(g_max, gy)
        for k in poly.size(): # edge grade, not vertices only (long walls)
            var e0 := poly[k]
            var e1 := poly[(k + 1) % poly.size()]
            var n := maxi(1, int(ceil(e0.distance_to(e1) / 8.0)))
            for m in range(1, n):
                var q2 := e0.lerp(e1, float(m) / float(n))
                var gy2 := _ground(q2.x, q2.y); g_min = minf(g_min, gy2); g_max = maxf(g_max, gy2)
        var base := g_min - 1.2
        var top := g_max + float(b[0]) # full data height above high grade
        min_exposed = minf(min_exposed, top - g_max)
        max_grade_range = maxf(max_grade_range, g_max - g_min)
        var c: Color = walls[i % walls.size()]
        for k in poly.size():
            var a2 := poly[k]
            var b2 := poly[(k + 1) % poly.size()]
            var e := (b2 - a2).normalized()
            var n := Vector3(e.y, 0, -e.x)
            var a := Vector3(a2.x, base, a2.y); var bb := Vector3(b2.x, base, b2.y)
            var at := Vector3(a2.x, top, a2.y); var bt := Vector3(b2.x, top, b2.y)
            var u := a2.distance_to(b2) / 4.0; var vv := (top - base) / 4.0
            _tri(st, c, n, a, bb, bt, [Vector2(0, vv), Vector2(u, vv), Vector2(u, 0)])
            _tri(st, c, n, a, bt, at, [Vector2(0, vv), Vector2(u, 0), Vector2(0, 0)])
        var idx := Geometry2D.triangulate_polygon(poly)
        if idx.size() >= 3: roofed += 1
        for k in range(0, idx.size(), 3):
            var v := []; var uv := []
            for j in 3:
                var q := poly[idx[k + j]]
                v.append(Vector3(q.x, top, q.y)); uv.append(q / 4.0)
            _tri(st, Color(0.30,0.28,0.30), Vector3.UP, v[0], v[1], v[2], uv)
    for s in data.streets:
        var hw := float(s[0]) / 2.0
        var pts: Array = s[1]
        if ed_only and not pts.is_empty():
            if Vector2(pts[0][0], pts[0][1]).distance_to(ed_center) > 900.0:
                continue
        for k in pts.size() - 1:
            var a2 := Vector2(pts[k][0], pts[k][1])
            var b2 := Vector2(pts[k+1][0], pts[k+1][1])
            if a2.distance_to(b2) < 0.1: continue
            var side := (b2 - a2).normalized().orthogonal() * hw
            var v := []; var uv := []
            for q in [a2 - side, a2 + side, b2 + side, b2 - side]:
                v.append(Vector3(q.x, _ground(q.x, q.y) + 0.25, q.y)); uv.append(q / 5.0)
            _tri(st, Color(0.16,0.16,0.18), Vector3.UP, v[0], v[1], v[2], [uv[0], uv[1], uv[2]])
            _tri(st, Color(0.16,0.16,0.18), Vector3.UP, v[0], v[2], v[3], [uv[0], uv[2], uv[3]])
    mesh = st.commit()
    build_stats = {"buildings": data.buildings.size(), "streets": data.streets.size(),
        "roofed": roofed, "min_exposed_m": min_exposed,
        "max_grade_range_m": max_grade_range, "aabb": mesh.get_aabb(),
        "surfaces": mesh.get_surface_count()}
    material_override = _city_material()
