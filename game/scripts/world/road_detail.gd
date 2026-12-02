class_name RoadDetail
extends RefCounted
## More of the county road down to the mill (CountyRoad calls build()):
##
## - gravel and stones washed to both edges, and chunks of asphalt broken off
##   the crumbling edge;
## - the cat's-eye studs down the centre line, half of them gone;
## - twigs and sticks blown down along the verges, and dead leaves;
## - shreds of a truck tyre on the shoulder;
## - traffic cones and a sawhorse by the mill gate, some knocked flat;
## - a suitcase burst open on the west verge, its clothes in the grass;
## - a few more things thrown from cars: a cooler lid, a hubcap, a boot.
##
## Everything stands on the real ground (the town's ground meshes) and keeps
## clear of what is there already: the rail, the posts, the signs, the cars.

const SP = preload("res://scripts/world/small_props.gd")
const ROAD_X := Vector2(-0.3, 7.4)       # the paved width (as CountyRoad)
const Z_RANGE := Vector2(60.0, 119.0)
## What is solid near the road, beside the ground.
const SOLID := ["barrier", "millpole", "sign_", "car_", "jersey", "fallen_tree", "milltree", "mprop", "detail", "yard_"]

static var _ground: TriangleMesh
static var _all: TriangleMesh


## `town`: the town model; `road`: the CountyRoad node, where the new things go
## (its own signs, posts and litter count as solid too).
static func build(town: Node3D, road: Node3D) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var ground: Array = []
	var solid: Array = []
	for n in town.get_children():
		var nm := String(n.name)
		if nm.begins_with("ground_"):
			ground.append(n)
			continue
		for s: String in SOLID:
			if nm.begins_with(s):
				solid.append(n)
				break
	var gf := _faces(ground)
	_ground = _tm(gf)
	var af := gf.duplicate()
	af.append_array(_faces(solid))
	af.append_array(_faces([road]))
	_all = _tm(af)

	var rng := RandomNumberGenerator.new()
	rng.seed = 9133
	var stats := {}
	var k := MillKit.new()       # stones, asphalt, wood: textured MillKit sets
	var props := MillKit.new()   # SmallProps things
	stats["stones"] = _stones(k, rng)
	stats["cats_eyes"] = _cats_eyes(props, rng)
	stats["twigs"] = _twigs(k, rng)
	stats["tyre_shreds"] = _tyre_shreds(props, rng)
	stats["cones"] = _gate_cones(props, k, rng)
	stats["suitcase"] = _suitcase(props, rng)
	stats["thrown"] = _thrown(props, rng)
	k.build(road, "road_detail", true)
	for mi in road.get_children():
		if mi is MeshInstance3D and String(mi.name).begins_with("road_detail_"):
			(mi as MeshInstance3D).visibility_range_end = 60.0
	SP.finish(props, road, "road_props", true, 50.0)
	_ground = null
	_all = null
	stats["triangles"] = k.triangle_count() + props.triangle_count()
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


# --- Looking things up -----------------------------------------------------------------

