shader_type canvas_item;

// NOMADZ-0 ASCII city post-process.
// Screen-space: quantizes the frame into glyph cells, maps each cell's
// luminance to a character from the glyph atlas, tints it with the cell color.
// Distance fog / glitch dissolve lives in the spatial version; this pass is
// the pure ASCII look. glitch_amount adds random row shifts for the
// parallel-universe flip; powers drive it from gameplay code.
//
// CORRUPTION MASK (AsciiCorruptionMask): when use_corruption_mask is true,
// the ASCII effect only lands where the mask texture is bright. The mask is
// a SubViewport render of just the corrupted meshes (flat grayscale, one
// brightness per building), so each building gets its own corruption
// strength. Where the mask is black the clean render stays untouched.
// mask_softness blurs the mask a few texels for soft patch edges;
// mask_edge_flicker makes pixels near a patch boundary shimmer over time.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D glyph_atlas : filter_nearest, repeat_disable;
uniform vec2 cell_size = vec2(8.0, 12.0);
uniform float glyph_count = 16.0;
uniform float ascii_strength = 1.0;
uniform float glitch_amount = 0.0;
uniform vec2 screen_size = vec2(1152.0, 648.0);
uniform bool use_corruption_mask = false;
uniform sampler2D corruption_mask : filter_linear, repeat_disable;
uniform float mask_softness = 1.0;
uniform float mask_edge_flicker = 0.25;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Mask value at this pixel, box-blurred a few texels so patch edges are
// soft instead of hard, with a time-varying shimmer right at the boundary
// (where the mask is mid-grey) so corruption flickers as it spreads.
float sample_corruption_mask(vec2 uv) {
	vec2 texel = mask_softness / screen_size;
	float m = texture(corruption_mask, uv).r;
	m += texture(corruption_mask, uv + vec2(texel.x, 0.0)).r;
	m += texture(corruption_mask, uv - vec2(texel.x, 0.0)).r;
	m += texture(corruption_mask, uv + vec2(0.0, texel.y)).r;
	m += texture(corruption_mask, uv - vec2(0.0, texel.y)).r;
	m *= 0.2;
	float edge = 1.0 - abs(m * 2.0 - 1.0);
	float flick = (hash12(floor(uv * screen_size) + vec2(floor(TIME * 6.0), 0.0)) - 0.5) * mask_edge_flicker * edge;
	return clamp(m + flick, 0.0, 1.0);
}

void fragment() {
	vec2 cell_px = cell_size / screen_size;
	vec2 cell_id = floor(SCREEN_UV / cell_px);
	vec2 cell_uv = fract(SCREEN_UV / cell_px);

	// Glitch: whole rows randomly shift sideways, driven by glitch_amount.
	float row_rand = hash12(vec2(floor(TIME * 8.0), cell_id.y));
	float shift = step(0.92, row_rand) * glitch_amount * 0.35;
	vec2 sample_uv = (cell_id + vec2(0.5 + shift, 0.5)) * cell_px;
	vec3 col = texture(screen_tex, sample_uv).rgb;

	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	float idx = floor(clamp(lum, 0.0, 0.999) * glyph_count);
	vec2 atlas_uv = vec2((idx + cell_uv.x) / glyph_count, cell_uv.y);
	float glyph = texture(glyph_atlas, atlas_uv).r;

	vec3 ascii_col = col * glyph;
	vec3 orig = texture(screen_tex, SCREEN_UV).rgb;
	// Global strength, scaled per-pixel by the corruption mask when enabled.
	// Mask off = the old whole-screen behavior, untouched.
	float strength = ascii_strength;
	if (use_corruption_mask) {
		strength = ascii_strength * sample_corruption_mask(SCREEN_UV);
	}
	COLOR = vec4(mix(orig, ascii_col, strength), 1.0);
}
