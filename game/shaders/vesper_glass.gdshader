// Dirty window glass: transparent base + grime (glass_grime.png: rgb dirt, a amount).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

#include "res://shaders/weather.gdshaderinc"

uniform sampler2D grime_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 tile_m = vec2(1.3, 1.3);
uniform vec3 glass_color : source_color = vec3(0.03, 0.035, 0.04);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.62;
uniform float grime_amount : hint_range(0.0, 1.5) = 1.15;

void fragment() {
	vec4 g = texture(grime_tex, UV / tile_m);
	float dirt = clamp(g.a * grime_amount, 0.0, 1.0);
	ALBEDO = mix(glass_color, g.rgb * 0.6, dirt);
	ALPHA = clamp(base_alpha + dirt * 0.4, 0.0, 1.0);
	ROUGHNESS = mix(mix(0.04, 0.02, vesper_wetness), 0.75, dirt);
	SPECULAR = 0.6;
}
