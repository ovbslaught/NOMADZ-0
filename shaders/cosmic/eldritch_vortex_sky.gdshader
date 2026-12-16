shader_type sky;

// eldritch_vortex_sky.gdshader
// Procedural Retro-Future Psy-Fi / Cosmic Horror Skybox for NOMADZ-0.
// Generates an abyssal gravitational vortex and eldritch eye centered over the Chesapeake Bay.

uniform vec4 void_black : source_color = vec4(0.04, 0.01, 0.08, 1.0);     // Abyssal deep space
uniform vec4 eldritch_purple : source_color = vec4(0.32, 0.05, 0.48, 1.0); // Cosmic psychic energy
uniform vec4 neon_magenta : source_color = vec4(0.95, 0.12, 0.42, 1.0);    // Retro-future horizon fire
uniform vec4 psychic_cyan : source_color = vec4(0.0, 0.95, 0.85, 1.0);     // Bolide impact radiation
uniform vec4 eye_core_color : source_color = vec4(1.0, 0.85, 0.3, 1.0);    // Ancient celestial eye iris

uniform float vortex_speed : hint_range(0.01, 2.0) = 0.25;
uniform float pulse_frequency : hint_range(0.1, 5.0) = 1.2;
uniform float eye_scale : hint_range(0.1, 2.0) = 0.8;
uniform float celestial_glitch_intensity : hint_range(0.0, 1.0) = 0.15;

void sky() {
	vec3 dir = EYEDIR;
	float elevation = dir.y; // -1.0 to 1.0
	
	// 1. Base Abyssal Horizon Gradient
	float horizon_mix = clamp(elevation * 3.0, 0.0, 1.0);
	vec3 base_color = mix(neon_magenta.rgb, void_black.rgb, horizon_mix);
	
	if (elevation < 0.0) {
		// Ground-facing oceanic reflection
		COLOR = mix(neon_magenta.rgb * 0.4, void_black.rgb * 0.8, clamp(-elevation * 2.0, 0.0, 1.0));
		return;
	}
	
	// 2. Gravitational Vortex Coordinates
	// Center the vortex slightly north toward the Chesapeake impact crater
	vec2 vortex_center = vec2(0.0, 0.65);
	vec2 sky_coords = vec2(atan(dir.x, dir.z) / 3.14159, elevation);
	vec2 to_vortex = sky_coords - vortex_center;
	float dist_to_vortex = length(to_vortex);
	float angle = atan(to_vortex.y, to_vortex.x);
	
	// Swirling logarithmic spiral
	float swirl = angle + (dist_to_vortex * 12.0) - (TIME * vortex_speed);
	float arms = sin(swirl * 4.0) * 0.5 + 0.5;
	arms = pow(arms, 2.5);
	
	// Pulsating psychic resonance
	float pulse = sin(TIME * pulse_frequency) * 0.5 + 0.5;
	float glitch = sin(TIME * 30.0) * cos(sky_coords.y * 120.0) * celestial_glitch_intensity;
	
	// 3. Ancient Celestial Eye at Vortex Center
	float eye_dist = dist_to_vortex / eye_scale;
	float eye_iris = smoothstep(0.18, 0.08, eye_dist);
	float eye_pupil = smoothstep(0.06, 0.02, eye_dist);
	float eye_ring = smoothstep(0.25, 0.18, eye_dist) - smoothstep(0.18, 0.12, eye_dist);
	
	// Combine Color Layers
	vec3 vortex_color = mix(eldritch_purple.rgb, psychic_cyan.rgb, arms * (0.6 + pulse * 0.4));
	vec3 final_sky = mix(base_color, vortex_color, clamp(1.0 - dist_to_vortex * 1.5, 0.0, 0.9));
	
	// Add Celestial Eye Glow
	final_sky = mix(final_sky, eye_core_color.rgb * (1.5 + glitch), eye_ring * 0.85);
	final_sky = mix(final_sky, psychic_cyan.rgb * 2.0, eye_iris);
	final_sky = mix(final_sky, void_black.rgb, eye_pupil);
	
	COLOR = final_sky;
}