static func _faces(nodes: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var meshes: Array = []
	for n: Node in nodes:
		if n is MeshInstance3D:
			meshes.append(n)
		meshes.append_array(n.find_children("*", "MeshInstance3D", true, false))
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var f := mi.mesh.get_faces()
		var x := mi.global_transform if mi.is_inside_tree() else mi.transform
		for i in f.size():
			f[i] = x * f[i]
		out.append_array(f)
	return out


static func _tm(faces: PackedVector3Array) -> TriangleMesh:
	var tm := TriangleMesh.new()
	if not faces.is_empty():
		tm.create_from_faces(faces)
	return tm


## The ground's height at (x, z), or NAN.
static func gy(x: float, z: float) -> float:
	var hit := _ground.intersect_segment(Vector3(x, 20, z), Vector3(x, -30, z))
	return (hit["position"] as Vector3).y if not hit.is_empty() else NAN


## A clear spot on the ground near (x, z), or Vector3.INF.
static func spot(x: float, z: float, wander := 0.2) -> Vector3:
	var y := gy(x, z)
	if is_nan(y):
		return Vector3.INF
	return SP.put(_all, x, z, y, 0.06, wander)


# --- Gravel, stones and broken edge ----------------------------------------------------

static func _stone(k: MillKit, p: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var tone := rng.randf_range(0.45, 0.8)
	var c := Color(tone, tone * rng.randf_range(0.93, 1.0), tone * rng.randf_range(0.85, 0.97))
	var h := r * rng.randf_range(0.5, 0.9)
	k.lathe("concrete", p - Vector3(0, r * 0.15, 0), [Vector2(0, 0), Vector2(r * 0.9, 0.0), Vector2(r, h * 0.35),
		Vector2(r * 0.75, h * 0.8), Vector2(r * 0.3, h), Vector2(0, h)], rng.randi_range(5, 7), c,
		Vector2(rng.randf_range(0.7, 1.3), rng.randf_range(0.7, 1.3)))


static func _stones(k: MillKit, rng: RandomNumberGenerator) -> int:
	var n := 0
	var z := Z_RANGE.x
	while z < Z_RANGE.y:
		for side in 2:
			# the edge of the tarmac and just off it: grit washed into the gutter
			var edge := ROAD_X.x if side == 0 else ROAD_X.y
			var out := -1.0 if side == 0 else 1.0
			for i in rng.randi_range(1, 3):
				var x := edge + out * rng.randf_range(-0.25, 0.6)
				var p := spot(x, z + rng.randf_range(-0.2, 0.2), 0.05)
				if p == Vector3.INF:
					continue
				_stone(k, p, rng.randf_range(0.02, 0.06) if rng.randf() < 0.8 else rng.randf_range(0.07, 0.14), rng)
				n += 1
			# a chunk of the crumbling edge broken off and lying loose
			if rng.randf() < 0.12:
				var x := edge - out * rng.randf_range(0.05, 0.3)
				var p := spot(x, z, 0.05)
				if p != Vector3.INF:
					var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.15, 0.15))
					k.obox("damaged", Transform3D(b, p + Vector3(0, 0.02, 0)),
						Vector3(rng.randf_range(0.12, 0.3), 0.045, rng.randf_range(0.1, 0.25)), Color(0.32, 0.32, 0.33))
					n += 1
		z += rng.randf_range(0.35, 0.7)
	return n


# --- Cat's eyes ---------------------------------------------------

static func _cats_eyes(props: MillKit, rng: RandomNumberGenerator) -> int:
	var x := (ROAD_X.x + ROAD_X.y) * 0.5
	var n := 0
	var z := Z_RANGE.x + 1.0
	while z < Z_RANGE.y - 1.0:
		# a cat's eye on the line, if it is still there
		if rng.randf() < 0.5:
			var sy := gy(x, z + 4.5)
			if not is_nan(sy):
				var p := Vector3(x, sy, z + 4.5)
				SP.block(props, "sp_metal", p, 0.0, Vector3(0.1, 0.018, 0.14), Color(0.55, 0.55, 0.52))
				n += 1
				for s: float in [-1.0, 1.0]:
					props.obox("sp_glass", Transform3D(Basis(Vector3.RIGHT, s * 0.5), p + Vector3(0, 0.017, s * 0.04)),
						Vector3(0.06, 0.012, 0.004), Color(1.0, 0.85, 0.5))
		z += 6.0
	return n


# --- Twigs and sticks ------------------------------------------------------------------

static func _twigs(k: MillKit, rng: RandomNumberGenerator) -> int:
	var n := 0
	for i in 110:
		var side := i % 2
		var x := ROAD_X.x - rng.randf_range(-0.6, 1.4) if side == 0 else ROAD_X.y + rng.randf_range(-0.6, 1.0)
		var p := spot(x, rng.randf_range(Z_RANGE.x, Z_RANGE.y), 0.1)
		if p == Vector3.INF:
			continue
		var yaw := rng.randf() * TAU
		var len := rng.randf_range(0.25, 0.9)
		var d := Vector3(cos(yaw), 0, sin(yaw))
		var a := p + Vector3(0, 0.012, 0) - d * len * 0.5
		var b := p + Vector3(0, 0.012 + rng.randf_range(0.0, 0.05), 0) + d * len * 0.5
		var col := Color(0.36, 0.3, 0.24).darkened(rng.randf_range(0.0, 0.3))
		k.rod("wood", a, b, rng.randf_range(0.006, 0.016), 5, col)
		# a side shoot or two
		for j in rng.randi_range(0, 2):
			var at := a.lerp(b, rng.randf_range(0.3, 0.8))
			var sd := (d.rotated(Vector3.UP, rng.randf_range(0.4, 0.9) * (1 if rng.randf() < 0.5 else -1)) + Vector3(0, 0.15, 0)).normalized()
			k.rod("wood", at, at + sd * len * rng.randf_range(0.2, 0.4), 0.005, 4, col)
		n += 1
	return n


