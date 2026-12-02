class_name WoodFungi
extends RefCounted
## What grows on the dead wood (WorldSurround calls build(), after WoodFloor
## has laid the logs and stumps):
##
## - bracket fungus in tiers up the sides of the stumps and along the logs,
##   brown and ochre shelves with a pale growing rim;
## - clusters of small capped mushrooms on top of the logs and in the moss
##   round the stumps' feet, tan, honey and rust coloured;
## - a few rings and tufts of them on the ground at the trees' feet.
##
## Two MultiMeshes coloured per instance, gone past FADE metres. Nothing has
## collision.

const FADE := 45.0
## The log mesh is 1 m long, radius 0.05 at its thick end tapering to 0.032.
const LOG_R := Vector2(0.05, 0.032)

var s: WorldSurround
var rng := RandomNumberGenerator.new()
var _brackets: Array[Transform3D] = []
var _bracket_cols: Array[Color] = []
var _caps: Array[Transform3D] = []
var _cap_cols: Array[Color] = []
var stats := {"brackets": 0, "mushrooms": 0}


func _init(surround: WorldSurround) -> void:
	s = surround
	rng.seed = 5150


func build() -> Dictionary:
	var t0 := Time.get_ticks_msec()
	for l: Array in s.fallen_logs:
		if rng.randf() < 0.75:
			_on_log(l)
	for st: Array in s.stumps:
		if rng.randf() < 0.8:
			_on_stump(st[0], st[1])
	var n := 0
	for xf in s.tree_xforms:
		if rng.randf() < 0.06:
			var at := Vector2(xf.origin.x, xf.origin.z) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.5, 1.5)
			if s.play_distance(at) > 2.0:
				var g := s.spot(at)
				if g != Vector3.INF:
					_cluster(g, Vector3.UP, rng.randi_range(4, 11), 0.25)
					n += 1
	_commit(_brackets, _bracket_cols, _bracket_mesh(), "wood_brackets")
	_commit(_caps, _cap_cols, _mushroom_mesh(), "wood_mushrooms")
	stats["brackets"] = _brackets.size()
	stats["mushrooms"] = _caps.size()
	stats["tree_feet"] = n
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


func _on_log(l: Array) -> void:
	var centre: Vector3 = l[0]
	var along: Vector3 = l[1]
	var up: Vector3 = l[2]
	var length: float = l[3]
	var thick: float = l[4]
	var side := along.cross(up).normalized()
	# a run of brackets along one flank
	var flank := side if rng.randf() < 0.5 else -side
	var u0 := rng.randf_range(-0.4, 0.1)
	for i in rng.randi_range(3, 9):
		var u := clampf(u0 + i * rng.randf_range(0.03, 0.08), -0.48, 0.48)
		var r := lerpf(LOG_R.x, LOG_R.y, u + 0.5) * thick
		var ang := rng.randf_range(-0.5, 0.7)          # round the flank, towards the top
		var out := (flank * cos(ang) + up * sin(ang)).normalized()
		var at := centre + along * (u * length) + out * r * 0.92
		_bracket(at, out, rng.randf_range(0.6, 1.3))
	# caps on the top, in a clump or two
	for c in rng.randi_range(0, 2):
		var u := rng.randf_range(-0.4, 0.4)
		var r := lerpf(LOG_R.x, LOG_R.y, u + 0.5) * thick
		var at := centre + along * (u * length) + up * r * 0.95
		_cluster(at, up, rng.randi_range(3, 8), 0.12)


func _on_stump(xf: Transform3D, h: float) -> void:
	var sc := xf.basis.get_scale().x
	var up := xf.basis.y.normalized()
	# tiers of shelves up one side: the trunk is radius ~0.27 at its foot,
	# 0.22 at its break (StumpMesh)
	var a0 := rng.randf() * TAU
	for i in rng.randi_range(3, 7):
		var t := rng.randf_range(0.15, 0.85)
		var y := h * t
		var r := lerpf(0.29, 0.22, t) * sc
		var a := a0 + rng.randf_range(-0.9, 0.9)
		var out := (xf.basis * Vector3(cos(a), 0, sin(a))).normalized()
		_bracket(xf.origin + up * y * sc + out * r * 0.95, out, rng.randf_range(0.6, 1.15) * sc)
	# a clump at the foot
	if rng.randf() < 0.6:
		var a := rng.randf() * TAU
		var p := xf.origin + (xf.basis * Vector3(cos(a), 0, sin(a))).normalized() * 0.45 * sc
		var g := s.spot(Vector2(p.x, p.z))
		if g != Vector3.INF:
			_cluster(g, Vector3.UP, rng.randi_range(4, 9), 0.18)


