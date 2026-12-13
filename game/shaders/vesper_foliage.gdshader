// Alpha-card plants. 2x2 atlas; the cell comes from INSTANCE_CUSTOM.r (MultiMesh)
// or from the atlas_cell uniform for single meshes. Sways with vesper_wind.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://shaders/weather.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 color_tint : source_color = vec3(1.0);
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.45;
uniform float sway = 0.07;
uniform float card_height = 0.7;
uniform float atlas_cell = -1.0;

void vertex() {
	float cell = atlas_cell >= 0.0 ? atlas_cell : floor(INSTANCE_CUSTOM.r * 4.0 + 0.001);
	UV = UV * 0.5 + vec2(mod(cell, 2.0), floor(cell / 2.0)) * 0.5;
	float w = clamp(VERTEX.y / card_height, 0.0, 1.0);
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float ph = vesper_time * 1.9 + origin.x * 0.73 + origin.z * 0.51 + INSTANCE_CUSTOM.g * 6.28;
	float gust = 0.6 + 0.4 * sin(vesper_time * 0.37 + origin.x * 0.05);
	VERTEX.x += sin(ph) * sway * vesper_wind * gust * w * w;
	VERTEX.z += cos(ph * 0.83) * sway * 0.6 * vesper_wind * gust * w * w;
}

void fragment() {
	vec4 c = texture(atlas, UV);
	ALBEDO = c.rgb * color_tint * mix(1.0, 0.7, vesper_wetness);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = mix(0.85, 0.4, vesper_wetness);
	BACKLIGHT = vec3(0.2, 0.22, 0.12);
}
