shader_type canvas_item;

// SolOS retro-surreal pixel overlay — the unifier.
// Pixelates the whole 3D frame so realistic geometry and pixel billboards
// melt into one look. Toggle in-game with P.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform float pixel_size = 3.0;
uniform vec2 screen_size = vec2(1280.0, 720.0);
uniform bool enabled = true;

void fragment() {
	vec4 col = texture(screen_tex, SCREEN_UV);
	if (enabled && pixel_size > 1.0) {
		vec2 px = vec2(pixel_size) / screen_size;
		vec2 uv = (floor(SCREEN_UV / px) * px) + px * 0.5;
		col = texture(screen_tex, uv);
	}
	COLOR = col;
}
