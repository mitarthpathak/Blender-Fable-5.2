shader_type canvas_item;
// Behind the pause menu: the stopped game, blurred and darkened.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float lod = 2.6;
uniform float darken = 0.42;

void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, lod).rgb;
	c += textureLod(screen, SCREEN_UV + vec2(0.003, 0.0), lod).rgb;
	c += textureLod(screen, SCREEN_UV - vec2(0.003, 0.0), lod).rgb;
	c += textureLod(screen, SCREEN_UV + vec2(0.0, 0.004), lod).rgb;
	c += textureLod(screen, SCREEN_UV - vec2(0.0, 0.004), lod).rgb;
	c /= 5.0;
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	COLOR = vec4(mix(c, vec3(grey), 0.4) * darken, 1.0);
}