# --- Shreds of a truck tyre -------------------------------------------------------------

static func _tyre_shreds(props: MillKit, rng: RandomNumberGenerator) -> int:
	var n := 0
	var z0 := rng.randf_range(72.0, 80.0)
	for i in 6:
		var x := ROAD_X.y + rng.randf_range(-0.9, 0.4)
		var p := spot(x, z0 + i * rng.randf_range(0.8, 2.0), 0.3)
		if p == Vector3.INF:
			continue
		var yaw := rng.randf() * TAU
		var len := rng.randf_range(0.3, 0.9)
		var b := Basis(Vector3.UP, yaw)
		# a curled strip of tread: three pieces bending up at the ends
		for s in 3:
			var t := (s - 1) * len / 3.0
			var bend := Basis(Vector3.FORWARD, (s - 1) * 0.35)
			props.obox("sp_rubber", Transform3D(b * bend, p + b * Vector3(t, 0.012 + absf(s - 1) * 0.03, 0)),
				Vector3(len / 3.0 + 0.01, 0.02, rng.randf_range(0.14, 0.22)), Color(0.06, 0.06, 0.06))
		n += 1
	return n


# --- By the gate: cones and a sawhorse -------------------------------------------------------

static func _cone(props: MillKit, p: Vector3, yaw: float, fallen: bool) -> void:
	var c := MillKit.new()
	c.obox("sp_rubber", Transform3D(Basis.IDENTITY, Vector3(0, 0.015, 0)), Vector3(0.36, 0.03, 0.36), Color(0.08, 0.08, 0.08))
	c.lathe("sp_plastic", Vector3(0, 0.03, 0), [Vector2(0.15, 0), Vector2(0.11, 0.2), Vector2(0.07, 0.4), Vector2(0.03, 0.62), Vector2(0, 0.63)],
		14, Color(0.95, 0.38, 0.06))
	c.lathe("sp_plastic", Vector3(0, 0.03, 0), [Vector2(0.105, 0.22), Vector2(0.077, 0.37)], 14, Color(0.92, 0.92, 0.9))
	var x := Transform3D(Basis(Vector3.UP, yaw), p)
	if fallen:
		x = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI / 2 - 0.25), p + Vector3(0, 0.16, 0))
	props.merge(c, x)


static func _gate_cones(props: MillKit, k: MillKit, rng: RandomNumberGenerator) -> int:
	var n := 0
	for i in 6:
		var x := lerpf(1.0, 6.4, i / 5.0) + rng.randf_range(-0.2, 0.2)
		var p := spot(x, 117.2 + rng.randf_range(-0.4, 0.4), 0.3)
		if p == Vector3.INF:
			continue
		_cone(props, p, rng.randf() * TAU, rng.randf() < 0.4)
		n += 1
	# a sawhorse, knocked askew
	var s := spot(3.6, 115.6, 0.4)
	if s != Vector3.INF:
		var b := Basis(Vector3.UP, rng.randf_range(-0.4, 0.4))
		for side: float in [-0.8, 0.8]:
			for f: float in [-1.0, 1.0]:
				var foot := s + b * Vector3(side, 0, f * 0.28)
				k.rod("wood", foot, s + b * Vector3(side, 0.85, f * 0.04), 0.03, 5, Color(0.65, 0.58, 0.48))
		k.obox("painted", Transform3D(b, s + b * Vector3(0, 0.8, 0.06)), Vector3(1.9, 0.22, 0.03), Color(0.92, 0.92, 0.88))
		for st in 5:
			k.obox("painted", Transform3D(b * Basis(Vector3.BACK, 0.7), s + b * Vector3(-0.72 + st * 0.36, 0.8, 0.077)),
				Vector3(0.09, 0.3, 0.004), Color(0.85, 0.35, 0.05))
		n += 1
	return n


