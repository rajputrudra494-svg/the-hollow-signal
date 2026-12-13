// Low-preset mist: camera-facing (Y-locked) soft quads, lit by nearby lamps,
// faded near the camera and where they intersect geometry. Cheap stand-in for
// volumetric fog, kept on every preset so all players see similar visibility.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;

#include "res://shaders/weather.gdshaderinc"

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec3 fog_color : source_color = vec3(0.55, 0.58, 0.62);
uniform float density : hint_range(0.0, 1.0) = 0.35;
uniform float near_fade = 4.0;
uniform float soft_distance = 1.5;
uniform float scroll = 0.015;
uniform float self_glow = 0.015;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float n1 = texture(noise_tex, UV * 0.7 + vec2(vesper_time * scroll, 0.0)).r;
	float n2 = texture(noise_tex, UV * 1.6 - vec2(0.0, vesper_time * scroll * 0.6)).r;
	vec2 c = UV * 2.0 - 1.0;
	float shape = 1.0 - smoothstep(0.35, 1.0, length(c * vec2(1.0, 1.4)));
	float scene_depth = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	view.xyz /= view.w;
	float soft = clamp((VERTEX.z - view.z) / soft_distance, 0.0, 1.0);
	float near = smoothstep(0.8, near_fade, -VERTEX.z);
	ALBEDO = fog_color;
	EMISSION = fog_color * self_glow;
	ALPHA = clamp(n1 * n2 * 2.2 * shape * density * soft * near, 0.0, 1.0);
}
