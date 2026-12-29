shader_type canvas_item;
render_mode unshaded;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 edge = abs(UV - 0.5) * 2.0;
	float distance_from_middle = length(pow(edge, vec2(2.65)));
	float pulse = 0.76 + 0.24 * sin(TIME * 4.6);
	float texture_warp = 0.030 * sin(UV.x * 38.0 + UV.y * 17.0 - TIME * 1.7);
	float veil = smoothstep(0.49, 1.25, distance_from_middle + texture_warp);
	float rim = smoothstep(0.73, 1.18, distance_from_middle);
	vec3 ember = mix(vec3(0.070, 0.006, 0.020), vec3(0.31, 0.022, 0.036), rim * pulse);
	COLOR = vec4(ember, veil * intensity * pulse * 0.52);
}
