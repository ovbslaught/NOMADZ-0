shader_type spatial;
render_mode blend_add, depth_draw_opaque, cull_disabled, unshaded;

// atomic_radium_glow.gdshader
// Additive sine-pulsed radiation aura shader with Fresnel rim lighting for energy constructs.
// Engineered for GL Compatibility and Forward+ pipelines in NOMADZ-0.

group_uniforms RadiumRadiationColors;
uniform vec4 radium_color : source_color = vec4(0.223529, 1.0, 0.078431, 1.0); // #39FF14 Radium Phosphor Green
uniform vec4 core_color : source_color = vec4(0.0, 1.0, 1.0, 1.0);               // #00FFFF Neon Phosphor Cyan

group_uniforms PulseDynamics;
uniform float pulse_frequency : hint_range(0.1, 15.0) = 3.2;
uniform float pulse_min_intensity : hint_range(0.1, 2.0) = 0.65;
uniform float pulse_max_intensity : hint_range(0.5, 6.0) = 2.40;
uniform float wave_oscillation_speed : hint_range(0.0, 10.0) = 4.0;

group_uniforms FresnelAuraGeometry;
uniform float fresnel_exponent : hint_range(0.2, 8.0) = 2.8;
uniform float fresnel_bias : hint_range(0.0, 1.0) = 0.15;
uniform float vertex_expansion : hint_range(0.0, 0.2) = 0.035;

group_uniforms;

void vertex() {
	float vertex_wave = sin(TIME * wave_oscillation_speed + VERTEX.y * 4.0 + VERTEX.x * 2.0) * 0.5 + 0.5;
	VERTEX += NORMAL * (vertex_expansion * vertex_wave);
}

void fragment() {
	float normal_dot_view = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - normal_dot_view, fresnel_exponent);
	fresnel = clamp(fresnel + fresnel_bias, 0.0, 1.0);
	
	float pulse = sin(TIME * pulse_frequency) * 0.5 + 0.5;
	float current_intensity = mix(pulse_min_intensity, pulse_max_intensity, pulse);
	
	vec3 radiated_rgb = mix(core_color.rgb, radium_color.rgb, fresnel) * current_intensity * fresnel;
	float emission_alpha = clamp(fresnel * current_intensity * radium_color.a, 0.0, 1.0);
	
	ALBEDO = radiated_rgb;
	ALPHA = emission_alpha;
}
