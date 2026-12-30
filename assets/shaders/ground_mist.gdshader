shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec4 mist_color : source_color = vec4(0.32, 0.58, 0.72, 0.34);
uniform vec4 highlight_color : source_color = vec4(0.60, 0.90, 0.92, 0.42);
uniform vec2 grid_size = vec2(256.0, 26.0);
uniform float drift_speed = 0.038;
uniform float density = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	v += 0.55 * value_noise(p);
	v += 0.30 * value_noise(p * 2.13 + vec2(7.3, 1.9));
	v += 0.15 * value_noise(p * 4.31 - vec2(2.7, 5.1));
	return v;
}

void fragment() {
	vec2 q = floor(UV * grid_size) / grid_size;
	float t = TIME * drift_speed;
	float wave_a = fbm(vec2(q.x * 5.5 - t, q.y * 2.4 + sin(q.x * 6.283 + t * 2.1) * 0.18));
	float wave_b = fbm(vec2(q.x * 9.0 + t * 1.45, q.y * 3.1 - t * 0.35));
	float cloud = wave_a * 0.62 + wave_b * 0.38;
	// Softly grounded along the bottom flagstones and wispy at the upper crest.
	float vertical_profile = smoothstep(0.0, 0.68, q.y) * smoothstep(1.0, 0.84, q.y);
	float crest = smoothstep(0.32, 0.78, cloud + (q.y - 0.35) * 0.42);
	float alpha = clamp(crest * vertical_profile * density, 0.0, 1.0);
	// Quantize alpha into 4 crisp pixel-art bands so the mist matches 1:1 sprite craft.
	alpha = floor(alpha * 4.5 + 0.15) / 4.5;
	float highlight = step(0.64, wave_a * vertical_profile);
	vec4 base = mix(mist_color, highlight_color, highlight * 0.55);
	COLOR = vec4(base.rgb, base.a * alpha);
}
