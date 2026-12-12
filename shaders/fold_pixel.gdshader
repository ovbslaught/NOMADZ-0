// FOLD PIXEL - original NOMADZ shader, 2026-12-10. No third-party code.
// Half real, half not: this is a PER-MATERIAL look, not a full-screen
// filter. Put it on characters and props so they read as pixel people;
// leave trees, terrain and water on their normal materials so the world
// around them stays realistic. Near the fold plane the pixels tear,
// drift and glow rift-cyan; far from it the surface is clean pixel art.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec4 albedo_color : source_color = vec4(0.85, 0.9, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_nearest;
uniform float pixel_cells : hint_range(4.0, 256.0) = 48.0;   // UV grid, lower = chunkier
uniform float color_steps : hint_range(2.0, 32.0) = 7.0;     // posterize bands
uniform float vertex_snap : hint_range(0.0, 0.25) = 0.0;     // 0 = smooth mesh, >0 = PS1 wobble grid (metres)
uniform float fold_amount : hint_range(0.0, 1.0) = 0.65;     // 0 = plain pixels, 1 = full rift tear
uniform float fold_center_x = 0.0;                            // world X of the fold plane
uniform float fold_width : hint_range(0.1, 40.0) = 4.0;      // metres of influence either side
uniform float fold_speed : hint_range(0.0, 4.0) = 1.0;
uniform vec4 rift_color : source_color = vec4(0.2, 0.95, 1.0, 1.0);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;

varying float v_fold;      // 0 far from the fold, 1 on the plane
varying vec3 v_world;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world = world;
	float d = abs(world.x - fold_center_x);
	v_fold = clamp(1.0 - d / fold_width, 0.0, 1.0);
	v_fold = v_fold * v_fold * (3.0 - 2.0 * v_fold);

	if (vertex_snap > 0.001) {
		VERTEX = floor(VERTEX / vertex_snap + 0.5) * vertex_snap;
	}
	// Rift tear: stepped sideways slices, like the surface is being
	// read in scanlines and the fold keeps losing its place.
	float slice = floor(world.y * 6.0);
	float jitter = sin(slice * 12.9898 + floor(TIME * 6.0 * fold_speed) * 4.1414) * 43758.5453;
	jitter = fract(jitter) - 0.5;
	VERTEX.x += jitter * 0.35 * fold_amount * v_fold;
	VERTEX += NORMAL * sin(TIME * 2.0 * fold_speed + world.y * 3.0) * 0.03 * fold_amount * v_fold;
}

void fragment() {
	// Snap UV to the pixel grid; inside the fold the grid itself slips.
	vec2 uv = UV;
	uv.x += (fract(sin(floor(UV.y * pixel_cells) * 78.233) * 12543.21) - 0.5)
		* 0.08 * fold_amount * v_fold;
	vec2 snapped = (floor(uv * pixel_cells) + 0.5) / pixel_cells;
	vec4 tex = texture(albedo_texture, snapped);
	vec3 col = tex.rgb * albedo_color.rgb;

	// Posterize so light falls in hard pixel-art bands, not gradients.
	col = floor(col * color_steps + 0.5) / color_steps;

	// Checker dither in the shadows of the grid, cheap and readable.
	vec2 cell = floor(UV * pixel_cells);
	float checker = mod(cell.x + cell.y, 2.0);
	col *= 0.96 + 0.04 * checker;

	ALBEDO = col;
	ROUGHNESS = roughness_value;
	// Rift glow only where the fold actually touches this surface.
	EMISSION = rift_color.rgb * v_fold * fold_amount * 0.55
		* (0.75 + 0.25 * sin(TIME * 3.0 * fold_speed + v_world.y * 5.0));
	ALPHA = albedo_color.a * tex.a;
}
