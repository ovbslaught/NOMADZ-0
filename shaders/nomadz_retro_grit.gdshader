## nomadz_retro_grit.gdshader — 16-bit / industrial grit post shader.
## ColorRect in a CanvasLayer, screen texture, pixel clusters,
## 16-level color quantization, amber tint, subtle scanlines.
## The polished look over 3D geometry.
##
## ORIGIN NOTE (honest): Brett relayed this file's text in chat, but the
## relayed text never reached this agent — searched disk
## (~/workspace/nomadz-0, ~/workspace/goals) and the Drive crew board,
## no file and no paste found. This file implements the relayed spec as
## written in the task (same path, same look: pixel clusters, 16-level
## quantization, amber tint, scanlines) so the prototype proves headless
## NOW. When Brett's exact text arrives, drop it in at this path and
## re-run the proof.
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float pixel_size = 4.0;
uniform float quant_levels = 16.0;
uniform float amber_amount = 0.25;
uniform float scanline_strength = 0.12;

void fragment() {
	// Pixel clusters: sample the screen on a coarse grid so the image
	// reads as chunky 16-bit pixels, not a smooth render.
	vec2 grid = floor(FRAGCOORD.xy / pixel_size) * pixel_size;
	vec2 suv = grid * SCREEN_PIXEL_SIZE;
	vec3 col = texture(screen_texture, suv).rgb;
	// 16-level color quantization: 4 bits per channel, the retro palette.
	col = floor(col * quant_levels) / quant_levels;
	// Amber tint: warm the shadows toward industrial amber.
	col = mix(col, col * vec3(1.0, 0.82, 0.55), amber_amount);
	// Subtle scanlines: every other pixel row goes slightly darker.
	float sl = step(0.5, fract(FRAGCOORD.y / 2.0));
	col *= 1.0 - scanline_strength * sl;
	COLOR = vec4(col, 1.0);
}
