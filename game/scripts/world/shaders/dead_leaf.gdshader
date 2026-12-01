// The last dead leaves hanging on in the bare crowns: one MultiMesh of small
// cards (scripts/world/car_tree_detail.gd). INSTANCE_CUSTOM holds the foot of
// the leaf's tree (xyz), so it moves with that tree's wind, and which of the
// sixteen leaves of gen/dead_leaves_atlas.png it shows (w, 0..15), plus a
// fraction for its phase.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/detail.gdshaderinc"

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wind : hint_range(0.0, 3.0) = 1.0;

varying vec2 cell_uv;
varying float shade;

void vertex() {
	vec3 base = INSTANCE_CUSTOM.xyz;
	float cell = floor(INSTANCE_CUSTOM.w);
	float ph = fract(INSTANCE_CUSTOM.w) * 40.0;
	cell_uv = vec2(mod(cell, 4.0), floor(cell / 4.0)) * 0.25;
	shade = 0.75 + fract(INSTANCE_CUSTOM.w * 7.31) * 0.35;
	// flutter on its stalk (the card's top edge), then go with the tree
	float flap = sin(TIME * 5.3 + ph) * 0.5 + sin(TIME * 8.9 + ph * 1.7) * 0.3;
	VERTEX += NORMAL * flap * 0.35 * (-VERTEX.y) * wind;     // the card hangs from y 0 (stalk) to -1 (tip)
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * tree_wind(w - base, base, TIME, wind);
}

void fragment() {
	vec4 t = texture(leaf_tex, cell_uv + UV * 0.25);
	ALBEDO = t.rgb * shade;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.75;
	SPECULAR = 0.3;
	BACKLIGHT = vec3(0.45, 0.28, 0.1);
}
