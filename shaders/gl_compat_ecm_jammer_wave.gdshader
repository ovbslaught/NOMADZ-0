shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float jam_strength : hint_range(0.0, 1.0) = 0.5;
uniform float wave_speed : hint_range(0.1, 10.0) = 2.0;
uniform vec3 jam_color : source_color = vec3(0.2, 1.0, 0.4);

varying float wave;

void vertex() {
    wave = sin(TIME * wave_speed + VERTEX.y * 4.0) * 0.5 + 0.5;
}

void fragment() {
    float pulse = wave * jam_strength;
    ALBEDO = jam_color * pulse;
    ALPHA = pulse * 0.6;
}
