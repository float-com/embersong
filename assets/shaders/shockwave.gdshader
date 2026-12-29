shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 center = vec2(0.5);
uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float strength : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 radial = (SCREEN_UV - center) * aspect;
	float distance_from_center = length(radial);
	float radius = mix(0.018, 0.66, progress);
	float wave_position = (distance_from_center - radius) / mix(0.024, 0.075, progress);
	float envelope = 1.0 - smoothstep(0.16, 1.0, abs(wave_position));
	float fade = 1.0 - smoothstep(0.30, 1.0, progress);
	float distortion = sin(wave_position * 4.9) * envelope * fade * strength * 0.016;
	vec2 displaced = SCREEN_UV + radial * distortion / (max(distance_from_center, 0.001) * aspect);
	vec3 lens = texture(screen_texture, clamp(displaced, vec2(0.0), vec2(1.0))).rgb;
	float crest = exp(-abs(wave_position - 0.17) * 12.0) * fade;
	COLOR = vec4(lens + vec3(0.22, 0.055, 0.028) * crest * strength, envelope * fade);
}
