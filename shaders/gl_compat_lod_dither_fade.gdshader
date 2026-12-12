shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float lod_fade : hint_range(0.0, 1.0) = 1.0;
uniform float dither_scale : hint_range(0.5, 4.0) = 1.0;
uniform sampler2D albedo_tex : source_color;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 albedo = texture(albedo_tex, UV);
	ALBEDO = albedo.rgb;
	ALPHA = albedo.a * lod_fade;

	// Ordered dither for LOD crossfade (Bayer 4x4)
	vec2 screen = FRAGCOORD.xy;
	float dither = fract(sin(dot(screen, vec2(12.9898, 78.233))) * 43758.5453);
	dither = (dither - 0.5) * dither_scale * 0.05;
	ALPHA += dither;
	ALPHA = clamp(ALPHA, 0.0, 1.0);

	if (ALPHA < 0.01) {
		discard;
	}
}
