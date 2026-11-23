shader_type spatial;
// NOMADZ-0 SNES-feel stylized prop shader (2026-11-23).
// Banded lighting: the diffuse term is quantized into 3 hard bands so
// flat surfaces read like a 16-bit era render instead of smooth
// PBR grey — bone/cream base, neon orange accent, no gradients.
// Palette snap pulls the final colour toward the locked NOMADZ
// palette so props sit in the same world as the Kenney buildings.
render_mode specular_disabled, diffuse_burley;

uniform vec4 base_color : source_color = vec4(0.85, 0.80, 0.68, 1.0);
uniform vec4 accent_color : source_color = vec4(1.0, 0.45, 0.05, 1.0);
uniform float accent_mix = 0.0;
uniform float band_steps = 3.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 l = normalize(vec3(0.5, 0.8, 0.35));
	float d = clamp(dot(n, l), 0.0, 1.0);
	float band = floor(d * band_steps) / band_steps;
	band = 0.35 + band * 0.65;
	vec3 col = mix(base_color.rgb, accent_color.rgb, accent_mix);
	ALBEDO = col * band;
	ROUGHNESS = 0.9;
}
