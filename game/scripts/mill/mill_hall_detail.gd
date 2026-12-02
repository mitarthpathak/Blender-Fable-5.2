class_name MillHallDetail
extends RefCounted
## The small things in the mill's three old halls, where the last shift left
## them (MillBuild.build calls build() after MillDetail):
##
## A  receiving bay: work gloves, a hard hat, a thermos and a lunch tin, tools
##    and rags, crushed cans, cigarette ends, docket papers, bottles;
## B  spinning hall: bobbins and yarn cones rolled across the floor, broken
##    glass and brick from the fallen floors, a dropped clipboard, rags;
## C  weaving shed: yarn cones, bobbins and shuttles on the looms and between
##    them, oil cans and wrenches by the frames, mugs and thermoses, cloth
##    offcuts, sheets of paper, a hard hat or two, cans and bottles.
##
## Each is set down on the surface really under it (SmallProps.put): on the
## floor where there is floor, on a loom, bench or cart top where there is one,
## never inside a machine. None of them has collision.

const SP = preload("res://scripts/world/small_props.gd")
const F := MillBuild.F
const CELL := 16.0
## [name, x range, z range, things on the floor, things on tops]
const ROOMS := [
	["receiving", Vector2(-9.5, 15.5), Vector2(138.5, 142.5), 45, 14],
	["spinning", Vector2(-11.5, 19.5), Vector2(143.5, 156.5), 75, 16],
	["weaving", Vector2(-43.5, 37.5), Vector2(157.5, 182.5), 170, 70],
]

static var _tm: TriangleMesh
static var _kits := {}


static func build(mi: Node3D, room_a: Node3D, deep: Node3D) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	# (the deep rooms may be hidden while the player is outside; their faces count)
	var shown := [room_a.visible, deep.visible, mi.visible]
	room_a.visible = true
	deep.visible = true
	mi.visible = true
	_tm = SP.surfaces(mi)
	room_a.visible = shown[0]
	deep.visible = shown[1]
	mi.visible = shown[2]
	_kits.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7719
	var stats := {}
	for r: Array in ROOMS:
		var room: String = r[0]
		var xr: Vector2 = r[1]
		var zr: Vector2 = r[2]
		var floor_n := 0
		var top_n := 0
		for i in 8000:
			if floor_n >= int(r[3]) and top_n >= int(r[4]):
				break
			var x := rng.randf_range(xr.x, xr.y)
			var z := rng.randf_range(zr.x, zr.y)
			if floor_n < int(r[3]):
				var p := SP.put(_tm, x, z, F, 0.05, 0.25)
				if p != Vector3.INF:
					_on_floor(room, _kit(room, p), p, rng)
					floor_n += 1
					continue
			if top_n < int(r[4]):
				var t := _top(x, z)
				if t != Vector3.INF:
					_on_top(room, _kit(room, t), t, rng)
					top_n += 1
		stats[room] = [floor_n, top_n]
	var tris := 0
	for key: String in _kits:
		var k: MillKit = _kits[key]
		tris += k.triangle_count()
		var parent := room_a if key.begins_with("receiving") else deep
		SP.finish(k, parent, "hall_props_" + key, true, 32.0)
	stats["triangles"] = tris
	stats["ms"] = Time.get_ticks_msec() - t0
	_kits.clear()
	_tm = null
	print("mill hall detail: ", stats)
	return stats


static func _kit(room: String, p: Vector3) -> MillKit:
	var key := "%s_%d_%d" % [room, floori(p.x / CELL), floori(p.z / CELL)]
	if not _kits.has(key):
		_kits[key] = MillKit.new()
	return _kits[key]


## A level top between knee and chest height at (x, z): a loom, bench, cart,
## crate or desk. Vector3.INF if there is none (or it is a slope or a lip).
static func _top(x: float, z: float) -> Vector3:
	var from := Vector3(x, F + 1.6, z)
	var hit := _tm.intersect_segment(from, Vector3(x, F + 0.5, z))
	if hit.is_empty():
		return Vector3.INF
	var at: Vector3 = hit["position"]
	if absf((hit["normal"] as Vector3).y) < 0.95:
		return Vector3.INF
	# room for the thing: the same height a hand's width each way
	for d: Vector3 in [Vector3(0.05, 0, 0), Vector3(-0.05, 0, 0), Vector3(0, 0, 0.05), Vector3(0, 0, -0.05)]:
		var h2 := _tm.intersect_segment(from + d, Vector3(x, F + 0.5, z) + d)
		if h2.is_empty() or absf((h2["position"] as Vector3).y - at.y) > 0.015:
			return Vector3.INF
	return at


