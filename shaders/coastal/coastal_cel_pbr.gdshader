shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_toon;

// PBR Textures
uniform sampler2D albedo_texture : source_color, filter_nearest;
uniform sampler2D normal_texture : hint_normal, filter_nearest;
uniform sampler2D roughness_texture : hint_roughness_r, filter_nearest;

// Color and PBR Modifiers
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float roughness_scale : hint_range(0.0, 1.0) = 0.8;
uniform float metallic_scale : hint_range(0.0, 1.0) = 0.0;
uniform vec2 uv_scale = vec2(1.0, 1.0);

// Cel Shading & Quantization Settings
uniform int cel_steps : hint_range(2, 16) = 4;
uniform float rim_threshold : hint_range(0.0, 1.0) = 0.55;
uniform float rim_smoothness : hint_range(0.0, 0.5) = 0.05;
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.8, 0.35); // Coastal golden glint

// Texel Splatting & Anti-Shimmer Settings
uniform bool enable_texel_snapping = false;
uniform float texels_per_meter : hint_range(8.0, 128.0) = 32.0;

void fragment() {
	vec2 uv = UV * uv_scale;
	
	if (enable_texel_snapping) {
		// Snap UVs to discrete texel grid to eliminate camera-movement subpixel shimmer
		uv = floor(uv * texels_per_meter) / texels_per_meter;
	}
	
	vec4 albedo_tex = texture(albedo_texture, uv);
	ALBEDO = albedo_tex.rgb * albedo_color.rgb;
	
	// Normal & Roughness sampling
	NORMAL_MAP = texture(normal_texture, uv).rgb;
	ROUGHNESS = texture(roughness_texture, uv).r * roughness_scale;
	METALLIC = metallic_scale;
	
	// Rim lighting calculation
	float NdotV = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = 1.0 - NdotV;
	float rim_stepped = smoothstep(rim_threshold - rim_smoothness, rim_threshold + rim_smoothness, rim);
	EMISSION = rim_color.rgb * (rim_stepped * rim_color.a);
}

void light() {
	// Stepped diffuse cel shading
	float NdotL = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float steps_f = float(cel_steps);
	float stepped_diffuse = floor(NdotL * steps_f) / steps_f;
	
	// Specular highlight with hard toon cutoff
	vec3 H = normalize(VIEW + LIGHT);
	float NdotH = clamp(dot(NORMAL, H), 0.0, 1.0);
	float spec_power = (1.0 - ROUGHNESS) * 64.0 + 4.0;
	float spec_raw = pow(NdotH, spec_power);
	float spec_stepped = step(0.65, spec_raw) * (1.0 - ROUGHNESS);
	
	DIFFUSE_LIGHT += stepped_diffuse * LIGHT_COLOR * ATTENUATION;
	SPECULAR_LIGHT += spec_stepped * LIGHT_COLOR * ATTENUATION * 0.5;
}
