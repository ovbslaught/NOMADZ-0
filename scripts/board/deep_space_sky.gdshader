shader_type sky;
// NOMADZ-0 deep-space sky: procedural starfield + nebula. Zero textures, runs on a potato.
// Usage: new Sky resource -> Sky Material = this shader -> assign to WorldEnvironment.

uniform vec3 space_color : source_color = vec3(0.015, 0.008, 0.045);
uniform vec3 nebula_color_a : source_color = vec3(0.38, 0.1, 0.55);
uniform vec3 nebula_color_b : source_color = vec3(0.08, 0.18, 0.5);
uniform float star_density = 60.0;
uniform float twinkle_speed = 1.0;

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)),
			dot(p, vec3(269.5, 183.3, 246.1)),
			dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453123);
}

void sky() {
	vec3 dir = EYEDIR;

	// Nebula: two cheap sine-warped gradient bands, purple like the TV.
	float neb = sin(dir.x * 3.0 + sin(dir.y * 5.0) * 1.5) * 0.5 + 0.5;
	float neb2 = sin(dir.y * 4.0 + sin(dir.z * 6.0) * 2.0) * 0.5 + 0.5;
	vec3 col = space_color;
	col += nebula_color_a * neb * neb * 0.35;
	col += nebula_color_b * neb2 * neb2 * 0.30;

	// Stars: two hash-grid layers, ~8% of cells lit, per-star twinkle + tint.
	for (int i = 0; i < 2; i++) {
		float scale = star_density * (1.0 + float(i) * 0.7);
		vec3 g = dir * scale;
		vec3 id = floor(g);
		vec3 h = hash3(id);
		vec3 sp = (fract(g) - 0.5) - (h - 0.5) * 0.8;
		float d = length(sp);
		float twinkle = 0.75 + 0.25 * sin(TIME * twinkle_speed * (1.0 + h.x * 2.0) + h.y * 6.2831);
		float star = smoothstep(0.08, 0.0, d) * step(0.92, h.z) * twinkle;
		vec3 tint = mix(vec3(0.7, 0.8, 1.0), vec3(1.0, 0.85, 0.7), h.x);
		col += star * tint * (1.0 - float(i) * 0.4);
	}

	COLOR = col;
}