## A shelf sticking out along `out`, level (it grows flat whatever the bark
## does).
func _bracket(at: Vector3, out: Vector3, size: float) -> void:
	var flat := Vector3(out.x, 0, out.z)
	if flat.length() < 0.2:
		return                                      # on the very top: none
	flat = flat.normalized()
	var b := Basis.looking_at(flat, Vector3.UP, true) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.05))
	b = b * Basis(Vector3.FORWARD, rng.randf_range(-0.15, 0.15))
	_brackets.append(Transform3D(b.scaled(Vector3(size, size * rng.randf_range(0.8, 1.2), size)), at))
	var cols := [Color(0.42, 0.3, 0.18), Color(0.55, 0.4, 0.22), Color(0.35, 0.28, 0.22), Color(0.6, 0.5, 0.35)]
	_bracket_cols.append((cols[rng.randi_range(0, cols.size() - 1)] as Color) * rng.randf_range(0.55, 0.8))


## n little mushrooms round `at` on a surface facing `up`.
func _cluster(at: Vector3, up: Vector3, n: int, spread: float) -> void:
	var col: Color = [Color(0.72, 0.58, 0.38), Color(0.78, 0.6, 0.3), Color(0.55, 0.32, 0.2), Color(0.82, 0.76, 0.62)][rng.randi_range(0, 3)]
	var tangent := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var bitangent := up.cross(tangent)
	for i in n:
		var off := (tangent * rng.randf_range(-1, 1) + bitangent * rng.randf_range(-1, 1)) * spread * rng.randf()
		var lean := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.35))
		var b := _align(up) * lean * Basis(Vector3.UP, rng.randf() * TAU)
		var sz := rng.randf_range(0.5, 1.4)
		_caps.append(Transform3D(b.scaled(Vector3(sz, sz * rng.randf_range(0.8, 1.4), sz)), at + off - up * 0.01))
		_cap_cols.append(col * rng.randf_range(0.8, 1.15))


func _align(up: Vector3) -> Basis:
	var axis := Vector3.UP.cross(up)
	if axis.length() < 0.001:
		return Basis()
	return Basis(axis.normalized(), Vector3.UP.angle_to(up))


func _commit(xforms: Array[Transform3D], cols: Array[Color], mesh: Mesh, nm: String) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])
	var node := MultiMeshInstance3D.new()
	node.name = nm
	node.multimesh = mm
	node.visibility_range_end = FADE
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(node)


## A shelf about 12 cm out from the bark (+z), 18 cm wide: flat on top,
## rounded under, ridged in growth bands with a pale rim (vertex colour,
## tinted per instance).
func _bracket_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 10
	var bands := 4
	var ring := func(b: int, i: int, top: bool) -> Vector3:
		var t := float(b) / bands
		var a := PI * float(i) / seg
		var rx := 0.09 * t
		var rz := 0.12 * t
		var y := (0.012 - 0.008 * t + 0.004 * sin(t * 12.0)) if top else -0.02 * (1.0 - t * t)
		return Vector3(-cos(a) * rx, y, sin(a) * rz)
	for b in bands:
		var c0 := Color(0.55, 0.5, 0.45).lerp(Color.WHITE, 0.0) if b < bands - 1 else Color(1.15, 1.08, 0.95)
		var c1 := Color(0.8, 0.74, 0.68) if b < bands - 2 else Color(1.15, 1.08, 0.95)
		for i in seg:
			for top: bool in [true, false]:
				var a: Vector3 = ring.call(b, i, top)
				var bb: Vector3 = ring.call(b, i + 1, top)
				var c: Vector3 = ring.call(b + 1, i + 1, top)
				var d: Vector3 = ring.call(b + 1, i, top)
				var quad := [a, bb, c, a, c, d] if top else [a, c, bb, a, d, c]
				for k in 6:
					st.set_color(c0 if k == 0 or k == 3 or (top and k == 1) else c1)
					st.add_vertex(quad[k])
	# the rim: join top and underside at the outer band
	for i in seg:
		var a: Vector3 = ring.call(bands, i, true)
		var bb: Vector3 = ring.call(bands, i + 1, true)
		var c: Vector3 = ring.call(bands, i + 1, false)
		var d: Vector3 = ring.call(bands, i, false)
		for v in [a, c, bb, a, d, c]:
			st.set_color(Color(1.2, 1.12, 1.0))
			st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, _material())
	return mesh


## A mushroom 5 cm tall: a pale stem and a domed cap, gills under it.
func _mushroom_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(st, [Vector2(0.006, 0.0), Vector2(0.005, 0.04), Vector2(0.0045, 0.05)], 6, Color(1.3, 1.25, 1.15))
	_lathe(st, [Vector2(0.004, 0.046), Vector2(0.02, 0.044), Vector2(0.022, 0.05), Vector2(0.018, 0.058),
		Vector2(0.009, 0.064), Vector2(0.0, 0.066)], 8, Color.WHITE)
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, _material())
	return mesh


func _lathe(st: SurfaceTool, prof: Array, seg: int, col: Color) -> void:
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		for j in prof.size() - 1:
			var p0: Vector2 = prof[j]
			var p1: Vector2 = prof[j + 1]
			var v := [Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x), Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x),
				Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x), Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x)]
			for k in [0, 2, 1, 0, 3, 2]:
				st.set_color(col)
				st.add_vertex(v[k])


func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.75
	return m