# --- What goes where ---------------------------------------------------------------------

const YARN := [Color(0.85, 0.82, 0.74), Color(0.55, 0.18, 0.15), Color(0.2, 0.28, 0.45), Color(0.75, 0.6, 0.25),
	Color(0.35, 0.45, 0.3), Color(0.6, 0.6, 0.62)]


static func _on_floor(room: String, k: MillKit, p: Vector3, rng: RandomNumberGenerator) -> void:
	var yaw := rng.randf() * TAU
	var r := rng.randf()
	match room:
		"receiving":
			if r < 0.14: _gloves(k, p, yaw)
			elif r < 0.22: SP.papers(k, p, yaw, rng, rng.randi_range(1, 4), Vector2(0.15, 0.21))
			elif r < 0.34: SP.litter(k, p, rng, rng.randi_range(2, 4), 0.5)
			elif r < 0.42: SP.can(k, p, yaw, Color.from_hsv(rng.randf(), 0.6, 0.6), rng.randf() < 0.7)
			elif r < 0.5: SP.rag(k, p, yaw, rng)
			elif r < 0.58: SP.wrench(k, p, yaw)
			elif r < 0.64: SP.screwdriver(k, p, yaw)
			elif r < 0.7: _hard_hat(k, p, yaw, rng)
			elif r < 0.76: _thermos(k, p, yaw, rng.randf() < 0.5)
			elif r < 0.82: _lunch_tin(k, p, yaw, rng.randf() < 0.5)
			elif r < 0.9: SP.cardboard_box(k, p, yaw, Vector3(0.45, 0.3, 0.35), rng.randf() < 0.5)
			else: SP.bottle(k, p, Color(0.3, 0.2, 0.08), 0.26)
		"spinning":
			if r < 0.3: _bobbin(k, p, yaw, YARN[rng.randi() % YARN.size()], true)
			elif r < 0.45: _cone(k, p, YARN[rng.randi() % YARN.size()], rng.randf() < 0.5, yaw)
			elif r < 0.58: SP.brick(k, p, yaw, rng.randf() < 0.5)
			elif r < 0.66: SP.shards(k, p, rng, 8, 0.3)
			elif r < 0.74: SP.plank(k, p, yaw, rng.randf_range(0.5, 1.4))
			elif r < 0.8: SP.clipboard(k, p, yaw, rng)
			elif r < 0.88: SP.rag(k, p, yaw, rng)
			elif r < 0.94: SP.papers(k, p, yaw, rng, rng.randi_range(1, 3))
			else: SP.bucket(k, p, yaw, Color(0.4, 0.42, 0.4), true)
		_:
			if r < 0.2: _cone(k, p, YARN[rng.randi() % YARN.size()], rng.randf() < 0.6, yaw)
			elif r < 0.34: _bobbin(k, p, yaw, YARN[rng.randi() % YARN.size()], true)
			elif r < 0.42: _offcut(k, p, yaw, YARN[rng.randi() % YARN.size()], rng)
			elif r < 0.5: SP.oil_can(k, p, yaw)
			elif r < 0.56: SP.wrench(k, p, yaw)
			elif r < 0.62: _shuttle(k, p, yaw)
			elif r < 0.7: SP.papers(k, p, yaw, rng, rng.randi_range(1, 3))
			elif r < 0.76: SP.litter(k, p, rng, 3, 0.5)
			elif r < 0.81: SP.can(k, p, yaw, Color.from_hsv(rng.randf(), 0.6, 0.6), true)
			elif r < 0.85: _hard_hat(k, p, yaw, rng)
			elif r < 0.89: SP.rag(k, p, yaw, rng)
			elif r < 0.93: SP.mug(k, p, yaw, Color(0.8, 0.78, 0.7))
			elif r < 0.97: _thermos(k, p, yaw, true)
			else: SP.bottle(k, p, Color(0.25, 0.35, 0.2), 0.28)


