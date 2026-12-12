shader_type spatial;
// NOMADZ pixel-real: one shader, two jobs.
//  use_texture=false -> vertex COLOR_0 mesh, posterised (low-poly body)
//  use_texture=true  -> avatar card, UV snapped to a pixel grid + posterised
// Same palette treatment on both is what makes the flat card sit on the mesh
// instead of looking pasted on. Skinning is handled by the engine.
render_mode cull_disabled, diffuse_lambert, specular_disabled, depth_prepass_alpha;

uniform bool use_texture = false;
uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform float pixel_cells = 110.0;   // card pixels across its height-ish; lower = chunkier
uniform float levels = 9.0;          // posterise steps per channel
uniform float opacity = 1.0;
uniform float saturation = 1.08;

void fragment() {
	vec4 c = COLOR;
	if (use_texture) {
		vec2 uv = (floor(UV * pixel_cells) + 0.5) / pixel_cells;
		c = texture(albedo_tex, uv);
	}
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = clamp(mix(vec3(g), c.rgb, saturation), 0.0, 1.0);
	c.rgb = floor(c.rgb * levels + 0.5) / levels;
	ALBEDO = c.rgb;
	ALPHA = c.a * opacity;
	// no alpha scissor: the card must be able to fade out at side angles
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
}
