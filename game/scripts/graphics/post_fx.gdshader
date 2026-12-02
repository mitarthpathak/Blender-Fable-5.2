shader_type canvas_item;
// The film the picture is printed on (scripts/graphics/graphics_extras.gd):
// fine grain that lives in the shadows, a soft vignette, cool shadows and
// warm lights, a gentle S-curve, and on High a trace of chromatic
// aberration towards the edges of the frame. Drawn under every HUD and menu.

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform bool high = true;
uniform float grain_time = 0.0;
uniform float grain = 0.045;
uniform float vignette = 0.2;
uniform float aberration = 0.0018;
uniform vec3 shadow_tint = vec3(0.94, 0.99, 1.06);
uniform vec3 light_tint = vec3(1.04, 1.0, 0.95);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 from_centre = uv - 0.5;
	vec3 c;
	if (high) {
		vec2 shift = from_centre * dot(from_centre, from_centre) * aberration * 8.0;
		c.r = texture(screen, uv + shift).r;
		c.g = texture(screen, uv).g;
		c.b = texture(screen, uv - shift).b;
	} else {
		c = texture(screen, uv).rgb;
	}
	float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
	// split tone: cool in the shadows, warm in the lights, the brightness kept
	// (it used to take 14 to 20 % off every frame of an already dark game)
	vec3 toned = c * mix(shadow_tint, light_tint, smoothstep(0.05, 0.6, luma));
	float toned_luma = dot(toned, vec3(0.2126, 0.7152, 0.0722));
	c = toned * (luma / max(toned_luma, 0.0001));
	// a little contrast in the lights only: the darks are left as they are
	vec3 curved = c * c * (3.0 - 2.0 * clamp(c, 0.0, 1.0));
	c = mix(c, max(c, curved), 0.18 * smoothstep(0.35, 0.7, luma));
	// vignette, only towards the corners
	float v = 1.0 - vignette * smoothstep(0.4, 0.95, length(from_centre * vec2(1.25, 1.0)));
	c *= v;
	// grain: per pixel, new every frame, strongest in the darks
	vec2 px = floor(FRAGCOORD.xy);
	float n = hash(px + fract(grain_time * 7.31) * 913.0) - 0.5;
	c += n * grain * (1.0 - smoothstep(0.0, 0.7, luma)) * 0.9 + n * grain * 0.2;
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
