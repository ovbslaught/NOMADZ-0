extends CanvasLayer
## Fever-Dream Retro Post-Process:
## - style_profile = "norfolk": Atomic Age x 80s Arcade neon outlines + voxel-pixel dither
## - style_profile = "arcade_25d": Animal Well HD-2D pixel-art lighting (480x270 pixel snap,
##   deep indigo/teal shadows, bioluminescent cyan/emerald/magenta pixel bloom, CRT scanlines)
## Press F8 to cycle modes.

@export var style_profile: String = "norfolk"

var _rect: ColorRect
var _mat: ShaderMaterial
var _mode: int = 0 # 0: Full Profile, 1: Outlines/Lighting Only, 2: Off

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
uniform float animal_well_mix : hint_range(0.0, 1.0) = 0.0;
uniform float scanline_strength : hint_range(0.0, 0.5) = 0.0;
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
	float edge_mask = smoothstep(0.18, 0.52, edge) * outline_strength;
	vec3 norfolk_neon = mix(vec3(0.15, 0.95, 1.0), vec3(1.0, 0.25, 0.78), clamp(uv.y * 1.4, 0.0, 1.0));
	vec3 well_neon = mix(vec3(0.12, 1.0, 0.84), vec3(0.85, 0.28, 1.0), clamp(uv.x * 1.2, 0.0, 1.0));
	vec3 neon_col = mix(norfolk_neon, well_neon, animal_well_mix);
	vec3 col = c0;
	if (animal_well_mix > 0.05) {
		// Animal Well HD-2D moody dark-indigo shadows + crisp bioluminescent pixel bloom
		float l0 = lum(col);
		vec3 shadow_tint = vec3(0.025, 0.045, 0.11);
		vec3 cool_mid = col * vec3(0.84, 0.96, 1.08);
		vec3 graded = mix(shadow_tint, pow(max(cool_mid, vec3(0.0)), vec3(1.22)) * 1.04, smoothstep(0.03, 0.90, l0));
		vec3 glow_acc = max(cx1 - vec3(0.74), vec3(0.0)) + max(cx2 - vec3(0.74), vec3(0.0))
			+ max(cy1 - vec3(0.74), vec3(0.0)) + max(cy2 - vec3(0.74), vec3(0.0));
		graded += glow_acc * vec3(0.35, 0.95, 0.92) * 0.34;
		float vig = 1.0 - smoothstep(0.42, 0.92, length(uv - 0.5));
		graded *= mix(0.62, 1.04, vig);
		col = mix(col, graded, animal_well_mix);
	}
	if (pixel_mix > 0.1) {
		ivec2 pc = ivec2(mod(uv * target_res, 4.0));
		float b = bayer4[pc.y * 4 + pc.x] - 0.5;
		col += b * (0.38 / color_levels);
		col = floor(clamp(col, 0.0, 1.0) * (color_levels - 1.0) + 0.5) / (color_levels - 1.0);
	}
	col = mix(col, neon_col, edge_mask * (0.36 + 0.16 * animal_well_mix));
	if (scanline_strength > 0.001) {
		float sl = 1.0 - scanline_strength * (0.5 + 0.5 * sin(SCREEN_UV.y * target_res.y * 3.14159 * 2.0));
		col *= sl;
	}
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
"""
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_rect.material = _mat
	add_child(_rect)
	_apply_mode()

func set_style_profile(profile: String) -> void:
	style_profile = profile
	_apply_mode()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		if (event as InputEventKey).physical_keycode == KEY_F8:
			_mode = (_mode + 1) % 3
			_apply_mode()

func _apply_mode() -> void:
	if _mat == null or _rect == null:
		return
	var is_well := (style_profile == "arcade_25d")
	match _mode:
		0:
			_rect.visible = true
			_mat.set_shader_parameter("target_res", Vector2(480.0, 270.0) if is_well else Vector2(768.0, 432.0))
			_mat.set_shader_parameter("pixel_mix", 0.94 if is_well else 0.85)
			_mat.set_shader_parameter("outline_strength", 1.05 if is_well else 0.95)
			_mat.set_shader_parameter("color_levels", 20.0 if is_well else 24.0)
			_mat.set_shader_parameter("animal_well_mix", 1.0 if is_well else 0.0)
			_mat.set_shader_parameter("scanline_strength", 0.14 if is_well else 0.0)
		1:
			_rect.visible = true
			_mat.set_shader_parameter("pixel_mix", 0.0)
			_mat.set_shader_parameter("outline_strength", 1.1)
			_mat.set_shader_parameter("animal_well_mix", 0.75 if is_well else 0.0)
			_mat.set_shader_parameter("scanline_strength", 0.0)
		2:
			_rect.visible = false
