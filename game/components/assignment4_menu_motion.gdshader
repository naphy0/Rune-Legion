shader_type canvas_item;
render_mode unshaded;

varying vec4 motion_tint;

void vertex() {
	motion_tint = COLOR;
}

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	// Boost faint authored light without exposing the rectangular crop.
	float boost = clamp((motion_tint.a - 0.025) / 0.975, 0.0, 1.0);
	float opacity = pow(art.a, mix(1.0, 0.58, boost)) * mix(1.0, 2.5, boost);
	COLOR = vec4(clamp(art.rgb * motion_tint.rgb, vec3(0.0), vec3(1.0)), min(1.0, opacity));
}