static func _on_top(room: String, k: MillKit, p: Vector3, rng: RandomNumberGenerator) -> void:
	var yaw := rng.randf() * TAU
	var r := rng.randf()
	if room == "weaving" or room == "spinning":
		if r < 0.3: _cone(k, p, YARN[rng.randi() % YARN.size()], false, yaw)
		elif r < 0.45: _bobbin(k, p, yaw, YARN[rng.randi() % YARN.size()], true)
		elif r < 0.55: _shuttle(k, p, yaw)
		elif r < 0.63: SP.oil_can(k, p, yaw)
		elif r < 0.7: SP.rag(k, p, yaw, rng)
		elif r < 0.77: SP.mug(k, p, yaw, Color(0.75, 0.72, 0.65))
		elif r < 0.83: SP.wrench(k, p, yaw)
		elif r < 0.9: SP.clipboard(k, p, yaw, rng)
		elif r < 0.95: _thermos(k, p, yaw, false)
		else: SP.ashtray(k, p, rng)
		return
	if r < 0.2: _thermos(k, p, yaw, false)
	elif r < 0.35: _lunch_tin(k, p, yaw, false)
	elif r < 0.5: SP.clipboard(k, p, yaw, rng)
	elif r < 0.62: SP.mug(k, p, yaw)
	elif r < 0.72: _gloves(k, p, yaw)
	elif r < 0.82: SP.ashtray(k, p, rng)
	elif r < 0.9: SP.screwdriver(k, p, yaw)
	else: SP.papers(k, p, yaw, rng, 2, Vector2(0.15, 0.21))


# --- Things only the mill has ------------------------------------------------------------------

## A cone of yarn as it comes off the winder; lying on its side if `lying`.
static func _cone(k: MillKit, p: Vector3, yarn: Color, lying: bool, yaw: float) -> void:
	var c := MillKit.new()
	c.lathe("sp_cardboard", Vector3.ZERO, [Vector2(0.03, 0.0), Vector2(0.014, 0.24), Vector2(0, 0.24)], 10, Color(0.75, 0.65, 0.5))
	c.lathe("sp_cloth", Vector3(0, 0.02, 0), [Vector2(0.03, 0), Vector2(0.085, 0.01), Vector2(0.072, 0.19), Vector2(0.02, 0.2)], 14, yarn)
	var x := Transform3D(Basis(Vector3.UP, yaw), p)
	if lying:
		x = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI / 2 - 0.12), p + Vector3(0, 0.075, 0))
	k.merge(c, x)


## A wooden bobbin wound with yarn; lying on its side if `lying`.
static func _bobbin(k: MillKit, p: Vector3, yaw: float, yarn: Color, lying: bool) -> void:
	var b := MillKit.new()
	b.cylinder("sp_wood", Vector3.ZERO, Vector3(0, 0.26, 0), 0.012, 8, Color(0.75, 0.6, 0.4))
	b.cylinder("sp_wood", Vector3.ZERO, Vector3(0, 0.02, 0), 0.026, 10, Color(0.6, 0.45, 0.3))
	b.lathe("sp_cloth", Vector3(0, 0.03, 0), [Vector2(0.012, 0), Vector2(0.034, 0.03), Vector2(0.036, 0.13), Vector2(0.018, 0.19), Vector2(0.012, 0.19)], 10, yarn)
	var x := Transform3D(Basis(Vector3.UP, yaw), p)
	if lying:
		x = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI / 2), p + Vector3(0, 0.034, 0) - Basis(Vector3.UP, yaw) * Vector3(-0.13, 0, 0))
	k.merge(b, x)


