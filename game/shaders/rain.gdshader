// Rain streaks: Y-locked billboards drawn additively and LIT, so drops glint in
// lamp light and vanish in darkness. Particles freeze with the Silence.
shader_type spatial;
render_mode blend_add, cull_disabled, depth_draw_never, diffuse_lambert, specular_disabled, shadows_disabled;

uniform float brightness = 0.35;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = sin(UV.y * 3.14159);
	ALBEDO = vec3(brightness);
	ALPHA = across * along;
	EMISSION = vec3(0.004);
}
