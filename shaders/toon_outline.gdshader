// hub/shaders/toon_outline.gdshader — NOMADZ-0 island hub ink outline.
// Written fresh for this hub (2026-11-23). Inverted-hull pass: render the
// back faces pushed out along the normal, unshaded, in the outline color.
// Used as `next_pass` on the toon ShaderMaterial. Skinned meshes (the hero)
// are intentionally NOT given this pass — hull expansion on a skinned rig
// distorts at the joints — the hero gets toon shading only.
shader_type spatial;
render_mode cull_front, unshaded, depth_draw_never;

uniform vec4 outline_color : source_color = vec4(0.05, 0.05, 0.08, 1.0);
uniform float outline_width = 0.04;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
