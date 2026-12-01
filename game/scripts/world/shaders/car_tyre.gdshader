// Tyres: rubber greyed by the sun, caked with mud low down
// (scripts/world/car_tree_detail.gd).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/detail.gdshaderinc"

uniform sampler2D tyre_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tyre_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

instance uniform float ground_y = 0.0;
instance uniform float seed = 0.0;
instance uniform float age = 0.5;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 p = wpos + vec3(seed * 13.7, 0.0, seed * 7.3);
	vec3 n = normalize(wnrm);
	float h = wpos.y - ground_y;
	float big = tri_noise(noise_tex, p, n, 1.1);
	float fine = tri_noise(noise_tex, p, n, 7.0);
	vec3 alb = texture(tyre_tex, UV).rgb * COLOR.rgb;
	alb = mix(alb, vec3(0.2, 0.195, 0.185), smoothstep(0.3, 0.75, big) * (0.2 + age * 0.25));
	float mud = smoothstep(0.2, 0.8, (0.45 - h) / 0.35 + (fine - 0.5) * 0.9 + (big - 0.5) * 0.5);
	vec3 mcol = mix(vec3(0.2, 0.17, 0.13), vec3(0.09, 0.075, 0.06), smoothstep(0.35, 0.65, big));
	ALBEDO = mix(alb, mcol, mud);
	ROUGHNESS = mix(0.8, 0.96, mud);
	METALLIC = 0.0;
	SPECULAR = 0.35;
	NORMAL_MAP = mix(texture(tyre_nrm, UV).rgb, vec3(0.5, 0.5, 1.0), mud * 0.6);
}
