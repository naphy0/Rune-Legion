shader_type canvas_item;
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

uniform float phase = 0.0;
uniform float strength = 1.0;

float area(vec2 uv, vec2 center, vec2 extent) {
	return 1.0 - smoothstep(0.26, 1.0, length((uv - center) / extent));
}

void fragment() {
	vec4 tint = vertex_tint;
	vec4 art = texture(TEXTURE, UV);
	float violet = smoothstep(0.12, 0.54, min(art.r, art.b) - art.g);
	float gold = smoothstep(0.24, 0.75, min(art.r, art.g) - art.b * 0.48);
	float mage = area(UV, vec2(0.744, 0.306), vec2(0.070, 0.111)) * violet;
	float staff = area(UV, vec2(0.946, 0.30), vec2(0.055, 0.13)) * gold;
	float blade = area(UV, vec2(0.854, 0.747), vec2(0.09, 0.085)) * violet;
	art.rgb += strength * (mage * (0.10 + 0.09 * sin(phase)) * vec3(0.66, 0.27, 1.0)
		+ staff * (0.08 + 0.07 * sin(phase * 0.71)) * vec3(1.0, 0.74, 0.25)
		+ blade * (0.07 + 0.06 * sin(phase * 1.31 + 1.4)) * vec3(0.76, 0.22, 1.0));
	COLOR = art * tint;
}
