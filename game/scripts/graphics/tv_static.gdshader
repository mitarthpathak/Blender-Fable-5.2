shader_type spatial;
// The television in the living room: snow, a slow rolling bar, scan lines,
// the picture bulging at the corners of the tube. `level` follows the set's
// flickering light (main.gd's light_tv_flicker).
render_mode unshaded, cull_back, shadows_disabled;

uniform float level = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	uv *= 1.0 + 0.08 * dot(uv, uv);                       // the tube's curve
	float inside = step(abs(uv.x), 1.0) * step(abs(uv.y), 1.0);
	vec2 cell = floor((uv * 0.5 + 0.5) * vec2(180.0, 135.0));
	float t = floor(TIME * 30.0);
	float snow = hash(cell + t * 17.0);
	float lines = 0.82 + 0.18 * sin((uv.y * 0.5 + 0.5) * 135.0 * 3.14159);
	float bar = 1.0 - 0.35 * smoothstep(0.0, 0.12, 0.12 - abs(fract(uv.y * 0.25 - TIME * 0.12) - 0.5));
	float corner = 1.0 - smoothstep(0.75, 1.15, length(uv * vec2(0.85, 1.0)));
	float v = snow * lines * bar * corner * inside;
	vec3 tint = vec3(0.78, 0.86, 1.0);
	ALBEDO = tint * v * clamp(level, 0.0, 1.2);     // unshaded: what is written here is what shows
}
