shader_type canvas_item;
render_mode unshaded;

// atomic_crt_scanlines.gdshader
// Production CRT post-processing shader for NOMADZ-0 featuring:
// - Cylindrical CRT barrel curvature
// - RGB phosphor dot mask (aperture grille simulation)
// - 360-line rasterization
// - Radial chromatic aberration
// - Subtle vertical scanline sweep beam
// - Smooth physical glass vignette

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;

@export_group("Barrel Distortion")
uniform vec2 barrel_curvature = vec2(3.2, 3.8);
uniform float corner_roundness = 0.05;

@export_group("Raster & Scanlines")
uniform float raster_lines = 360.0;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.28;
uniform float scanline_sweep_speed : hint_range(0.0, 5.0) = 0.85;
uniform float scanline_sweep_intensity : hint_range(0.0, 0.5) = 0.06;

@export_group("Phosphor Mask")
uniform float phosphor_mask_strength : hint_range(0.0, 1.0) = 0.22;
uniform float phosphor_darkness : hint_range(0.0, 1.0) = 0.65;

@export_group("Chromatic Aberration")
uniform float chromatic_aberration : hint_range(0.0, 5.0) = 1.4;

@export_group("Vignette & Bezel")
uniform float vignette_power : hint_range(0.05, 1.0) = 0.25;
uniform float bezel_darkness : hint_range(0.0, 1.0) = 1.0;

// Cylindrical barrel distortion mapping
vec2 apply_barrel_distortion(vec2 uv, vec2 curve) {
	vec2 st = uv * 2.0 - 1.0;
	vec2 offset = abs(st.yx) / curve;
	st = st + st * offset * offset;
	return st * 0.5 + 0.5;
}

void fragment() {
	vec2 curved_uv = apply_barrel_distortion(SCREEN_UV, barrel_curvature);
	
	// Blackout out-of-bounds screen areas outside physical CRT tube
	if (curved_uv.x < 0.0 || curved_uv.x > 1.0 || curved_uv.y < 0.0 || curved_uv.y > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
		return;
	}
	
	// Chromatic aberration directed radially from screen center
	vec2 center_dir = curved_uv - vec2(0.5);
	float dist_sq = dot(center_dir, center_dir);
	vec2 ab_offset = center_dir * (chromatic_aberration * 0.006 * dist_sq);
	
	float r_channel = texture(screen_texture, curved_uv + ab_offset).r;
	float g_channel = texture(screen_texture, curved_uv).g;
	float b_channel = texture(screen_texture, curved_uv - ab_offset).b;
	vec3 color = vec3(r_channel, g_channel, b_channel);
	
	// 360-line rasterization
	const float PI = 3.14159265359;
	float raster_phase = curved_uv.y * raster_lines * 2.0 * PI;
	float scanline = sin(raster_phase) * 0.5 + 0.5;
	float raster_mod = mix(1.0, scanline, scanline_strength);
	
	// Subtle vertical scanline sweep beam
	float sweep_wave = sin(curved_uv.y * 3.0 - TIME * scanline_sweep_speed * 2.0 * PI) * 0.5 + 0.5;
	float sweep_mod = 1.0 + (sweep_wave - 0.5) * scanline_sweep_intensity;
	
	color *= (raster_mod * sweep_mod);
	
	// RGB Phosphor Aperture Grille / Dot Mask
	int pixel_x = int(FRAGCOORD.x);
	int triad = pixel_x % 3;
	vec3 mask = vec3(phosphor_darkness);
	if (triad == 0) {
		mask.r = 1.0;
	} else if (triad == 1) {
		mask.g = 1.0;
	} else {
		mask.b = 1.0;
	}
	color *= mix(vec3(1.0), mask, phosphor_mask_strength);
	
	// Curved tube vignette
	vec2 vig_coord = curved_uv * (vec2(1.0) - curved_uv.yx);
	float vig = vig_coord.x * vig_coord.y * 15.0;
	vig = clamp(pow(vig, vignette_power), 0.0, 1.0);
	color *= vig;
	
	COLOR = vec4(color, 1.0);
}
