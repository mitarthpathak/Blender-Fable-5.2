shader_type spatial;
// A shaft of moonlight through a skylight, for Low quality (no volumetric
// fog). Drawn on a cylinder or a slab stretched along the light: additive,
// brightest where its surface faces the camera (the middle of the beam),
// fading at its silhouette and at both ends, with dust drifting through it.
// High quality uses the real volumetric fog instead.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec4 colour : source_color = vec4(0.45, 0.55, 0.75, 1.0);
uniform float strength = 0.12;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;   // the mesh is -0.5..0.5 on each axis, +y the top (the window)
}

void fragment() {
	float along = clamp(local_pos.y + 0.5, 0.0, 1.0);
	float ends = smoothstep(0.0, 0.25, along) * (1.0 - smoothstep(0.75, 1.0, along));
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float soft = pow(facing, 2.5);
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dust = texture(noise_tex, world.xz * 0.15 + vec2(TIME * 0.01, along * 0.4 - TIME * 0.006)).r;
	// both faces add up where the beam is seen through: half each
	ALBEDO = colour.rgb * strength * 0.5 * ends * soft * (0.55 + 0.9 * dust);
}
