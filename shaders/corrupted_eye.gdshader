shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;

// THE EYE - the corrupted Helix Nebula (NGC 7293), NOMADZ-0, 2026-12-10.
// Own procedural shader, no image: red outer shell, teal iris filaments,
// the dying central star gone wrong - a black pupil in static. It stares.
// Glitch bands and static are the corruption, kept subtle; the pulse is
// slow, like breathing you are not supposed to hear.

uniform float corruption : hint_range(0.0, 1.0) = 0.55;
uniform float brightness : hint_range(0.0, 2.0) = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.13 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return v;
}

float ring(float r, float c, float w) {
	return exp(-pow((r - c) / w, 2.0));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	// Corruption glitch: rare thin bands shear sideways for a blink.
	float band = floor(p.y * 42.0);
	float tick = floor(TIME * 7.0);
	float g = hash(vec2(band, tick));
	if (g > 1.0 - 0.06 * corruption) {
		p.x += (g - 0.97) * 3.0 * corruption;
	}
	float pulse = 1.0 + 0.025 * sin(TIME * 0.45);
	p *= pulse;
	// Helix is not a perfect circle from here: slightly tilted ellipse.
	vec2 q = vec2(p.x * 0.94 + p.y * 0.10, p.y * 1.08 - p.x * 0.06);
	float r = length(q);
	float ang = atan(q.y, q.x);
	float clouds = fbm(q * 3.2 + vec2(TIME * 0.008, 0.0));
	float clouds2 = fbm(q * 8.0 - vec2(0.0, TIME * 0.006));
	float rr = r + (clouds - 0.5) * 0.16;  // ragged nebula edges

	// Iris filaments radiating from the pupil.
	float fil = 0.5 + 0.5 * sin(ang * 90.0 + clouds2 * 14.0 + r * 9.0);
	fil = pow(fil, 2.5);
	float fil2 = pow(0.5 + 0.5 * sin(ang * 37.0 - clouds * 10.0), 3.0);

	vec3 col = vec3(0.0);
	float alpha = 0.0;

	// Faint outer halo, cold.
	float halo = exp(-pow(rr / 0.98, 2.0)) * 0.20;
	col += vec3(0.10, 0.16, 0.30) * halo;
	alpha += halo * 0.7;

	// Red outer shell of the Helix, blood-dark where corrupted.
	float shell = ring(rr, 0.82, 0.13) * (0.45 + 0.85 * clouds2);
	float shell2 = ring(rr, 0.68, 0.07) * (0.3 + 0.7 * clouds);
	col += vec3(0.62, 0.10, 0.12) * shell + vec3(0.85, 0.24, 0.14) * shell2;
	alpha += clamp(shell + shell2, 0.0, 1.0);

	// Teal iris.
	float iris = smoothstep(0.72, 0.55, rr) * smoothstep(0.10, 0.24, rr);
	vec3 iris_col = mix(vec3(0.02, 0.22, 0.30), vec3(0.10, 0.85, 0.82),
			clamp(fil * 0.85 + fil2 * 0.45 + clouds2 * 0.35, 0.0, 1.0));
	iris_col = mix(iris_col, vec3(0.35, 0.55, 1.0), ring(rr, 0.38, 0.10) * 0.6);
	// Corruption veins: dark red cracks crawling in from the rim.
	float veins = smoothstep(0.62, 0.78, fbm(vec2(ang * 3.0, r * 5.0 - TIME * 0.01)))
			* smoothstep(0.30, 0.70, rr) * corruption;
	iris_col = mix(iris_col, vec3(0.30, 0.02, 0.04), veins);
	col = mix(col, iris_col * (0.55 + 0.65 * clouds), iris);
	alpha = max(alpha, iris * 0.96);

	// Limbal ring, hard and wrong.
	float limb = ring(rr, 0.66, 0.022);
	col += vec3(0.2, 0.9, 0.95) * limb * 0.7;
	alpha = max(alpha, limb);

	// The pupil: black, vertical slit stretched, static inside it.
	vec2 pp = vec2(q.x * 1.55, q.y * 0.82);
	float pr = length(pp);
	float pupil = smoothstep(0.20, 0.155, pr + (clouds2 - 0.5) * 0.02);
	float stat = hash(floor(UV * 420.0) + tick * 13.0);
	vec3 pupil_col = vec3(0.005, 0.0, 0.01)
			+ vec3(0.35, 0.45, 0.55) * step(0.965, stat) * corruption
			+ vec3(0.6, 0.05, 0.08) * step(0.992, stat) * corruption;
	col = mix(col, pupil_col, pupil);
	alpha = max(alpha, pupil);

	// The dead central star: one cold point that should not still shine.
	float star = exp(-pow(r / 0.018, 2.0)) + exp(-pow(r / 0.07, 2.0)) * 0.25;
	col += vec3(0.75, 0.9, 1.0) * star * (0.8 + 0.2 * sin(TIME * 2.3));

	// Static dust across the whole eye, subtle.
	col += vec3(0.5) * step(0.997, hash(floor(UV * 600.0) + tick * 7.0))
			* corruption * alpha;

	alpha *= smoothstep(1.0, 0.92, r);
	ALBEDO = col * brightness;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
