shader_type canvas_item;

// ==============================================================================
// NOMADZ-0 // RETRO-GRIT POST-PROCESSING CRT & AMBER PHOSPHOR SHADER
// Fullscreen aesthetic pass: scanlines, chromatic aberration, vignette, grit grain.
// ==============================================================================

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float scanline_density : hint_range(50.0, 600.0) = 280.0;
uniform float scanline_opacity : hint_range(0.0, 1.0) = 0.18;
uniform float vignette_strength : hint_range(0.0, 2.0) = 0.85;
uniform float aberration_amount : hint_range(0.0, 0.02) = 0.0025;
uniform float grain_amount : hint_range(0.0, 0.2) = 0.035;
uniform vec4 amber_tint : source_color = vec4(1.0, 0.88, 0.72, 1.0);

float random(vec2 uv) {
    return fract(sin(dot(uv.xy, vec2(12.9898, 78.233))) * 43758.5453123);
}

void fragment() {
    vec2 uv = SCREEN_UV;
    
    // 1. Subtle Chromatic Aberration
    vec2 dir = uv - vec2(0.5);
    float dist = length(dir);
    vec2 r_offset = dir * aberration_amount * dist;
    vec2 b_offset = -dir * aberration_amount * dist;
    
    float r = texture(SCREEN_TEXTURE, uv + r_offset).r;
    float g = texture(SCREEN_TEXTURE, uv).g;
    float b = texture(SCREEN_TEXTURE, uv + b_offset).b;
    vec3 color = vec3(r, g, b);
    
    // 2. Scanline rasterization
    float scanline = sin(uv.y * scanline_density * PI * 2.0);
    scanline = (scanline * 0.5 + 0.5);
    color *= (1.0 - (scanline * scanline_opacity));
    
    // 3. Vignette
    float vig = smoothstep(0.8, 0.25, dist * vignette_strength);
    color *= vig;
    
    // 4. Industrial Carbon Noise / Grain
    float grain = (random(uv + vec2(TIME * 0.05)) - 0.5) * grain_amount;
    color += grain;
    
    // 5. Amber Phosphor Color Grading
    color *= amber_tint.rgb;
    
    COLOR = vec4(color, 1.0);
}
