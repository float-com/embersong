shader_type canvas_item;
render_mode unshaded;

uniform vec4 accent : source_color;
uniform float strength;
uniform float pulse;

void fragment() {
	// Relight lacquer, cloth trim and the spear. Keep the face and gold values.
	vec4 texel = texture(TEXTURE, UV);
	vec3 c = texel.rgb;
	float warm = smoothstep(0.06, 0.24, c.r - max(c.g, c.b) * 1.65);
	vec2 face = (UV - vec2(0.424, 0.284)) / vec2(0.135, 0.100);
	vec2 palm = (UV - vec2(0.782, 0.758)) / vec2(0.118, 0.107);
	vec2 grip = (UV - vec2(0.219, 0.466)) / vec2(0.080, 0.082);
	warm *= smoothstep(0.88, 1.1, min(length(face), min(length(grip), length(palm))));
	float sparkle = smoothstep(0.68, 0.98, c.r) * (1.0 - c.g);
	vec3 trim = accent.rgb * (c.r - c.g) + vec3(c.g);
	c = mix(c, trim, strength * warm);
	c += accent.rgb * (pulse * 0.065 + 0.08) * sparkle;
	float night = smoothstep(0.57, 1.0, UV.y);
	c = mix(c, vec3(0.035, 0.036, 0.08), night * 0.50);
	COLOR = vec4(c, texel.a * (1.0 - smoothstep(0.875, 1.0, UV.y)));
}
