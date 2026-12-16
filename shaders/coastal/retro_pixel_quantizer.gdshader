shader_type canvas_item;

// Screen-space texture
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;

// Virtual retro resolution settings
uniform vec2 target_resolution = vec2(480.0, 270.0);
uniform bool enable_pixelation = true;

// Color quantization (bit depth simulation)
// 16-bit RGB565 / retro palette: approx 16 to 32 levels per channel
uniform float color_levels : hint_range(4.0, 64.0) = 16.0;
uniform bool enable_dither = true;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.25;

// Bayer 4x4 Matrix
const float bayer4[16] = float[16](
	 0.0/16.0,  8.0/16.0,  2.0/16.0, 10.0/16.0,
	12.0/16.0,  4.0/16.0, 14.0/16.0,  6.0/16.0,
	 3.0/16.0, 11.0/16.0,  1.0/16.0,  9.0/16.0,
	15.0/16.0,  7.0/16.0, 13.0/16.0,  5.0/16.0
);

void fragment() {
	vec2 uv = SCREEN_UV;
	
	if (enable_pixelation) {
		// Snap continuous screen UV to target retro pixel grid
		uv = floor(uv * target_resolution) / target_resolution;
	}
	
	vec4 source_color = texture(screen_texture, uv);
	vec3 color = source_color.rgb;
	
	if (enable_dither) {
		// Calculate Bayer matrix index based on pixel coordinates
		ivec2 pixel_coord = ivec2(mod(uv * target_resolution, 4.0));
		int index = pixel_coord.y * 4 + pixel_coord.x;
		float bayer_val = bayer4[index] - 0.5;
		color += bayer_val * (dither_strength / color_levels);
	}
	
	// Posterize / quantize to discrete bit levels
	color = clamp(color, 0.0, 1.0);
	color = floor(color * (color_levels - 1.0) + 0.5) / (color_levels - 1.0);
	
	COLOR = vec4(color, source_color.a);
}
