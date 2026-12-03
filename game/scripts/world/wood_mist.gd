class_name WoodMist
extends RefCounted
## Low mist lying in the dead wood (WorldSurround calls build()): soft sheets
## of it a little above the ground, thickest in the hollows, drifting slowly.
##
## - a sheet goes where the ground is lower than round it (a hollow) or, more
##   thinly, anywhere in the wood from MIST_NEAR metres past the edge walls
##   out to MIST_FAR;
## - each sheet is a flat quad turned to the slope, its edges soft and broken
##   by a drifting noise, and faded where it meets the ground and the trunks
##   (proximity fade), so it has no hard lines;
## - it is lit like everything else, so it is grey by day and goes dark at
##   night, and the scene's fog takes it at range.
##
## One MultiMesh, no shadows. Never over the player's ground, so the player
## never walks through a sheet seen edge-on.

const MIST_NEAR := 6.0
const MIST_FAR := 75.0
const SHEETS := 900

var s: WorldSurround
var rng := RandomNumberGenerator.new()
var stats := {"sheets": 0, "hollow": 0}


func _init(surround: WorldSurround) -> void:
	s = surround
	rng.seed = 4242


func build() -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var xforms: Array[Transform3D] = []
	var customs: Array[Color] = []
	var tries := 0
	while xforms.size() < SHEETS and tries < SHEETS * 20:
		tries += 1
		var p := Vector2(rng.randf_range(WorldSurround.GRID_MIN.x, WorldSurround.GRID_MAX.x),
			rng.randf_range(WorldSurround.GRID_MIN.y, WorldSurround.GRID_MAX.y))
		var d := s.play_distance(p)
		if d < MIST_NEAR or d > MIST_FAR or s.in_buildings(p):
			continue
		var g := s.spot(p)
		if g == Vector3.INF:
			continue
		# how far this spot lies below the ground 8 m round it
		var round := 0.0
		for a in 6:
			var q := p + Vector2.from_angle(a * TAU / 6.0) * 8.0
			round += s.terrain_y(q.x, q.y)
		var dip := round / 6.0 - g.y
		var hollow := dip > 0.35
		# away from the hollows the mist is patchy
		if not hollow and rng.randf() < 0.3:
			continue
		# lie with the slope
		var n := _normal(p)
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		var tilt := Vector3.UP.cross(n)
		if tilt.length() > 0.001:
			b = Basis(tilt.normalized(), Vector3.UP.angle_to(n) * 0.8) * b
		var size := rng.randf_range(9.0, 16.0) if hollow else rng.randf_range(6.0, 11.0)
		var h := rng.randf_range(0.25, 0.9) + (minf(dip, 1.5) * 0.3 if hollow else 0.0)
		xforms.append(Transform3D(b.scaled(Vector3(size, 1.0, size * rng.randf_range(0.6, 1.0))), g + Vector3(0, h, 0)))
		# custom: thickness, noise seed
		customs.append(Color(rng.randf_range(0.55, 1.0) if hollow else rng.randf_range(0.3, 0.6), rng.randf(), 0, 0))
		if hollow:
			stats["hollow"] += 1
	if xforms.is_empty():
		return stats
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	quad.material = _material()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_custom_data(i, customs[i])
	var node := MultiMeshInstance3D.new()
	node.name = "wood_mist"
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(node)
	stats["sheets"] = xforms.size()
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


func _normal(p: Vector2) -> Vector3:
	var e := 1.5
	var dx := s.terrain_y(p.x + e, p.y) - s.terrain_y(p.x - e, p.y)
	var dz := s.terrain_y(p.x, p.y + e) - s.terrain_y(p.x, p.y - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()


static func _material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.64, 0.66, 0.68);
uniform float fade_distance = 1.2;
uniform float near_fade = 7.0;
varying float thick;
varying float seed;
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}
void vertex() {
	thick = INSTANCE_CUSTOM.r;
	seed = INSTANCE_CUSTOM.g;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec2 uv = UV - 0.5;
	float edge = 1.0 - smoothstep(0.05, 0.5, length(uv));
	vec2 w = wpos.xz * 0.12 + vec2(TIME * 0.018, TIME * 0.007) + seed * 17.0;
	float n = fbm(w) * 0.75 + fbm(w * 2.7 - vec2(TIME * 0.02, 0.0)) * 0.35;
	float a = edge * smoothstep(0.2, 0.85, n) * thick * 0.6;
	// fade where it meets the ground and the trunks
	float depth = textureLod(DEPTH_TEXTURE_PLACEHOLDER, SCREEN_UV, 0.0).r;
	vec4 world = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	world.xyz /= world.w;
	a *= clamp((VERTEX.z - world.z) / fade_distance, 0.0, 1.0);
	// and close to the eye, so it never paints a flat sheet over the camera
	a *= smoothstep(1.5, near_fade, length(VERTEX));
	ALBEDO = tint;
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.5);
	ALPHA = clamp(a, 0.0, 1.0);
}
""".replace("DEPTH_TEXTURE_PLACEHOLDER", "depth_tex")
	sh.code = sh.code.replace("shadows_disabled;\n", "shadows_disabled;\nuniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;\n")
	var m := ShaderMaterial.new()
	m.shader = sh
	return m
