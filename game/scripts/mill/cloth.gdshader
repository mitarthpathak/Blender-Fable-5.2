shader_type spatial;
// A long sheet of mill cloth hanging from the roof beams. There is no wind in
// the mill, and still the sheets move: a slow sway that grows towards the
// foot, a ripple across it, and now and then a shudder (`stir`, set by
// MillHorror when something passes). The foot is torn into strips (alpha).
render_mode cull_disabled;

uniform sampler2D cloth_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.6, 0.56, 0.48, 1.0);
uniform float sway = 0.18;
uniform float stir = 0.0;
instance uniform float phase = 0.0;

void vertex() {
	// UV.y is 0 at the top (hung) and 1 at the foot
	float hang = UV.y * UV.y;
	float t = TIME * 0.35 + phase;
	float s = sin(t + UV.y * 1.6) * sway + sin(t * 2.3 + UV.x * 5.0 + phase) * 0.03;
	s += stir * sin(TIME * 9.0 + UV.y * 7.0 + phase) * 0.12;
	VERTEX.z += s * hang;
	VERTEX.x += sin(t * 0.7 + phase * 2.0) * 0.06 * hang;
}

void fragment() {
	vec4 c = texture(cloth_tex, UV);
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb * tint.rgb;
	NORMAL_MAP = texture(normal_tex, UV * vec2(3.0, 8.0)).rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	// thin cloth: light from behind shows through
	BACKLIGHT = vec3(0.35, 0.3, 0.24);
}
