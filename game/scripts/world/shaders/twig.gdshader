// The fine twigs of the bare trees (cards cut from twig_atlas.png), moving with
// the same wind as the bark so they stay on their limbs
// (scripts/world/car_tree_detail.gd).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/detail.gdshaderinc"

uniform sampler2D twig_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D twig_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D twig_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wind : hint_range(0.0, 3.0) = 1.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.6;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * tree_wind(w - base, base, TIME, wind);
}

void fragment() {
	vec4 t = texture(twig_tex, UV);
	ALBEDO = t.rgb * COLOR.rgb * mix(1.0, 0.75, wetness * 0.5);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = mix(texture(twig_orm, UV).g, 0.5, wetness * 0.4);
	METALLIC = 0.0;
	SPECULAR = 0.35;
	NORMAL_MAP = texture(twig_nrm, UV).rgb;
	BACKLIGHT = vec3(0.08, 0.06, 0.04);
}
