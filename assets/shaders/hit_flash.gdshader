shader_type canvas_item;

uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.97, 0.90, 1.0);

void fragment() {
	float rim = smoothstep(0.004, 0.052, dot(COLOR.rgb, vec3(0.26, 0.63, 0.11)));
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb * 1.12, hit_flash * (0.25 + rim * 0.75));
}
