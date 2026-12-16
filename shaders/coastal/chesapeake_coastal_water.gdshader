shader_type spatial;
render_mode blend_mix, specular_toon, diffuse_toon;

uniform vec4 shallow_color : source_color = vec4(0.12, 0.45, 0.42, 0.85); // Chesapeake brackish green
uniform vec4 deep_color : source_color = vec4(0.04, 0.18, 0.32, 0.95);    // Bay channel navy
uniform vec4 foam_color : source_color = vec4(0.92, 0.96, 0.95, 0.90);

uniform float wave_speed : hint_range(0.1, 5.0) = 1.2;
uniform float wave_scale : hint_range(0.1, 10.0) = 2.0;
uniform float wave_height : hint_range(0.0, 1.0) = 0.15;
uniform float wave_steps : hint_range(2.0, 16.0) = 4.0;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

void vertex() {
	// Stepped voxel-style wave animation
	float time = TIME * wave_speed;
	float raw_wave = sin(VERTEX.x * wave_scale + time) * cos(VERTEX.z * wave_scale + time * 0.8);
	float stepped_wave = floor(raw_wave * wave_steps) / wave_steps;
	VERTEX.y += stepped_wave * wave_height;
}

void fragment() {
	// Simple stepped depth blend
	float NdotV = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float depth_factor = 1.0 - NdotV;
	float stepped_depth = floor(depth_factor * 4.0) / 4.0;
	
	vec3 water_rgb = mix(shallow_color.rgb, deep_color.rgb, stepped_depth);
	
	// Add shoreline / piling contact foam
	if (depth_factor < 0.15) {
		water_rgb = foam_color.rgb;
	}
	
	ALBEDO = water_rgb;
	ROUGHNESS = 0.15;
	METALLIC = 0.05;
	ALPHA = mix(shallow_color.a, deep_color.a, stepped_depth);
}
