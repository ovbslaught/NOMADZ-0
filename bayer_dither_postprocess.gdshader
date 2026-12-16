shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float dither_intensity : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float color_depth : hint_range(2.0, 64.0, 1.0) = 8.0;
uniform float pixel_scale : hint_range(1.0, 8.0, 1.0) = 1.0;
uniform vec4 atmospheric_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tint_strength : hint_range(0.0, 1.0, 0.01) = 0.0;

const float bayer_matrix[16] = float[16](
     0.0 / 16.0,  8.0 / 16.0,  2.0 / 16.0, 10.0 / 16.0,
    12.0 / 16.0,  4.0 / 16.0, 14.0 / 16.0,  6.0 / 16.0,
     3.0 / 16.0, 11.0 / 16.0,  1.0 / 16.0,  9.0 / 16.0,
    15.0 / 16.0,  7.0 / 16.0, 13.0 / 16.0,  5.0 / 16.0
);

void fragment() {
    if (dither_intensity <= 0.0001) {
        COLOR = texture(screen_texture, SCREEN_UV);
    } else {
        vec2 screen_pixel = FRAGCOORD.xy / pixel_scale;
        ivec2 bayer_coord = ivec2(mod(screen_pixel, 4.0));
        int bayer_index = bayer_coord.x + (bayer_coord.y * 4);
        float threshold = bayer_matrix[bayer_index] - 0.5;

        vec4 original_color = texture(screen_texture, SCREEN_UV);
        vec3 tinted_rgb = mix(original_color.rgb, original_color.rgb * atmospheric_tint.rgb, tint_strength);
        vec3 dithered_rgb = tinted_rgb + (threshold / color_depth) * dither_intensity;
        vec3 quantized_rgb = floor(dithered_rgb * color_depth + 0.5) / color_depth;
        vec3 final_rgb = mix(original_color.rgb, quantized_rgb, dither_intensity);

        COLOR = vec4(final_rgb, original_color.a);
    }
}
