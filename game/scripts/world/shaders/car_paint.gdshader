// Car paint left out through the autumn (scripts/world/car_tree_detail.gd).
// Layers, bottom to top: metallic paint under a clear coat; the tops bleached
// chalky by the sun; rust from the sills and arches up, the paint blistering
// round it; dust on the tops and wash lines down the sides; road spray and mud
// thrown up the lower body; rain beads where the coat still sheds water.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/detail.gdshaderinc"

uniform sampler2D paint_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paint_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D drops_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D rust_photo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;  // gen/car_rust.png
uniform sampler2D grime_tex : hint_default_white, filter_linear_mipmap, repeat_enable;   // gen/grime_mask.png (same sampler as noise_tex: both go through tri_noise)
uniform float wetness : hint_range(0.0, 1.0) = 0.6;

instance uniform float ground_y = 0.0;    // the road under the car (world y)
instance uniform float seed = 0.0;        // moves the patterns, car to car
instance uniform float age = 0.5;         // 0 looked after .. 1 left for years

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
	float up = n.y;
	float big = tri_noise(noise_tex, p, n, 0.45);
	float mid = tri_noise(noise_tex, p, n, 1.7);
	float fine = tri_noise(noise_tex, p, n, 6.0);
	float streak = tri_noise(noise_tex, p * vec3(3.0, 0.25, 3.0), n, 1.0);

	vec3 paint = texture(paint_tex, UV).rgb * COLOR.rgb;
	float fade = smoothstep(0.5, 0.95, up) * smoothstep(0.25, 0.75, big + age * 0.4);
	paint = mix(paint, paint * 1.45 + vec3(0.035, 0.034, 0.03), fade * 0.7);
	float rough = 0.36 + fine * 0.12 + fade * 0.35;
	// Kept low: the sky these reflect is the raw one above the fog, and at grazing
	// angles a full-strength coat turned every curved panel edge white.
	float coat = (1.0 - fade) * 0.22;
	float metal = 0.12 * (1.0 - fade);

	float low = 1.0 - smoothstep(0.25, 0.7, h);
	// mostly low down; up on the panels only where the noise peaks
	// the rust photo shapes the edges: its rusty spots (red over blue) lead the way
	vec3 rp = tri_rgba(rust_photo, p, n, 0.55).rgb;
	float texr = clamp((rp.r - rp.b) * 2.5, 0.0, 1.0);
	float r = big * 0.35 + mid * 0.25 + texr * 0.4 + low * 0.32 + (age - 0.5) * 0.2;
	float rust = smoothstep(0.73, 0.77, r);
	float blister = smoothstep(0.67, 0.73, r) - rust;
	vec2 ruv = p.xz * 0.9 + p.yy * 0.6;
	vec3 rcol = mix(rp, rp * vec3(0.8, 0.62, 0.5), mid) * 0.85;

	float mud = clamp((0.6 - h) / 0.45 + (streak - 0.5) * 1.1 + (fine - 0.5) * 0.4, 0.0, 1.0);
	mud = smoothstep(0.25, 0.75, mud);
	vec3 mcol = mix(vec3(0.33, 0.28, 0.21), vec3(0.13, 0.105, 0.08), smoothstep(0.3, 0.7, mid));

	// dust and water-stain rings from the grime photo
	float grime = tri_noise(grime_tex, p, n, 0.7);
	float dust = smoothstep(0.6, 0.9, up) * smoothstep(0.2, 0.55, grime * 0.85 + big * 0.3) * 0.85;
	float side_grime = (1.0 - smoothstep(0.3, 0.8, abs(up))) * smoothstep(0.25, 0.7, grime) * 0.4;
	float runs = (1.0 - smoothstep(0.0, 0.5, abs(up))) * smoothstep(0.55, 0.78, streak) * 0.55;
	vec3 dcol = vec3(0.47, 0.44, 0.39);

	vec3 alb = paint;
	alb = mix(alb, alb * 0.55, blister * 0.7);
	alb = mix(alb, rcol, rust);
	alb = mix(alb, alb * 0.72 + vec3(0.02), runs);
	alb = mix(alb, alb * 0.8 + vec3(0.05, 0.045, 0.035), side_grime);
	alb = mix(alb, dcol, dust * (1.0 - rust));
	alb = mix(alb, mcol, mud);
	rough = mix(rough, 0.6, blister);
	rough = mix(rough, 0.85 + fine * 0.1, rust);
	rough = mix(rough, 0.9, max(dust, mud));
	coat *= (1.0 - rust) * (1.0 - blister) * (1.0 - max(dust, mud) * 0.9);
	metal *= (1.0 - rust) * (1.0 - max(dust, mud));

	vec4 bead = rain_beads(drops_tex, p, n, 2.6);
	float wet = bead.w * wetness * (1.0 - rust) * (1.0 - mud * 0.8) * (1.0 - dust * 0.5);
	// (the sky the beads reflect is the unfogged one: keep them soft or they glitter)
	rough = mix(rough, 0.2, wet);
	alb *= mix(1.0, 0.8, wet);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bead.xyz * wet * 0.45, 0.0)).xyz);

	ALBEDO = alb;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.22;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = mix(0.3, 0.6, fade);
	vec3 pn = texture(paint_nrm, UV * 2.0).rgb;
	vec3 rn = texture(rust_nrm, ruv).rgb;
	NORMAL_MAP = mix(mix(vec3(0.5, 0.5, 1.0), pn, 0.35 + blister * 0.5), rn, rust);
}
