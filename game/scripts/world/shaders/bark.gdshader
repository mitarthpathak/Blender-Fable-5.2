// Bark on the bare trees (scripts/world/car_tree_detail.gd): moss on the damp
// side, at the foot and along the tops of the limbs; pale lichen crusts on the
// trunk; the foot and the crevices wet and dark; a finer bark grain for close
// views; and the wind, shared with the twigs and the last leaves.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/detail.gdshaderinc"

uniform sampler2D bark_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float wind : hint_range(0.0, 3.0) = 1.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.6;
uniform float moss_amount : hint_range(0.0, 1.0) = 0.6;
uniform vec3 damp_dir = vec3(-0.35, 0.0, -1.0);     // the side out of the sun

varying vec3 wpos;
varying vec3 wnrm;
varying float hgt;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wpos = w;
	hgt = w.y - base.y;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * tree_wind(w - base, base, TIME, wind);
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 tex = texture(bark_tex, UV).rgb;
	vec3 alb = tex * COLOR.rgb;
	float rough = texture(bark_arm, UV).g;
	float crev = 1.0 - smoothstep(0.08, 0.3, dot(tex, vec3(0.333)));
	float big = tri_noise(noise_tex, wpos, n, 0.8);
	float fine = tri_noise(noise_tex, wpos, n, 4.5);

	float side = clamp(dot(n, normalize(damp_dir)) * 0.8 + 0.35, 0.0, 1.0);
	float foot = 1.0 - smoothstep(0.2, 2.4, hgt);
	float limb_top = smoothstep(0.45, 0.9, n.y) * smoothstep(1.2, 2.0, hgt);
	float m = clamp(side * (0.3 + foot * 0.8) + limb_top * 0.55, 0.0, 1.0) * (0.4 + moss_amount);
	float moss = smoothstep(0.5, 0.64, m * (0.55 + big * 0.7) + crev * 0.18 + fine * 0.12);
	vec3 moss_col = mix(vec3(0.05, 0.065, 0.025), vec3(0.13, 0.16, 0.05), fine);

	float lichen = smoothstep(0.71, 0.75, tri_noise(noise_tex, wpos + vec3(13.0), n, 1.3))
		* (1.0 - moss) * smoothstep(0.4, 1.4, hgt) * (1.0 - smoothstep(4.0, 8.0, hgt));
	vec3 lichen_col = mix(vec3(0.3, 0.33, 0.27), vec3(0.44, 0.45, 0.38), fine);

	float wet = clamp(foot * 0.8 + crev * 0.35, 0.0, 1.0) * wetness;
	alb *= mix(1.0, 0.6, wet);
	rough = mix(rough, 0.38, wet * (1.0 - moss));
	alb = mix(alb, lichen_col, lichen * 0.7);
	alb = mix(alb, moss_col, moss);
	rough = mix(rough, 0.95, max(moss, lichen));

	vec3 nm = texture(bark_nrm, UV).rgb * 2.0 - 1.0;
	vec3 nd = texture(bark_nrm, UV * 3.0 + vec2(0.37, 0.11)).rgb * 2.0 - 1.0;
	vec2 nxy = (nm.xy + nd.xy * 0.45) * (1.0 - moss * 0.6 - lichen * 0.3);
	NORMAL_MAP = vec3(nxy * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.2;
	ALBEDO = alb;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = 0.35;
	AO = mix(1.0, 0.7, crev * (1.0 - moss));
	AO_LIGHT_AFFECT = 0.25;
}
