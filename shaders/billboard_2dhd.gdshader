shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D sprite_sheet;
uniform int h_frames = 8; // 8 directions
uniform int v_frames = 4; // 4 animation frames per direction
uniform int current_anim_frame = 0; // Updated via GDScript
uniform float angle_offset = 0.0;

void vertex() {
    // Standard billboard math
    MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
        INV_VIEW_MATRIX[0],
        INV_VIEW_MATRIX[1],
        INV_VIEW_MATRIX[2],
        MODEL_MATRIX[3]
    );

    // Keep the scale from the model
    MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
        vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
        vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
        vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
        vec4(0.0, 0.0, 0.0, 1.0)
    );
}

void fragment() {
    // 1. Calculate the angle between the camera forward and the object's forward
    vec3 camera_dir = -INV_VIEW_MATRIX[2].xyz;
    vec3 obj_dir = MODEL_MATRIX[2].xyz;

    // Get the 2D angle on the XZ plane
    float angle = atan(camera_dir.x, camera_dir.z) - atan(obj_dir.x, obj_dir.z);
    angle += angle_offset;

    // Wrap angle to 0 - 2PI
    if (angle < 0.0) angle += 6.283185;

    // 2. Convert angle to the correct horizontal frame index (0-7)
    float frame_width = 1.0 / float(h_frames);
    float frame_height = 1.0 / float(v_frames);

    float angle_step = 6.283185 / float(h_frames);
    int h_index = int(round(angle / angle_step)) % h_frames;

    // 3. Calculate UV coordinates for the current sprite
    vec2 uv = UV;
    uv.x = (uv.x * frame_width) + (float(h_index) * frame_width);
    uv.y = (uv.y * frame_height) + (float(current_anim_frame) * frame_height);

    // 4. Sample the texture
    vec4 color = texture(sprite_sheet, uv);

    // Alpha scissor for transparent backgrounds
    if (color.a < 0.1) {
        discard;
    }

    ALBEDO = color.rgb;
    ALPHA = color.a;
}
