shader_type canvas_item;
render_mode unshaded;

// bayer_dither_palette.gdshader
// 4x4 Bayer ordered dithering canvas post-processing shader with 8-level quantization
// and color distance mapping to the canonical NOMADZ-0 Atomic Age palette.

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest, repeat_disable;
uniform int quantization_levels : hint_range(2, 32) = 8;
uniform float dither_intensity : hint_range(0.0, 1.0) = 0.35;
uniform float dither_scale : hint_range(1.0, 8.0) = 1.0;
uniform float palette_mix : hint_range(0.0, 1.0) = 1.0;

// Canonical Atomic Age Palette Definitions:
// Neon Phosphor Cyan:      #00FFFF -> vec3(0.0, 1.0, 1.0)
// Hot Plasma Magenta:      #FF00FF -> vec3(1.0, 0.0, 1.0)
// Atomic Radiation Yellow: #FFFF00 -> vec3(1.0, 1.0, 0.0)
// Deep Space Navy:         #000080 -> vec3(0.0, 0.0, 0.50196)
// Radium Phosphor Green:   #39FF14 -> vec3(0.22353, 1.0, 0.07843)
// Uridium Amber:           #FFB300 -> vec3(1.0, 0.70196, 0.0)
// Deep Space Void Black:   #000000 -> vec3(0.0, 0.0, 0.0)

const int PALETTE_SIZE = 7;
const vec3 ATOMIC_PALETTE[PALETTE_SIZE] = vec3[PALETTE_SIZE](
	vec3(0.0, 0.0, 0.0),                           // Void Black
	vec3(0.0, 0.0, 0.50196078431),                 // Deep Space Navy (#000080)
	vec3(0.22352941176, 1.0, 0.07843137254),       // Radium Phosphor Green (#39FF14)
	vec3(0.0, 1.0, 1.0),                           // Neon Phosphor Cyan (#00FFFF)
	vec3(1.0, 0.0, 1.0),                           // Hot Plasma Magenta (#FF00FF)
	vec3(1.0, 0.70196078431, 0.0),                 // Uridium Amber (#FFB300)
	vec3(1.0, 1.0, 0.0)                            // Atomic Radiation Yellow (#FFFF00)
);

// Standard 4x4 Bayer Matrix
float get_bayer_4x4(vec2 coord) {
	int x = int(mod(coord.x / dither_scale, 4.0));
	int y = int(mod(coord.y / dither_scale, 4.0));
	int idx = y * 4 + x;
	
	const float bayer_matrix[16] = float[16](
		 0.0 / 16.0,  8.0 / 16.0,  2.0 / 16.0, 10.0 / 16.0,
		12.0 / 16.0,  4.0 / 16.0, 14.0 / 16.0,  6.0 / 16.0,
		 3.0 / 16.0, 11.0 / 16.0,  1.0 / 16.0,  9.0 / 16.0,
		15.0 / 16.0,  7.0 / 16.0, 13.0 / 16.0,  5.0 / 16.0
	);
	return bayer_matrix[idx] - 0.5;
}

vec3 map_to_atomic_palette(vec3 color) {
	vec3 closest_color = ATOMIC_PALETTE[0];
	float min_dist = 100000.0;
	
	// Perceptually weighted Euclidean color distance (Luminance preservation)
	const vec3 luma_weights = vec3(0.299, 0.587, 0.114);
	
	for (int i = 0; i < PALETTE_SIZE; i++) {
		vec3 delta = color - ATOMIC_PALETTE[i];
		float dist = dot(delta * delta, luma_weights);
		if (dist < min_dist) {
			min_dist = dist;
			closest_color = ATOMIC_PALETTE[i];
		}
	}
	return closest_color;
}

void fragment() {
	vec4 base_color = texture(screen_texture, SCREEN_UV);
	float bayer_val = get_bayer_4x4(FRAGCOORD.xy);
	
	// Dither perturbation scaled by quantization step
	float step_size = 1.0 / float(quantization_levels - 1);
	vec3 perturbed = base_color.rgb + vec3(bayer_val * dither_intensity * step_size);
	
	// N-level color quantization (default 8 levels)
	vec3 quantized = floor(clamp(perturbed, vec3(0.0), vec3(1.0)) * float(quantization_levels - 1) + 0.5) / float(quantization_levels - 1);
	
	// Map quantized values into canonical Atomic Age palette
	vec3 palette_color = map_to_atomic_palette(quantized);
	
	COLOR = vec4(mix(quantized, palette_color, palette_mix), base_color.a);
}
