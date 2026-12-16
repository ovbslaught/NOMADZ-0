shader_type spatial;
// Ocean water for Norfolk / Chesapeake Bay. Cull disabled + semi-transparent
// so diving underwater lets you look back up into the Atomic-Age pink/peach sky.
render_mode blend_mix, cull_disabled, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.18, 0.72, 0.78, 1.0);
uniform vec4 deep_color : source_color = vec4(0.03, 0.24, 0.44, 1.0);
uniform float wave_height = 0.35;
uniform float wave_speed = 1.0;

void vertex() {
	vec3 p = VERTEX;
	float t = TIME * wave_speed;
	float w = sin(p.x * 0.25 + t * 1.3) * 0.5
		+ sin(p.z * 0.33 - t * 0.9) * 0.35
		+ sin((p.x + p.z) * 0.12 + t * 0.6) * 0.45;
	p.y += w * wave_height;
	VERTEX = p;
}

void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	vec3 retro_sheen = vec3(1.0, 0.52, 0.68);
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, fres * 0.75 + 0.2);
	col = mix(col, retro_sheen, fres * 0.35);
	ALBEDO = col;
	ALPHA = clamp(0.68 + fres * 0.28, 0.62, 0.95);
	ROUGHNESS = 0.12;
	SPECULAR = 0.75;
}