## A loom shuttle: a pointed wooden boat with its pirn of weft.
static func _shuttle(k: MillKit, p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	k.obox("sp_wood", Transform3D(b, p + Vector3(0, 0.02, 0)), Vector3(0.26, 0.04, 0.045), Color(0.55, 0.38, 0.2))
	for s: float in [-1.0, 1.0]:
		k.rod("sp_metal", p + b * Vector3(s * 0.13, 0.02, 0), p + b * Vector3(s * 0.2, 0.02, 0), 0.008, 5, Color(0.6, 0.6, 0.6))
	k.rod("sp_cloth", p + b * Vector3(-0.07, 0.045, 0), p + b * Vector3(0.07, 0.045, 0), 0.012, 6, Color(0.85, 0.82, 0.74))


## A cut length of cloth from a roll, crumpled.
static func _offcut(k: MillKit, p: Vector3, yaw: float, c: Color, rng: RandomNumberGenerator) -> void:
	SP.clothes(k, p, yaw, c, rng, rng.randf_range(0.4, 0.7))


static func _hard_hat(k: MillKit, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var c: Color = [Color(0.9, 0.75, 0.1), Color(0.92, 0.92, 0.9), Color(0.8, 0.3, 0.08)][rng.randi() % 3]
	var prof := [Vector2(0.15, 0.0), Vector2(0.16, 0.008), Vector2(0.115, 0.012)]
	for i in 7:
		var a := PI / 2 * i / 6.0
		prof.append(Vector2(cos(a) * 0.112, 0.012 + sin(a) * 0.11))
	if rng.randf() < 0.5:
		k.lathe("sp_plastic", p, prof, 14, c, Vector2(1.0, 1.15))
	else:   # upside down, as it was dropped
		var h := MillKit.new()
		h.lathe("sp_plastic", Vector3.ZERO, prof, 14, c, Vector2(1.0, 1.15))
		k.merge(h, Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI - 0.3), p + Vector3(0, 0.1, 0)))


static func _thermos(k: MillKit, p: Vector3, yaw: float, lying: bool) -> void:
	var t := MillKit.new()
	t.cylinder("sp_metal", Vector3.ZERO, Vector3(0, 0.26, 0), 0.045, 12, Color(0.2, 0.32, 0.25))
	t.cylinder("sp_plastic", Vector3(0, 0.26, 0), Vector3(0, 0.07, 0), 0.048, 12, Color(0.12, 0.12, 0.12))
	var x := Transform3D(Basis(Vector3.UP, yaw), p)
	if lying:
		x = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI / 2), p + Vector3(0.16, 0.045, 0))
	k.merge(t, x)


static func _lunch_tin(k: MillKit, p: Vector3, yaw: float, open: bool) -> void:
	var b := Basis(Vector3.UP, yaw)
	SP.block(k, "sp_metal", p, yaw, Vector3(0.26, 0.1, 0.17), Color(0.15, 0.25, 0.4))
	if open:
		k.obox("sp_metal", Transform3D(b * Basis(Vector3.RIGHT, -1.9), p + b * Vector3(0, 0.12, -0.13)), Vector3(0.26, 0.012, 0.17) + Vector3(0, 0.06, 0),
			Color(0.15, 0.25, 0.4))
		SP.block(k, "sp_paper", p + Vector3(0, 0.09, 0), yaw + 0.2, Vector3(0.12, 0.012, 0.09), Color(0.85, 0.82, 0.75))
	else:
		k.cylinder("sp_metal", p + Vector3(0, 0.1, 0) - b * Vector3(0.05, 0, 0), b * Vector3(0.1, 0, 0), 0.008, 6, Color(0.6, 0.6, 0.6))


static func _gloves(k: MillKit, p: Vector3, yaw: float) -> void:
	for i in 2:
		var b := Basis(Vector3.UP, yaw + i * 0.6)
		var q := p + b * Vector3(i * 0.1, 0.0, 0.0)
		k.obox("sp_leather", Transform3D(b, q + Vector3(0, 0.014 + i * 0.02, 0)), Vector3(0.11, 0.028, 0.13), Color(0.6, 0.45, 0.25))
		k.obox("sp_leather", Transform3D(b, q + b * Vector3(0, 0, 0.11) + Vector3(0, 0.012 + i * 0.02, 0)), Vector3(0.09, 0.022, 0.09),
			Color(0.55, 0.4, 0.22))
