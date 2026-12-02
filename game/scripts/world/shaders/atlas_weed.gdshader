// Weed clumps from gen/weeds_atlas.png (4 x 4), on crossed cards
// (PhotoTextures.weed_cards). INSTANCE_CUSTOM: r the cell / 16, g a phase for
// the sway, b a shade.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D weed_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float grid = 4.0;

varying vec2 cell;
varying float shade;

void vertex() {
	float c = floor(INSTANCE_CUSTOM.r * 16.0 + 0.5);
	cell = vec2(mod(c, grid), floor(c / grid)) / grid;
	shade = 0.8 + INSTANCE_CUSTOM.b * 0.35;
	// the tops move in the wind, the roots stay put
	float sway = sin(TIME * 1.3 + INSTANCE_CUSTOM.g * 20.0) * 0.6 + sin(TIME * 2.9 + INSTANCE_CUSTOM.g * 7.0) * 0.3;
	VERTEX.x += sway * 0.05 * VERTEX.y;
	VERTEX.z += sway * 0.03 * VERTEX.y;
}

void fragment() {
	vec4 t = texture(weed_tex, cell + clamp(UV, vec2(0.01), vec2(0.99)) / grid);
	ALBEDO = t.rgb * shade;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.14, 0.11, 0.05);
}
