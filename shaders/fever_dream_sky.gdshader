shader_type sky;

// NOMADZ fever dream sky, 2026-12-10. Atomic age x 80s arcade bleeding
// into cosmic horror: peach horizon, pink haze, dusty rose, hot magenta,
// plum zenith with quiet stars and a dark rift, one big striped sun.
// Palette sampled from Brett's sunset-city pins (fever-dream-sky.gpl):
//   zenith-plum #531962  dusty-rose #B4809B  hot-magenta #8F1658
//   sun-orange  #E62F00  peach       #FF9C57  sun-core white
//   pink fog    #E66A7A
// No textures. Deliberately NO TIME: a static sky lets Godot cache the
// sky cubemap instead of re-rendering it every frame (memory/perf).
// Toggle back: WorldEnvironment > Environment > Sky > Sky Material >
// Shader = res://shaders/star_sky.gdshader (purple nebula, untouched).

uniform vec4 zenith_plum : source_color = vec4(0.325490, 0.098039, 0.384314, 1.0);
uniform vec4 dusty_rose : source_color = vec4(0.705882, 0.501961, 0.607843, 1.0);
uniform vec4 hot_magenta : source_color = vec4(0.560784, 0.086275, 0.345098, 1.0);
uniform vec4 sun_orange : source_color = vec4(0.901961, 0.184314, 0.0, 1.0);
uniform vec4 peach_horizon : source_color = vec4(1.0, 0.611765, 0.341176, 1.0);
uniform vec4 sun_core : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 pink_fog : source_color = vec4(0.901961, 0.415686, 0.478431, 1.0);
// Direction TO the visual sun: low, ahead-left of the (0, 21.5, -300) spawn
// view (-Z), so the disc is in frame on load. The DirectionalLight angle is
// unchanged for readability; this is the painted sun, not the light rig.
uniform vec3 sun_direction = vec3(-0.38, 0.10, -0.92);
uniform float sun_size = 0.105;   // angular radius, radians (~6 deg, big)
uniform float star_strength = 0.55;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;

	// Fever gradient, bottom to top.
	vec3 col = peach_horizon.rgb;
	col = mix(col, pink_fog.rgb, smoothstep(0.0, 0.09, h));
	col = mix(col, dusty_rose.rgb, smoothstep(0.07, 0.24, h));
	col = mix(col, hot_magenta.rgb, smoothstep(0.22, 0.46, h));
	col = mix(col, zenith_plum.rgb, smoothstep(0.42, 0.78, h));
	if (h < 0.0) {
		// Under the horizon line: peach dies into plum dark, fast.
		col = mix(peach_horizon.rgb, zenith_plum.rgb * 0.35, clamp(-h * 6.0, 0.0, 1.0));
	}

	// Cosmic horror: a tilted dark rift smeared through the plum.
	float rift = exp(-pow(dot(d, normalize(vec3(0.35, 0.75, 0.45))), 2.0) * 7.0);
	float rift_noise = hash13(floor(d * 24.0));
	col = mix(col, zenith_plum.rgb * 0.30,
			rift * (0.35 + 0.40 * rift_noise) * smoothstep(0.18, 0.55, h));

	// Quiet stars, plum zone only. Static (see header).
	vec3 g = d * 140.0;
	vec3 cell = floor(g);
	float s = hash13(cell);
	if (s > 0.92) {
		float dist = length(fract(g) - 0.5);
		float bright = smoothstep(0.28, 0.02, dist);
		vec3 tint = mix(vec3(0.80, 0.86, 1.0), vec3(1.0, 0.88, 0.80), hash13(cell + 7.0));
		col += tint * bright * star_strength * smoothstep(0.30, 0.70, h);
	}

	// The sun: magenta bloom, orange halo, then the arcade disc.
	vec3 sd = normalize(sun_direction);
	float cosang = dot(d, sd);
	float bloom = pow(clamp(cosang, 0.0, 1.0), 6.0);
	col = mix(col, hot_magenta.rgb, bloom * 0.55 * smoothstep(-0.05, 0.10, h));
	float halo = pow(clamp(cosang, 0.0, 1.0), 40.0);
	col = mix(col, sun_orange.rgb, halo * 0.65);

	float ang = acos(clamp(cosang, -1.0, 1.0));
	float disc = smoothstep(sun_size, sun_size * 0.96, ang);
	if (disc > 0.001) {
		// White-hot core up top, orange at the rim and the base.
		float up = clamp((h - (sd.y - sun_size)) / (2.0 * sun_size), 0.0, 1.0);
		vec3 sun_col = mix(sun_orange.rgb, peach_horizon.rgb, smoothstep(0.0, 0.55, up));
		sun_col = mix(sun_col, sun_core.rgb, smoothstep(0.55, 1.0, up) * 0.85);
		// 80s arcade slits across the lower half, widening downward.
		float slit = step(mix(0.65, 0.15, up), fract(h * 55.0));
		float slits = mix(slit, 1.0, smoothstep(0.45, 0.60, up));
		col = mix(col, sun_col, disc * slits);
	}

	// Pink haze hugging the horizon line, all the way around. This is the
	// runtime-visible fog look: scripts/depth_fog.gd forces Environment
	// fog OFF above y = -12, so depth fog alone would never show up here.
	col = mix(col, pink_fog.rgb, exp(-abs(h) * 14.0) * 0.45);

	COLOR = col;
}
