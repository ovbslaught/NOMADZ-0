shader_type spatial;
// Ocean water for the shoreline scene. Stylized, not physical:
// three summed sine waves displace the surface in the vertex shader
// (needs a subdivided PlaneMesh), deep/shallow colours blend by
// fresnel in the fragment shader. Opaque on purpose — no transparency
// sorting surprises on the mobile renderer. Visual quality is a
// render-pass judgement, not a headless one; the autotest only checks
// the material exists and the mesh is subdivided.
render_mode specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.15, 0.55, 0.65, 1.0);
uniform vec4 deep_color : source_color = vec4(0.02, 0.25, 0.45, 1.0);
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
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec4 col = mix(deep_color, shallow_color, fres * 0.7 + 0.15);
	ALBEDO = col.rgb;
	ROUGHNESS = 0.15;
	SPECULAR = 0.6;
}
