// Shared by the car and tree shaders (scripts/world/car_tree_detail.gd).

// A seamless fbm noise texture (R) sampled three ways and blended by the
// surface normal, so patterns follow the surface without UV seams or stretch.
float tri_noise(sampler2D tex, vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 1e-4);
	return texture(tex, p.zy * scale).r * w.x
		+ texture(tex, p.xz * scale).r * w.y
		+ texture(tex, p.xy * scale).r * w.z;
}

// Rain beads: the droplet texture holds a dome normal in RG and coverage in B.
// On tops the beads are round; on upright faces they are drawn out downwards.
// Returns the world-space tilt of the bead in xyz and its coverage in w.
vec4 rain_beads(sampler2D drops, vec3 p, vec3 n, float scale) {
	vec3 a = abs(n);
	vec4 d;
	if (a.y > 0.6) {
		d = texture(drops, p.xz * scale);
		vec2 t = d.rg * 2.0 - 1.0;
		return vec4(t.x, 0.0, t.y, d.b);
	} else if (a.x > a.z) {
		d = texture(drops, vec2(p.z * scale, p.y * scale * 0.45));
		vec2 t = d.rg * 2.0 - 1.0;
		return vec4(0.0, t.y, t.x, d.b);
	}
	d = texture(drops, vec2(p.x * scale, p.y * scale * 0.45));
	vec2 t = d.rg * 2.0 - 1.0;
	return vec4(t.x, t.y, 0.0, d.b);
}

// Wind in the bare trees: the whole crown leans and recovers with the gusts,
// and every limb moves on its own phase, more the further out it reaches.
// rel is the point's offset from the tree's foot, base the foot (world space).
vec3 tree_wind(vec3 rel, vec3 base, float t, float strength) {
	float ph = dot(base.xz, vec2(0.173, 0.291));
	float h = max(rel.y - 1.0, 0.0);
	float r = length(rel.xz);
	vec2 dir = normalize(vec2(0.8, 0.45));
	float gust = 0.6 + 0.4 * sin(t * 0.31 + ph) * sin(t * 0.17 + ph * 2.3);
	float lean = h * h * 0.0032;
	float sway = sin(t * 0.9 + ph) * 0.55 + sin(t * 1.9 + ph * 1.3) * 0.25;
	vec3 off = vec3(dir.x, 0.0, dir.y) * lean * (gust + sway * gust * 0.6);
	float bp = ph + rel.x * 0.9 + rel.z * 0.7 + rel.y * 0.3;
	float limb = (r * r * 0.003 + r * 0.004) * smoothstep(0.8, 3.0, rel.y);
	off += vec3(sin(t * 2.1 + bp), sin(t * 2.7 + bp * 1.3) * 0.5, cos(t * 1.8 + bp * 0.8)) * limb * gust;
	return off * strength;
}

// The same three-way blend for a colour texture.
vec4 tri_rgba(sampler2D tex, vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 1e-4);
	return texture(tex, p.zy * scale) * w.x + texture(tex, p.xz * scale) * w.y + texture(tex, p.xy * scale) * w.z;
}

// A normal-map value from a photo texture, reading brightness as height
// (the light ridges of bark stand out of its dark furrows).
vec3 normal_from_photo(sampler2D tex, vec2 uv, float strength) {
	vec2 px = 1.5 / vec2(textureSize(tex, 0));
	float l = dot(texture(tex, uv - vec2(px.x, 0.0)).rgb, vec3(0.333));
	float r = dot(texture(tex, uv + vec2(px.x, 0.0)).rgb, vec3(0.333));
	float d = dot(texture(tex, uv - vec2(0.0, px.y)).rgb, vec3(0.333));
	float u = dot(texture(tex, uv + vec2(0.0, px.y)).rgb, vec3(0.333));
	return vec3(clamp(vec2(l - r, u - d) * strength, -1.0, 1.0) * 0.5 + 0.5, 1.0);
}
