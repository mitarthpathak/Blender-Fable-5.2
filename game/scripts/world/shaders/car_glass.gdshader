// Car windows: a grime film thickest along the sills and in smudges, and rain
// beads running down the glass (scripts/world/car_tree_detail.gd).
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/detail.gdshaderinc"

uniform sampler2D glass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D drops_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float wetness : hint_range(0.0, 1.0) = 0.6;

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
	vec4 g = texture(glass_tex, UV) * COLOR;
	vec3 p = wpos + vec3(seed * 13.7, 0.0, seed * 7.3);
	vec3 n = normalize(wnrm);
	float h = wpos.y - ground_y;
	float big = tri_noise(noise_tex, p, n, 0.6);
	float fine = tri_noise(noise_tex, p, n, 5.0);
	float film = smoothstep(0.35, 0.8, big * 0.7 + fine * 0.3) * (0.3 + age * 0.4);
	float sill = 1.0 - smoothstep(0.85, 1.2, h);
	film = clamp(film + sill * 0.3, 0.0, 0.85);
	vec4 bead = rain_beads(drops_tex, p, n, 3.2);
	float wet = bead.w * wetness * (1.0 - film * 0.6);
	ALBEDO = mix(g.rgb, vec3(0.4, 0.38, 0.34), film);
	ALPHA = clamp(g.a + film * 0.5 + wet * 0.12, 0.0, 1.0);
	ROUGHNESS = mix(mix(0.08, 0.6, film), 0.15, wet);
	METALLIC = 0.0;
	SPECULAR = 0.28;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bead.xyz * wet * 0.5, 0.0)).xyz);
}
