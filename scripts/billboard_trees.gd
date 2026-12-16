@tool
extends Node3D
# 2.5HD BILLBOARD TREES/BUSHES (light slice) — one MultiMesh, one procedural
# painted sprite (no texture file), cylindrical-feel full billboard in a tiny
# shader (StandardMaterial billboard + MultiMesh is unreliable in Godot 4).
# Swap sprite_texture for one of Brett's painted trees later; same draw call.
@export var count := 240
@export var area := Vector2(70, 50)
@export var sprite_texture: Texture2D ## optional; empty = procedural sprite
@export var seed_value := 2013

const SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
uniform sampler2D sprite : source_color, filter_nearest;
void vertex() {
	mat4 mv = MODELVIEW_MATRIX;
	float sx = length(mv[0].xyz);
	float sy = length(mv[1].xyz);
	MODELVIEW_MATRIX = mat4(vec4(sx,0,0,0), vec4(0,sy,0,0), vec4(0,0,1,0), mv[3]);
	// Wind: tops sway, roots planted (Brett 2026-12-13).
	VERTEX.x += sin(TIME*1.4 + mv[3].x*0.35 + mv[3].z*0.2) * 0.06 * VERTEX.y;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec4 c = texture(sprite, UV);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
}
"""

func _ready() -> void:
	for c in get_children():
		if c.name.begins_with("Gen_"):
			remove_child(c)
			c.queue_free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.center_offset = Vector3(0, 0.5, 0) # pivot at ground
	var sh := Shader.new()
	sh.code = SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("sprite",
		sprite_texture if sprite_texture else _paint_tree())
	quad.material = sm
	mm.mesh = quad
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in count:
		var bush := i % 3 == 0
		var h := rng.randf_range(0.9, 1.6) if bush else rng.randf_range(3.5, 6.5)
		var pos := Vector3(rng.randf_range(-area.x, area.x) * 0.5, 0,
			rng.randf_range(-area.y, area.y) * 0.5)
		mm.set_instance_transform(i,
			Transform3D(Basis.from_scale(Vector3(h * 0.7, h, 1)), pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Gen_BillboardTrees"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

static func _paint_tree() -> ImageTexture:
	# 64x96 pixel tree: trunk + layered fever-dream canopy (teal/pink rim).
	var img := Image.create(64, 96, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for y in range(58, 96):
		for x in range(29, 35):
			img.set_pixel(x, y, Color(0.23, 0.14, 0.1))
	for i in 900:
		var a := rng.randf_range(0.0, TAU)
		var r := pow(rng.randf(), 0.6)
		var x := int(32.0 + cos(a) * r * 28.0)
		var y := int(32.0 + sin(a) * r * 30.0)
		if x < 1 or x > 62 or y < 1 or y > 94:
			continue
		var c := Color(0.05, 0.32, 0.28).lerp(Color(0.2, 0.65, 0.45), rng.randf())
		if r > 0.86 and sin(a) < -0.2:
			c = Color(1.0, 0.45, 0.65) # pink dusk rim
		for dy in 3:
			for dx in 3:
				img.set_pixel(x + dx - 1, y + dy - 1, c)
	return ImageTexture.create_from_image(img)
