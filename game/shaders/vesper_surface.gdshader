// Master opaque surface for Vesper (brick, timber, concrete, metal, ground...).
// Texture contract (tools/generate_vs0_textures.py, also for CC0 replacements):
//   albedo: sRGB colour   normal: OpenGL normal map
//   mask:   R = AO, G = roughness, B = height (puddles/wear), A = tint mask
// UVs are in metres; tile_m = metres covered by one texture tile.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/weather.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 tile_m = vec2(1.0, 1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 albedo_mul = vec3(1.0);
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float roughness_scale : hint_range(0.2, 1.5) = 1.0;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.8;
uniform float macro_variation : hint_range(0.0, 1.0) = 0.3;
// Splash grime: walls darken towards the ground line.
uniform float grime_height = 0.9;
uniform float grime_strength : hint_range(0.0, 1.0) = 0.35;
uniform float ground_level = 0.0;
// Weather response (0 for interiors) and puddles (ground only).
uniform float wet_response : hint_range(0.0, 1.0) = 1.0;
uniform float puddle_amount : hint_range(0.0, 1.0) = 0.0;
uniform float puddle_level : hint_range(0.0, 1.0) = 0.45;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = UV / tile_m;
	vec4 m = texture(mask_tex, uv);
	vec3 alb = texture(albedo_tex, uv).rgb * albedo_mul;
	alb = mix(alb, alb * tint, m.a);

	// Macro variation breaks visible tiling with a very low-frequency lookup.
	float macro = texture(mask_tex, v_world_pos.xz * 0.037 + vec2(v_world_pos.y * 0.023, 0.0)).b;
	alb *= mix(1.0, 0.72 + 0.56 * macro, macro_variation);

	float vertical = 1.0 - abs(v_world_normal.y);
	float grime = (1.0 - smoothstep(0.0, grime_height, v_world_pos.y - ground_level)) * grime_strength * vertical;
	alb = mix(alb, alb * vec3(0.5, 0.46, 0.4), grime);

	float rough = clamp(m.g * roughness_scale, 0.04, 1.0);

	float wet = clamp(vesper_wetness * wet_response, 0.0, 1.0);
	float up = smoothstep(0.7, 0.95, v_world_normal.y);
	float h = m.b + (macro - 0.5) * 0.3;
	float puddle = up * puddle_amount * wet * smoothstep(puddle_level + 0.04, puddle_level - 0.04, h);
	// Porous surfaces darken when wet; everything gets glossier.
	alb *= mix(1.0, 0.7, wet * rough * 0.8);
	rough = mix(rough, rough * mix(0.5, 0.3, up) + 0.04, wet);
	alb = mix(alb, alb * 0.45, puddle);
	rough = mix(rough, 0.025, puddle);

	ALBEDO = alb;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	AO = mix(1.0, m.r, ao_strength);
	AO_LIGHT_AFFECT = 0.25;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - puddle);
}
