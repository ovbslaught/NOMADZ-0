shader_type spatial;
// Procedural glitch wave (Brett 2026-12-10). No texture, no download:
// sine wave displacement + hashed row tears + scanlines, cyan/magenta.
render_mode unshaded, cull_disabled;
uniform vec4 color_a : source_color = vec4(0.05, 0.85, 1.0, 1.0);
uniform vec4 color_b : source_color = vec4(1.0, 0.2, 0.75, 1.0);
uniform float speed = 1.6;
uniform float wave_amp = 0.12;

float hash(float n) { return fract(sin(n) * 43758.5453123); }

void vertex() {
	VERTEX.z += sin(UV.y * 18.0 + TIME * speed * 2.0) * wave_amp
		+ sin(UV.x * 7.0 - TIME * speed) * wave_amp * 0.5;
}

void fragment() {
	float row = floor(UV.y * 42.0);
	float tear = step(0.82, hash(row + floor(TIME * 6.0) * 17.0));
	vec2 uv = UV;
	uv.x += tear * (hash(row * 3.1) - 0.5) * 0.22;
	float wave = 0.5 + 0.5 * sin((uv.x * 6.0 + uv.y * 14.0) * 3.14159 - TIME * speed * 3.0);
	float bands = smoothstep(0.35, 0.95, wave);
	float scan = 0.72 + 0.28 * sin(UV.y * 420.0);
	vec3 col = mix(color_a.rgb * 0.12, color_a.rgb, bands);
	col = mix(col, color_b.rgb, tear * 0.85 + smoothstep(0.88, 1.0, wave) * 0.5);
	float edge = smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x)
		* smoothstep(0.0, 0.05, UV.y) * smoothstep(1.0, 0.95, UV.y);
	ALBEDO = col * scan * 1.6;
	ALPHA = (0.25 + bands * 0.75) * edge;
}
