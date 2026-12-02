// Bark on the bare trees (scripts/world/car_tree_detail.gd): moss on the damp
// side, at the foot and along the tops of the limbs; pale lichen crusts on the
// trunk; the foot and the crevices wet and dark; photo bark (gen/bark_oak.png)
// with relief read from its brightness; and the wind, shared with the twigs
// and the last leaves.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/detail.gdshaderinc"

uniform sampler2D bark_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D oak_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;     // gen/bark_oak.png
uniform sampler2D moss_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;    // gen/moss.png
uniform sampler2D lichen_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;  // gen/lichen.png (alpha)
uniform vec2 oak_scale = vec2(1.0, 1.8);       // the trunk UVs run 1.8x longer than round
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
	vec2 ouv = UV * oak_scale;
	vec3 tex = texture(oak_tex, ouv).rgb;
	// the trees keep their own tint from the vertex colour (darker, greener low down)
	vec3 alb = tex * clamp(COLOR.rgb * 1.7, vec3(0.55), vec3(1.1));
	float lum = dot(tex, vec3(0.333));
	float rough = 0.94 - lum * 0.3;
	float crev = 1.0 - smoothstep(0.05, 0.2, lum);
	float big = tri_noise(noise_tex, wpos, n, 0.8);
	float fine = tri_noise(noise_tex, wpos, n, 4.5);

	float side = clamp(dot(n, normalize(damp_dir)) * 0.8 + 0.35, 0.0, 1.0);
	float foot = 1.0 - smoothstep(0.2, 2.4, hgt);
	float limb_top = smoothstep(0.45, 0.9, n.y) * smoothstep(1.2, 2.0, hgt);
	float m = clamp(side * (0.3 + foot * 0.8) + limb_top * 0.55, 0.0, 1.0) * (0.4 + moss_amount);
	float moss = smoothstep(0.5, 0.64, m * (0.55 + big * 0.7) + crev * 0.18 + fine * 0.12);
	vec3 moss_col = tri_rgba(moss_tex, wpos, n, 1.8).rgb * mix(0.55, 0.85, fine);

	vec4 lt = tri_rgba(lichen_tex, wpos + vec3(13.0), n, 0.9);
	float lichen = smoothstep(0.35, 0.65, lt.a) * (1.0 - moss) * smoothstep(0.4, 1.4, hgt) * (1.0 - smoothstep(4.0, 8.0, hgt));
	vec3 lichen_col = lt.rgb * 0.75;

	float wet = clamp(foot * 0.8 + crev * 0.35, 0.0, 1.0) * wetness;
	alb *= mix(1.0, 0.62, wet);
	rough = mix(rough, 0.4, wet * (1.0 - moss));
	alb = mix(alb, lichen_col, lichen * 0.8);
	alb = mix(alb, moss_col, moss);
	rough = mix(rough, 0.95, max(moss, lichen));

	vec3 nm = normal_from_photo(oak_tex, ouv, 5.0);
	NORMAL_MAP = mix(nm, vec3(0.5, 0.5, 1.0), moss * 0.7 + lichen * 0.3);
	NORMAL_MAP_DEPTH = 1.3;
	ALBEDO = alb;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = 0.35;
	AO = mix(1.0, 0.65, crev * (1.0 - moss));
	AO_LIGHT_AFFECT = 0.25;
}
