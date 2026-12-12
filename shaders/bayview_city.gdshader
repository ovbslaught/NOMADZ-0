shader_type spatial;
// Bayview city dress (2026-12-10 slice 4). PROCEDURAL, not a photo
// texture: no provenanced facade/asphalt texture was on disk in the
// project, so nothing unknown was wired in. One merged mesh, classified
// by the builder's own vertex colours (bayview_city.gd: walls r >= 0.58,
// roofs 0.30, streets 0.16). UVs are rebuilt in real_scenes.gd from the
// same JSON the builder used: walls u = metres around the footprint
// (+ a per-building offset), v = metres above that building's ground;
// roofs uv = data x/z; streets u = -1..1 across, v = metres along.
// Fever pink/peach palette kept; fog stays on (engine default).
render_mode cull_disabled;

varying vec3 tint;

void vertex() {
	tint = COLOR.rgb;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float band(float v, float a, float b) {
	return step(a, v) * step(v, b);
}

void fragment() {
	vec3 col = tint;
	vec3 glow = vec3(0.0);
	float rough = 0.95;
	if (tint.r > 0.5) {
		// ---- building wall: builder tint, warmed toward fever peach
		col = tint * vec3(1.08, 0.97, 0.93);
		float siding = fract(UV.y / 0.28);
		col *= 0.93 + 0.07 * smoothstep(0.0, 0.18, siding);
		col *= 0.96 + 0.08 * hash21(floor(UV * vec2(0.7, 1.4)));
		if (UV.y < 0.35) {
			col = vec3(0.32, 0.27, 0.29); // foundation
		}
		if (UV.y > 4.72) {
			col = vec3(0.88, 0.80, 0.76); // eave trim (buildings are 5 m)
		}
		// Windows: 2.2 m bays, two floors, cream frame + dark teal glass,
		// some warm-lit. Cut at corners sometimes - honest low-poly dress,
		// not a surveyed facade.
		float cell = floor(UV.x / 2.2);
		float cx = fract(UV.x / 2.2);
		float row = UV.y < 2.7 ? 0.0 : 1.0;
		float wy = UV.y - row * 2.2; // glass 1.05..2.25 and 3.25..4.45
		float frame = band(cx, 0.30, 0.70) * band(wy, 0.98, 2.32);
		float glass = band(cx, 0.35, 0.65) * band(wy, 1.05, 2.25);
		col = mix(col, vec3(0.90, 0.85, 0.80), frame);
		float lit = step(0.76, hash21(vec2(cell, row * 17.0 + 3.0)));
		vec3 glass_col = mix(vec3(0.05, 0.13, 0.18), vec3(0.35, 0.22, 0.28),
				clamp((wy - 1.05) / 1.2, 0.0, 1.0));
		glass_col = mix(glass_col, vec3(0.95, 0.62, 0.30), lit);
		col = mix(col, glass_col, glass);
		glow = vec3(0.95, 0.55, 0.22) * glass * lit * 0.45;
		float mullion = glass * max(band(cx, 0.49, 0.51), band(wy, 1.62, 1.68));
		col = mix(col, vec3(0.85, 0.80, 0.75), mullion);
		rough = mix(rough, 0.35, glass);
	} else if (tint.r > 0.23) {
		// ---- roof: dark plum shingles
		col = vec3(0.24, 0.18, 0.22);
		float rows = fract(UV.y / 0.35);
		col *= 0.82 + 0.18 * smoothstep(0.0, 0.25, rows);
		col *= 0.90 + 0.20 * hash21(floor(UV * vec2(1.2, 2.8)));
	} else {
		// ---- street: asphalt, faded centre dashes, edge lines
		col = vec3(0.13, 0.13, 0.17);
		col *= 0.88 + 0.24 * hash21(floor(vec2(UV.x * 60.0, UV.y * 6.0)));
		col *= 0.92 + 0.16 * hash21(floor(vec2(UV.x * 3.0, UV.y * 0.15)));
		float dash = band(abs(UV.x), 0.0, 0.026) * step(fract(UV.y / 6.0), 0.45);
		col = mix(col, vec3(0.80, 0.62, 0.24), dash * 0.85);
		float edge = band(abs(abs(UV.x) - 0.92), 0.0, 0.018);
		col = mix(col, vec3(0.72, 0.70, 0.68), edge * 0.7);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	EMISSION = glow;
}
