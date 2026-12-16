extends CanvasLayer
## Fever-Dream Retro Post-Process (Atomic Age x 80s Arcade):
## Screen-space Sobel neon edge outlines (cyan/hot-magenta/peach) +
## subtle voxel-pixel grid quantization & 4x4 Bayer dither so real GIS Norfolk
## feels like reality turned into surreal voxel pixels. Press F8 to cycle modes.

var _rect: ColorRect
var _mat: ShaderMaterial
var _mode: int = 0 # 0: Neon Outlines + Voxel Pixel, 1: Neon Outlines Only, 2: Off

func _ready() -> void:
	layer = 4
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform vec2 target_res = vec2(768.0, 432.0);
uniform float pixel_mix : hint_range(0.0, 1.0) = 0.85;
uniform float outline_strength : hint_range(0.0, 2.0) = 0.95;
uniform float color_levels = 24.0;
const float bayer4[16] = float[16](
	0.0/16.0,  8.0/16.0,  2.0/16.0, 10.0/16.0,
	12.0/16.0, 4.0/16.0, 14.0/16.0,  6.0/16.0,
	3.0/16.0, 11.0/16.0,  1.0/16.0,  9.0/16.0,
	15.0/16.0, 7.0/16.0, 13.0/16.0,  5.0/16.0
);
float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
void fragment() {
	vec2 q_uv = floor(SCREEN_UV * target_res) / target_res;
	vec2 uv = mix(SCREEN_UV, q_uv, pixel_mix);
	vec2 px = 1.0 / target_res;
	vec3 c0 = texture(screen_texture, uv).rgb;
	vec3 cx1 = texture(screen_texture, uv + vec2(px.x, 0.0)).rgb;
	vec3 cx2 = texture(screen_texture, uv - vec2(px.x, 0.0)).rgb;
	vec3 cy1 = texture(screen_texture, uv + vec2(0.0, px.y)).rgb;
	vec3 cy2 = texture(screen_texture, uv - vec2(0.0, px.y)).rgb;
	float gx = lum(cx1) - lum(cx2);
	float gy = lum(cy1) - lum(cy2);
	float edge = clamp(sqrt(gx * gx + gy * gy) * 3.2, 0.0, 1.0);
	float edge_mask = smoothstep(0.20, 0.55, edge) * outline_strength;
	// Atomic Age cyan <-> hot-magenta neon outline blend
	vec3 neon_col = mix(vec3(0.15, 0.95, 1.0), vec3(1.0, 0.25, 0.78), clamp(uv.y * 1.4, 0.0, 1.0));
	vec3 col = c0;
	if (pixel_mix > 0.1) {
		ivec2 pc = ivec2(mod(uv * target_res, 4.0));
		float b = bayer4[pc.y * 4 + pc.x] - 0.5;
		col += b * (0.35 / color_levels);
		col = floor(clamp(col, 0.0, 1.0) * (color_levels - 1.0) + 0.5) / (color_levels - 1.0);
	}
	col = mix(col, neon_col, edge_mask * 0.42);
	COLOR = vec4(col, 1.0);
}
"""
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_rect.material = _mat
	add_child(_rect)
	_apply_mode()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		if (event as InputEventKey).physical_keycode == KEY_F8:
			_mode = (_mode + 1) % 3
			_apply_mode()

func _apply_mode() -> void:
	match _mode:
		0:
			_rect.visible = true
			_mat.set_shader_parameter("pixel_mix", 0.85)
			_mat.set_shader_parameter("outline_strength", 0.95)
		1:
			_rect.visible = true
			_mat.set_shader_parameter("pixel_mix", 0.0)
			_mat.set_shader_parameter("outline_strength", 1.1)
		2:
			_rect.visible = false
