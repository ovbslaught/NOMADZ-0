shader_type spatial;

// ==============================================================================
// NOMADZ-0 // 3D PROCEDURAL BIOME TERRAIN SHADER
// Exact 1:1 color-stop parity with biomes.gdshader (10 Biome Tiers + Ocean/Shelf)
// ==============================================================================

uniform float uv_scale : hint_range(0.01, 10.0) = 0.08;
uniform float height_min = -10.0;
uniform float height_max = 40.0;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.82;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.05;

// Color stops matching biomes.gdshader
const vec3 C_DEEP_OCEAN     = vec3(0.012, 0.035, 0.095);
const vec3 C_SHELF          = vec3(0.038, 0.125, 0.280);
const vec3 C_DESERT         = vec3(0.720, 0.620, 0.380);
const vec3 C_SAVANNA        = vec3(0.550, 0.520, 0.250);
const vec3 C_GRASSLAND      = vec3(0.380, 0.480, 0.200);
const vec3 C_WOODLAND       = vec3(0.240, 0.380, 0.180);
const vec3 C_SEASONAL_FOREST= vec3(0.180, 0.320, 0.120);
const vec3 C_BOREAL_FOREST  = vec3(0.090, 0.220, 0.110);
const vec3 C_TEMP_RAINFOREST= vec3(0.070, 0.260, 0.150);
const vec3 C_TROP_RAINFOREST= vec3(0.040, 0.180, 0.060);
const vec3 C_TUNDRA         = vec3(0.420, 0.450, 0.400);
const vec3 C_ICE            = vec3(0.920, 0.950, 0.990);

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
    // Elevation normalized between 0.0 and 1.0
    float norm_height = clamp((world_pos.y - height_min) / (height_max - height_min), 0.0, 1.0);
    
    // Procedural multi-zone interpolation
    vec3 col = C_DEEP_OCEAN;
    if (norm_height < 0.15) {
        col = mix(C_DEEP_OCEAN, C_SHELF, norm_height / 0.15);
    } else if (norm_height < 0.25) {
        col = mix(C_SHELF, C_DESERT, (norm_height - 0.15) / 0.10);
    } else if (norm_height < 0.35) {
        col = mix(C_DESERT, C_SAVANNA, (norm_height - 0.25) / 0.10);
    } else if (norm_height < 0.45) {
        col = mix(C_SAVANNA, C_GRASSLAND, (norm_height - 0.35) / 0.10);
    } else if (norm_height < 0.55) {
        col = mix(C_GRASSLAND, C_WOODLAND, (norm_height - 0.45) / 0.10);
    } else if (norm_height < 0.65) {
        col = mix(C_WOODLAND, C_SEASONAL_FOREST, (norm_height - 0.55) / 0.10);
    } else if (norm_height < 0.75) {
        col = mix(C_SEASONAL_FOREST, C_BOREAL_FOREST, (norm_height - 0.65) / 0.10);
    } else if (norm_height < 0.85) {
        col = mix(C_BOREAL_FOREST, C_TUNDRA, (norm_height - 0.75) / 0.10);
    } else {
        col = mix(C_TUNDRA, C_ICE, (norm_height - 0.85) / 0.15);
    }
    
    // Slope rock shading for steep cliffs
    float slope = 1.0 - clamp(dot(world_normal, vec3(0.0, 1.0, 0.0)), 0.0, 1.0);
    vec3 cliff_rock = vec3(0.18, 0.16, 0.15);
    col = mix(col, cliff_rock, smoothstep(0.45, 0.85, slope));
    
    ALBEDO = col;
    ROUGHNESS = roughness_val;
    METALLIC = metallic_val;
}
