shader_type spatial;
render_mode blend_add, cull_front, unshaded;

// ==============================================================================
// NOMADZ-0 // PLANETARY HORIZON & RAYLEIGH ATMOSPHERE LIMB SHADER
// Back-face culled concentric atmospheric Fresnel shell for low-orbit planets.
// ==============================================================================

uniform vec4 atmosphere_color : source_color = vec4(0.20, 0.58, 1.0, 1.0);
uniform vec4 sunset_color : source_color = vec4(1.0, 0.45, 0.15, 1.0);
uniform float fresnel_power : hint_range(0.5, 10.0) = 3.8;
uniform float intensity : hint_range(0.1, 10.0) = 4.2;
uniform vec3 sun_direction = vec3(0.65, 0.35, 0.65);

void fragment() {
    vec3 normal = normalize(NORMAL);
    vec3 view = normalize(VIEW);
    
    // Inverted Fresnel for inner atmospheric thickness on outer shell
    float fresnel = pow(clamp(1.0 - dot(normal, view), 0.0, 1.0), fresnel_power);
    
    // Modulate color towards sunset along terminator
    float sun_dot = dot(normal, normalize(sun_direction));
    float terminator = smoothstep(-0.2, 0.3, sun_dot);
    vec3 atmo = mix(sunset_color.rgb, atmosphere_color.rgb, terminator);
    
    ALBEDO = atmo * fresnel * intensity;
    ALPHA = clamp(fresnel * intensity, 0.0, 1.0);
}
