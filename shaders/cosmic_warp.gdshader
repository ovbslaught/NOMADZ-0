shader_type spatial;
render_mode unshaded, blend_add, depth_draw_opaque, cull_disabled;

uniform vec4 warp_tint : source_color = vec4(0.2, 0.8, 1.0, 1.0);
uniform float warp_intensity : hint_range(0.0, 5.0) = 1.0;
uniform float speed : hint_range(0.0, 10.0) = 3.5;
uniform sampler2D noise_texture;

void vertex() {
	// Stretch vertices backward along flight velocity axis Z when warping
	VERTEX.z -= sin(TIME * speed + VERTEX.x) * warp_intensity * 0.4;
}

void fragment() {
	vec2 uv_offset = UV + vec2(0.0, -TIME * speed * 0.2);
	float alpha = smoothstep(0.1, 0.9, sin(uv_offset.y * 30.0) * 0.5 + 0.5);
	ALBEDO = warp_tint.rgb * warp_intensity;
	ALPHA = alpha * warp_tint.a;
}