# --- A suitcase burst open -------------------------------------------------------------------------

static func _suitcase(props: MillKit, rng: RandomNumberGenerator) -> int:
	var p := spot(-1.6, 93.5, 0.4)
	if p == Vector3.INF:
		return 0
	var yaw := 0.6
	var b := Basis(Vector3.UP, yaw)
	var case_col := Color(0.32, 0.12, 0.1)
	# the bottom half, and the lid fallen open behind it
	SP.block(props, "sp_leather", p, yaw, Vector3(0.7, 0.1, 0.46), case_col)
	props.obox("sp_cloth", Transform3D(b, p + Vector3(0, 0.095, 0)), Vector3(0.64, 0.012, 0.4), Color(0.55, 0.48, 0.42))
	props.obox("sp_leather", Transform3D(b * Basis(Vector3.RIGHT, -0.2), p + b * Vector3(0, 0.08, -0.47)), Vector3(0.7, 0.1, 0.46), case_col)
	props.obox("sp_metal", Transform3D(b, p + b * Vector3(0, 0.05, 0.235)), Vector3(0.16, 0.025, 0.02), Color(0.7, 0.65, 0.45))
	# what was in it, strewn down the verge
	var cols := [Color(0.25, 0.3, 0.45), Color(0.7, 0.68, 0.6), Color(0.5, 0.15, 0.15), Color(0.2, 0.2, 0.2)]
	SP.clothes(props, p + Vector3(0, 0.1, 0), yaw, cols[0], rng, 0.35)
	var n := 1
	for i in 5:
		var q := spot(p.x + rng.randf_range(-1.2, 0.6), p.z + rng.randf_range(-0.5, 2.5), 0.3)
		if q == Vector3.INF:
			continue
		if i == 3:
			SP.shoe(props, q, rng.randf() * TAU, Color(0.15, 0.1, 0.07), true)
		elif i == 4:
			SP.book(props, q, rng.randf() * TAU, Color(0.2, 0.25, 0.4))
		else:
			SP.clothes(props, q, rng.randf() * TAU, cols[(i + 1) % cols.size()], rng, rng.randf_range(0.3, 0.45))
		n += 1
	return n


# --- More thrown from cars ------------------------------------------------------------------------

static func _thrown(props: MillKit, rng: RandomNumberGenerator) -> int:
	var n := 0
	var spots := [Vector2(-1.0, 64.5), Vector2(8.0, 69.0), Vector2(-0.9, 79.0), Vector2(7.9, 84.5), Vector2(-1.2, 101.5),
		Vector2(8.1, 108.0), Vector2(-0.8, 111.5), Vector2(7.7, 96.0)]
	for i in spots.size():
		var s: Vector2 = spots[i]
		var p := spot(s.x, s.y, 0.4)
		if p == Vector3.INF:
			continue
		var yaw := rng.randf() * TAU
		match i % 4:
			0:   # a hubcap
				props.lathe("sp_metal", p, [Vector2(0, 0.0), Vector2(0.18, 0.0), Vector2(0.19, 0.012), Vector2(0.15, 0.035),
					Vector2(0.04, 0.045), Vector2(0, 0.045)], 18, Color(0.68, 0.68, 0.66))
			1:   # a cooler lid
				SP.block(props, "sp_plastic", p, yaw, Vector3(0.5, 0.05, 0.32), Color(0.85, 0.85, 0.82))
				SP.block(props, "sp_plastic", p + Vector3(0, 0.05, 0), yaw, Vector3(0.44, 0.012, 0.26), Color(0.2, 0.35, 0.6))
			2:   # a work boot on its side
				SP.shoe(props, p, yaw, Color(0.35, 0.25, 0.15), true)
			3:   # a sodden newspaper and a bottle
				SP.newspaper(props, p, yaw)
				SP.bottle(props, p + Vector3(0.4, 0, 0.1), Color(0.35, 0.2, 0.08), 0.28)
		SP.litter(props, p, rng, 2, 0.6)
		n += 1
	return n
