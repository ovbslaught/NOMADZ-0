@tool
extends MeshInstance3D
# Small in-world glitch-wave panel so the shader is visible, not just a file.
func _ready() -> void:
	if mesh: return
	var q := QuadMesh.new()
	q.size = Vector2(2.4, 3.0)
	q.subdivide_width = 24
	q.subdivide_depth = 32
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/glitch_wave.gdshader")
	q.material = m
	mesh = q
