shader_type canvas_item;
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

uniform sampler2D rim : source_color, filter_linear;
uniform float angle = 0.0;

void fragment() {
	vec4 tint = vertex_tint;
	vec2 center = vec2(0.50, 0.49);
	vec2 radial = UV - center;
	float s = sin(angle);
	float c = cos(angle);
	vec2 spin = mat2(vec2(c, s), vec2(-s, c)) * radial;
	vec4 inside = texture(TEXTURE, center + spin);
	vec4 outside = texture(rim, UV);
	COLOR = mix(inside, outside, smoothstep(0.245, 0.328, length(radial))) * tint;
}
