shader_type canvas_item;
// Hit flash: blends the sprite towards white while keeping its alpha. Drive with set_shader_parameter("flash", 0..1).
uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash);
}
