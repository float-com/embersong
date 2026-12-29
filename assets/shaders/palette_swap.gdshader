shader_type canvas_item;

uniform vec4 slot_0 : source_color;
uniform vec4 slot_1 : source_color;
uniform vec4 slot_2 : source_color;
uniform vec4 slot_3 : source_color;
uniform vec4 slot_4 : source_color;
uniform vec4 slot_5 : source_color;
uniform vec4 slot_6 : source_color;
uniform vec4 slot_7 : source_color;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.97, 0.90, 1.0);
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

vec3 to_srgb(vec3 value) {
	return mix(12.92 * value, 1.055 * pow(value, vec3(1.0 / 2.4)) - 0.055,
		step(vec3(0.0031308), value));
}

void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	// Decode in sRGB even when the HDR canvas supplies linear texels.
	float encoded_blue = 253.0 / 255.0;
	float linear_blue = pow((encoded_blue + 0.055) / 1.055, 2.4);
	bool encoded_in_linear = abs(texel.b - linear_blue) < abs(texel.b - encoded_blue);
	vec3 code = encoded_in_linear ? to_srgb(texel.rgb) * 255.0 : texel.rgb * 255.0;
	float slot = floor((code.r - 24.0) / 30.0 + 0.5);
	float red_marker = 24.0 + 30.0 * slot;
	float shadow = abs(code.g - 97.0);
	float middle = abs(code.g - 159.0);
	float highlight = abs(code.g - 222.0);
	if (abs(code.b - 253.0) < 1.1 && abs(code.r - red_marker) < 1.1
		&& min(shadow, min(middle, highlight)) < 1.1 && slot >= 0.0 && slot <= 7.0) {
		vec4 palette[8] = {slot_0, slot_1, slot_2, slot_3, slot_4, slot_5, slot_6, slot_7};
		vec3 base = palette[int(slot)].rgb;
		if (shadow < 1.1) {
			base = base * 0.59 + vec3(0.010, 0.012, 0.030);
		} else if (highlight < 1.1) {
			base = base * 1.13 + vec3(0.072, 0.043, 0.025);
		}
		texel.rgb = base;
	}
	// A successful gold counter preserves the dark line work on the costume.
	float edge = smoothstep(0.002, 0.064, dot(texel.rgb, vec3(0.26, 0.63, 0.11)));
	float mask = mix(0.17 + edge * 0.83, 1.0, smoothstep(0.30, 0.62, hit_flash));
	texel.rgb = mix(texel.rgb, flash_color.rgb * 1.14, hit_flash * mask);
	COLOR = texel * vertex_tint;
}
