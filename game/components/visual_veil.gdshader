shader_type canvas_item;

void fragment() {
	vec2 center = (UV - vec2(0.5)) * vec2(1.05, 0.9);
	float vignette = smoothstep(0.24, 0.75, length(center));
	float fade = 1.0 - smoothstep(0.08, 0.74, UV.x);
	COLOR = vec4(0.08, 0.038, 0.13, max(vignette * 0.55, fade * 0.88));
}
