shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 water_color : source_color = vec4(0.0, 0.12, 0.25, 0.9);
uniform float speed : hint_range(0.1, 5.0) = 1.0;
uniform float wave_height : hint_range(0.0, 2.0) = 0.5;

void vertex() {
	float t = TIME * speed;
	VERTEX.y += sin(VERTEX.x * 0.1 + t) * cos(VERTEX.z * 0.1 + t) * wave_height;
}

void fragment() {
	ALBEDO = water_color.rgb;
	ROUGHNESS = 0.1;
	METALLIC = 0.2;
}
