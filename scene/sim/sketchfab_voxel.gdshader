shader_type spatial;
// NOMADZ-0 Sketchfab pixel/voxel treatment (Lane H, 2026-11-23).
// Three things in one material, applied per-surface over the real
// Sketchfab textures (the original albedo texture is passed in as a
// uniform by sketchfab_link.gd — nothing is re-textured by hand):
//   1. PIXELATION — UVs are quantized to pixel_steps cells, so the
//      model's own texture reads chunky / SNES-era.
//   2. BANDED LIGHT — diffuse is quantized into band_steps hard
//      bands, same fixed light dir as stylized_prop.gdshader.
//   3. VOXEL SNAP — vertices snap to a voxel_size grid in model
//      space (shared verts snap identically, so no cracks). 0.02 m
//      for characters, 0.05 m for the building. 0 disables it.
render_mode specular_disabled, diffuse_burley;

uniform sampler2D albedo_tex : source_color;
uniform vec4 flat_color : source_color = vec4(0.85, 0.80, 0.68, 1.0);
uniform float use_tex = 1.0;
uniform float pixel_steps = 48.0;
uniform float band_steps = 3.0;
uniform float voxel_size = 0.02;

void vertex() {
	if (voxel_size > 0.001) {
		VERTEX = floor(VERTEX / voxel_size + 0.5) * voxel_size;
	}
}

void fragment() {
	vec3 alb = flat_color.rgb;
	if (use_tex > 0.5) {
		vec2 quv = (floor(UV * pixel_steps) + 0.5) / pixel_steps;
		alb = texture(albedo_tex, quv).rgb;
	}
	vec3 n = normalize(NORMAL);
	vec3 l = normalize(vec3(0.5, 0.8, 0.35));
	float d = clamp(dot(n, l), 0.0, 1.0);
	float band = floor(d * band_steps) / band_steps;
	band = 0.35 + band * 0.65;
	ALBEDO = alb * band;
	ROUGHNESS = 0.9;
}
