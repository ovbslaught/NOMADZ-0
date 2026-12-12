shader_type sky;

// SolOS procedural night sky — hash-based starfield, nebula band, dusk horizon.
// No textures. The sky is the main world now.

uniform vec4 horizon_color : source_color = vec4(0.35, 0.10, 0.45, 1.0);
uniform vec4 zenith_color : source_color = vec4(0.01, 0.005, 0.05, 1.0);
uniform vec4 nebula_color : source_color = vec4(0.45, 0.15, 0.55, 1.0);
uniform float star_density = 1.0;
uniform float star_scale = 140.0;
uniform float sky_rotation = 0.0; // radians; animate slowly from GDScript if wanted

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 rot_y(vec3 d, float a) {
	float c = cos(a), s = sin(a);
	return vec3(c * d.x + s * d.z, d.y, -s * d.x + c * d.z);
}

void sky() {
	vec3 d = rot_y(normalize(EYEDIR), sky_rotation + TIME * 0.004);

	// dusk gradient: pink-purple horizon melting into deep-space zenith
	float h = clamp(d.y, -1.0, 1.0);
	vec3 col = mix(horizon_color.rgb, zenith_color.rgb, pow(clamp(h, 0.0, 1.0), 0.55));
	if (h < 0.0) {
		col = mix(horizon_color.rgb * 0.4, vec3(0.01, 0.005, 0.03), clamp(-h * 3.0, 0.0, 1.0));
	}

	// nebula band — a tilted smear of purple across the sky
	float band = exp(-pow(dot(d, normalize(vec3(0.35, 0.75, 0.45))), 2.0) * 6.0);
	float band_noise = hash13(floor(d * 24.0));
	col += nebula_color.rgb * band * (0.25 + 0.35 * band_noise) * smoothstep(-0.05, 0.25, d.y);

	// stars — one hash per sky cell, round points with twinkle
	vec3 g = d * star_scale;
	vec3 cell = floor(g);
	float s = hash13(cell);
	float thresh = 1.0 - 0.10 * star_density;
	if (s > thresh) {
		vec3 f = fract(g) - 0.5;
		float dist = length(f);
		float bright = smoothstep(0.28, 0.02, dist);
		float tw = 0.65 + 0.35 * sin(TIME * (1.5 + s * 5.0) + s * 61.0);
		float size_class = step(0.985, s); // rare big hero stars
		vec3 tint = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.9, 0.8), hash13(cell + 7.0));
		col += tint * bright * tw * (0.6 + size_class * 1.6) * smoothstep(-0.02, 0.2, d.y);
	}

	COLOR = col;
}
