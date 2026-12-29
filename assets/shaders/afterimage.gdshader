shader_type canvas_item;
render_mode unshaded;

uniform vec4 tint : source_color = vec4(1.0, 0.38, 0.20, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.48;
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	float silhouette = mix(0.63, 1.27, dot(texel.rgb, vec3(0.21, 0.64, 0.15)));
	COLOR = vec4(tint.rgb * silhouette, texel.a * opacity) * vertex_tint;
}
