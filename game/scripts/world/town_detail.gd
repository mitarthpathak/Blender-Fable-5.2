class_name TownDetail
extends RefCounted
## The small things in the town's streets and yards, in 3D (the flat litter
## and leaves are decals, from WorldPass.town_details):
##
## - the sidewalks: cans, bottles, crisp packets, cigarette ends, newspapers
##   and sheets of paper blown against things, a dropped glove or shoe;
## - against the houses' walls: bin bags, boxes and crates, planks leant up,
##   bricks, bottles in a row, an old tyre, a paint tin;
## - the lawns: a tyre, a tipped bucket, planks, bricks, a rag, a child's ball;
## - the road: crushed cans, a hubcap, bits of glass.
##
## Everything is set down on the real ground (the town's ground meshes, looked
## up from above), and nothing goes where something solid already stands: a
## car, a bin, a hydrant, a tree. The player's own house and yard are left as
## they are (HouseDetail dresses those).

const SP = preload("res://scripts/world/small_props.gd")
const AREA := Rect2(-34.0, -20.0, 76.0, 77.0)        # the town inside its edge walls (x, z)
const HOME := Rect2(-2.0, -19.0, 15.0, 23.0)          # the player's house and yard
const GROUND := ["ground_sidewalks", "ground_lawns", "ground_road", "ground_paths"]
## Solid things on the ground that nothing should be put inside or under.
const SOLID := ["house_", "car_", "edge_wall", "fence_", "barrier", "jersey", "bench_", "hydrant", "mailbox",
	"pole", "streetlamp", "prop_", "trash_can", "shrub", "tree", "edgetree", "fallen_tree", "detail", "mprop",
	"yard_", "steps_ramp", "curb_ramp", "sign_", "manhole"]
const CELL := 24.0   # props are grouped in squares this size, so far ones are not drawn

static var _ground := {}   # mesh name -> TriangleMesh
static var _all: TriangleMesh
static var _walls: TriangleMesh
static var _kits := {}     # Vector2i -> MillKit


static func attach(pass_node: Node3D) -> Dictionary:
	var town := pass_node.get_node_or_null("../Town") as Node3D
	if town == null and pass_node.get("town") != null:
		town = pass_node.get("town")
	if town == null:
		return {}
	return build(town, pass_node)


static func build(town: Node3D, parent: Node3D) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	_ground.clear()
	_kits.clear()
	var all_faces := PackedVector3Array()
	for g: String in GROUND:
		var mi := town.get_node_or_null(g) as MeshInstance3D
		if mi == null:
			continue
		var f := _faces([mi])
		_ground[g] = _tm(f)
		all_faces.append_array(f)
	var solid: Array = []
	var houses: Array = []
	for n in town.get_children():
		var nm := String(n.name)
		for s: String in SOLID:
			if nm.begins_with(s):
				solid.append_array(n.find_children("*", "MeshInstance3D", true, false))
				if n is MeshInstance3D:
					solid.append(n)
				if s == "house_":
					houses.append(n)
				break
	all_faces.append_array(_faces(solid))
	_all = _tm(all_faces)
	var wall_meshes: Array = []
	for h: Node in houses:
		wall_meshes.append_array(h.find_children("*", "MeshInstance3D", true, false))
		if h is MeshInstance3D:
			wall_meshes.append(h)
	_walls = _tm(_faces(wall_meshes))

	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	var got := {"sidewalk": 0, "wall": 0, "lawn": 0, "road": 0}
	var want := {"sidewalk": 160, "wall": 70, "lawn": 50, "road": 40}
	for i in 6000:
		var x := rng.randf_range(AREA.position.x, AREA.end.x)
		var z := rng.randf_range(AREA.position.y, AREA.end.y)
		if HOME.has_point(Vector2(x, z)):
			continue
		var g := _ground_at(x, z)
		if g.is_empty():
			continue
		var kind := ""
		match g[0]:
			"ground_sidewalks", "ground_paths":
				kind = "wall" if got["wall"] < want["wall"] and _wall_near(Vector3(x, g[1], z)) != null else "sidewalk"
			"ground_lawns":
				kind = "wall" if got["wall"] < want["wall"] and _wall_near(Vector3(x, g[1], z)) != null else "lawn"
			"ground_road":
				kind = "road"
		if kind == "" or got[kind] >= want[kind]:
			continue
		var ok := false
		match kind:
			"sidewalk": ok = _sidewalk(x, g[1], z, rng)
			"wall": ok = _against_wall(x, g[1], z, rng)
			"lawn": ok = _lawn(x, g[1], z, rng)
			"road": ok = _road(x, g[1], z, rng)
		if ok:
			got[kind] += 1
		var done := true
		for k: String in want:
			if got[k] < want[k]:
				done = false
		if done:
			break
	var root := Node3D.new()
	root.name = "TownDetail"
	parent.add_child(root)
	var tris := 0
	for c: Vector2i in _kits:
		var k: MillKit = _kits[c]
		tris += k.triangle_count()
		SP.finish(k, root, "town_props_%d_%d" % [c.x, c.y], true, 55.0)
	_ground.clear()
	_kits.clear()
	_all = null
	_walls = null
	got["triangles"] = tris
	got["ms"] = Time.get_ticks_msec() - t0
	return got


# --- Looking things up -----------------------------------------------------------------

static func _faces(meshes: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for n in meshes:
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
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


## [ground mesh name, height] at (x, z): the highest ground there.
static func _ground_at(x: float, z: float) -> Array:
	var best := []
	for g: String in _ground:
		var hit := (_ground[g] as TriangleMesh).intersect_segment(Vector3(x, 30, z), Vector3(x, -30, z))
		if hit.is_empty():
			continue
		var y: float = (hit["position"] as Vector3).y
		if best.is_empty() or y > best[1]:
			best = [g, y]
	return best


## A spot on the ground with nothing standing on it: Vector3.INF if there is none.
static func _spot(x: float, z: float, y: float) -> Vector3:
	return SP.put(_all, x, z, y, 0.08, 0.3)


## The kit for the square that holds p.
static func _kit(p: Vector3) -> MillKit:
	var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	if not _kits.has(c):
		_kits[c] = MillKit.new()
	return _kits[c]


## The nearest house wall within 2.5 m of p: [point on the wall, its normal
## (outwards)], or null.
static func _wall_near(p: Vector3) -> Variant:
	var best = null
	var best_d := 2.5
	for a in 8:
		var d := Vector3(cos(a * TAU / 8), 0, sin(a * TAU / 8))
		var from := p + Vector3(0, 0.45, 0)
		var hit := _walls.intersect_segment(from, from + d * best_d)
		if hit.is_empty():
			continue
		var n := hit["normal"] as Vector3
		if absf(n.y) > 0.3:
			continue
		n.y = 0
		n = n.normalized()
		if n.dot(d) > 0:
			n = -n
		var dist := from.distance_to(hit["position"])
		if dist < best_d:
			best_d = dist
			best = [(hit["position"] as Vector3) - Vector3(0, 0.45, 0), n]
	return best


# --- What goes where ---------------------------------------------------------------------

const CAN_COLOURS := [Color(0.7, 0.1, 0.1), Color(0.15, 0.3, 0.6), Color(0.85, 0.75, 0.2), Color(0.2, 0.5, 0.25), Color(0.75, 0.75, 0.75)]


static func _sidewalk(x: float, y: float, z: float, rng: RandomNumberGenerator) -> bool:
	var p := _spot(x, z, y)
	if p == Vector3.INF:
		return false
	var k := _kit(p)
	var yaw := rng.randf() * TAU
	match rng.randi() % 9:
		0, 1:
			SP.litter(k, p, rng, rng.randi_range(2, 5), 0.6)
		2:
			SP.can(k, p, yaw, CAN_COLOURS[rng.randi() % CAN_COLOURS.size()], rng.randf() < 0.6)
		3:
			SP.newspaper(k, p, yaw)
		4:
			SP.papers(k, p, yaw, rng, rng.randi_range(1, 3))
		5:
			_bottle_lying(k, p, yaw, rng)
		6:
			SP.cigarettes(k, p, yaw)
			SP.litter(k, p, rng, 2, 0.3)
		7:
			SP.shoe(k, p, yaw, Color(0.2, 0.18, 0.16), true)
		8:
			_glove(k, p, yaw)
	return true


static func _against_wall(x: float, y: float, z: float, rng: RandomNumberGenerator) -> bool:
	var w = _wall_near(Vector3(x, y, z))
	if w == null:
		return false
	var n: Vector3 = w[1]
	var along := Vector3.UP.cross(n).normalized()
	var face := atan2(n.x, n.z)   # yaw that turns +z to face out from the wall
	var choice := rng.randi() % 9
	# how far from the wall the thing's middle stands
	var off: float = [0.35, 0.3, 0.3, 0.12, 0.2, 0.15, 0.2, 0.4, 0.15][choice]
	var at: Vector3 = (w[0] as Vector3) + n * off
	var p := _spot(at.x, at.z, y)
	if p == Vector3.INF or absf(p.y - y) > 0.3:
		return false
	# the spot must not have wandered behind the wall or far along it
	if (p - (w[0] as Vector3)).dot(n) < 0.08:
		return false
	var k := _kit(p)
	match choice:
		0:   # bin bags, two to four, slumped together
			for i in rng.randi_range(2, 4):
				_bin_bag(k, p + along * rng.randf_range(-0.45, 0.45) + n * rng.randf_range(-0.1, 0.15), rng)
		1:   # boxes
			SP.cardboard_box(k, p, face + rng.randf_range(-0.2, 0.2), Vector3(0.5, 0.36, 0.38), rng.randf() < 0.5)
			if rng.randf() < 0.6:
				SP.cardboard_box(k, p + along * 0.5, face + rng.randf_range(-0.4, 0.4), Vector3(0.4, 0.3, 0.3))
			if rng.randf() < 0.4:
				SP.cardboard_box(k, p + Vector3(0, 0.36, 0), face + rng.randf_range(-0.3, 0.3), Vector3(0.36, 0.26, 0.3))
		2:   # a crate
			_crate(k, p, face + rng.randf_range(-0.15, 0.15))
			if rng.randf() < 0.5:
				for i in rng.randi_range(2, 4):
					SP.bottle(k, p + Vector3(0, 0.42, 0) + along * (i * 0.08 - 0.12), Color(0.2, 0.35, 0.15), 0.26)
		3:   # planks leant against the wall
			for i in rng.randi_range(1, 3):
				_lean(k, p + along * (i * 0.18), n, rng.randf_range(1.4, 2.2), rng.randf_range(0.18, 0.3))
		4:   # bricks
			for i in rng.randi_range(4, 9):
				SP.brick(k, p + along * rng.randf_range(-0.4, 0.4) + n * rng.randf_range(-0.1, 0.25), rng.randf() * TAU, rng.randf() < 0.35)
		5:   # empties in a row along the wall
			for i in rng.randi_range(3, 6):
				var q := p + along * (i * 0.1)
				if rng.randf() < 0.25:
					_bottle_lying(k, q + n * 0.12, rng.randf() * TAU, rng)
				else:
					SP.bottle(k, q, [Color(0.2, 0.35, 0.15), Color(0.35, 0.2, 0.08), Color(0.8, 0.85, 0.8)][rng.randi() % 3], rng.randf_range(0.24, 0.3))
		6:   # an old tyre leant up
			_tyre(k, p, n, true)
		7:   # a pallet stood on end
			_pallet(k, p, n, along)
		8:   # a paint tin and a brush
			_paint_tin(k, p, rng)
			SP.rag(k, p + along * 0.3, rng.randf() * TAU, rng)
	return true


static func _lawn(x: float, y: float, z: float, rng: RandomNumberGenerator) -> bool:
	var p := _spot(x, z, y)
	if p == Vector3.INF:
		return false
	var k := _kit(p)
	var yaw := rng.randf() * TAU
	match rng.randi() % 8:
		0:
			_tyre(k, p, Vector3(cos(yaw), 0, sin(yaw)), false)
		1:
			SP.bucket(k, p, yaw, Color(0.45, 0.47, 0.45), true)
		2:
			SP.plank(k, p, yaw, rng.randf_range(1.0, 2.0))
			if rng.randf() < 0.5:
				SP.plank(k, p + Vector3(0.1, 0.024, 0.05), yaw + rng.randf_range(-0.3, 0.3), rng.randf_range(0.8, 1.6))
		3:
			for i in rng.randi_range(2, 5):
				SP.brick(k, p + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)), rng.randf() * TAU, rng.randf() < 0.4)
		4:
			SP.rag(k, p, yaw, rng)
		5:
			_ball(k, p, Color.from_hsv(rng.randf(), 0.7, 0.75))
		6:
			SP.can(k, p, yaw, CAN_COLOURS[rng.randi() % CAN_COLOURS.size()], true)
			SP.litter(k, p, rng, 2, 0.5)
		7:
			SP.papers(k, p, yaw, rng, rng.randi_range(1, 2))
	return true


static func _road(x: float, y: float, z: float, rng: RandomNumberGenerator) -> bool:
	var p := _spot(x, z, y)
	if p == Vector3.INF:
		return false
	var k := _kit(p)
	var yaw := rng.randf() * TAU
	match rng.randi() % 5:
		0, 1:
			SP.can(k, p, yaw, CAN_COLOURS[rng.randi() % CAN_COLOURS.size()], true)
		2:
			_hubcap(k, p, yaw)
		3:
			SP.shards(k, p, rng, 10, 0.4)
		4:
			SP.papers(k, p, yaw, rng, 1)
	return true


# --- Things only the town has ----------------------------------------------------------

static func _bin_bag(k: MillKit, p: Vector3, rng: RandomNumberGenerator) -> void:
	var r := rng.randf_range(0.22, 0.3)
	var h := rng.randf_range(0.45, 0.65)
	var sq := Vector2(rng.randf_range(0.85, 1.15), rng.randf_range(0.85, 1.15))
	k.lathe("sp_plastic", p, [Vector2(0, 0), Vector2(r * 0.8, 0.0), Vector2(r, h * 0.25), Vector2(r * 0.95, h * 0.6),
		Vector2(r * 0.6, h * 0.85), Vector2(r * 0.15, h * 0.92), Vector2(r * 0.12, h), Vector2(0, h)], 10,
		Color(0.03, 0.03, 0.035), sq)


static func _crate(k: MillKit, p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var s := Vector3(0.6, 0.42, 0.42)
	for side in 4:
		var d := b * Basis(Vector3.UP, side * PI / 2)
		var half := (s.z if side % 2 == 0 else s.x) * 0.5
		var long := s.x if side % 2 == 0 else s.z
		for slat in 3:
			k.obox("sp_rawwood", Transform3D(d, p + d * Vector3(0, 0.06 + slat * 0.14, half)), Vector3(long, 0.1, 0.018), Color(0.7, 0.62, 0.5))
	k.obox("sp_rawwood", Transform3D(b, p + Vector3(0, 0.01, 0)), Vector3(s.x, 0.02, s.z), Color(0.6, 0.53, 0.42))


## A board leant against a wall whose outward normal is n.
static func _lean(k: MillKit, foot: Vector3, n: Vector3, length: float, width: float) -> void:
	var top := foot - n * (length * 0.3) + Vector3(0, length * 0.95, 0)
	var up := (top - foot).normalized()
	var side := up.cross(n).normalized()
	var fwd := side.cross(up).normalized()
	k.obox("sp_rawwood", Transform3D(Basis(side, up, fwd), (foot + top) * 0.5), Vector3(width, length, 0.025), Color(0.72, 0.65, 0.55))


static func _tyre(k: MillKit, p: Vector3, n: Vector3, standing: bool) -> void:
	var t := MillKit.new()
	t.lathe("sp_rubber", Vector3.ZERO, [Vector2(0.2, -0.09), Vector2(0.3, -0.1), Vector2(0.33, -0.05), Vector2(0.33, 0.05),
		Vector2(0.3, 0.1), Vector2(0.2, 0.09), Vector2(0.2, -0.09)], 16, Color(0.07, 0.07, 0.07))
	var x: Transform3D
	if standing:
		# on its tread, leant back against the wall a little
		var face := Basis.looking_at(-n, Vector3.UP) * Basis(Vector3.RIGHT, PI / 2 - 0.25)
		x = Transform3D(face, p + Vector3(0, 0.33, 0) - n * 0.03)
	else:
		x = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.1, 0))
	k.merge(t, x)


static func _pallet(k: MillKit, p: Vector3, n: Vector3, along: Vector3) -> void:
	var up := (Vector3.UP - n * 0.2).normalized()
	var fwd := along.cross(up).normalized()
	var b := Basis(along, up, fwd)
	var c := p + Vector3(0, 0.58, 0) - n * 0.06
	for i in 5:
		k.obox("sp_rawwood", Transform3D(b, c + b * Vector3(0, -0.5 + i * 0.25, 0.05)), Vector3(0.8, 0.09, 0.02), Color(0.7, 0.62, 0.5))
	for s: float in [-0.35, 0.0, 0.35]:
		k.obox("sp_rawwood", Transform3D(b, c + b * Vector3(s, 0, -0.03)), Vector3(0.09, 1.15, 0.08), Color(0.62, 0.55, 0.45))


static func _paint_tin(k: MillKit, p: Vector3, rng: RandomNumberGenerator) -> void:
	var c := Color.from_hsv(rng.randf(), 0.4, 0.7)
	k.cylinder("sp_metal", p, Vector3(0, 0.19, 0), 0.09, 14, Color(0.55, 0.55, 0.52))
	k.cylinder("sp_paper", p + Vector3(0, 0.03, 0), Vector3(0, 0.12, 0), 0.0915, 14, c, false)
	k.cylinder("sp_plastic", p + Vector3(0, 0.15, 0), Vector3(0, 0.042, 0), 0.0925, 14, c.darkened(0.3), false)


static func _bottle_lying(k: MillKit, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, yaw)
	var ax := b * Vector3(1, 0, 0)
	var col: Color = [Color(0.2, 0.35, 0.15), Color(0.35, 0.2, 0.08), Color(0.8, 0.85, 0.8)][rng.randi() % 3]
	k.cylinder("sp_glass", p + Vector3(0, 0.036, 0) - ax * 0.12, ax * 0.17, 0.036, 10, col)
	k.cylinder("sp_glass", p + Vector3(0, 0.036, 0) + ax * 0.05, ax * 0.05, 0.036, 10, col, false, 0.013)
	k.cylinder("sp_glass", p + Vector3(0, 0.036, 0) + ax * 0.1, ax * 0.05, 0.013, 8, col)


static func _glove(k: MillKit, p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	k.obox("sp_cloth", Transform3D(b, p + Vector3(0, 0.012, 0)), Vector3(0.1, 0.024, 0.12), Color(0.35, 0.3, 0.22))
	for f in 4:
		k.obox("sp_cloth", Transform3D(b * Basis(Vector3.UP, (f - 1.5) * 0.12), p + b * Vector3(-0.036 + f * 0.024, 0.01, 0.1)),
			Vector3(0.02, 0.02, 0.08), Color(0.35, 0.3, 0.22))


static func _ball(k: MillKit, p: Vector3, c: Color) -> void:
	var prof := []
	for i in 9:
		var a := -PI / 2 + PI * i / 8.0
		prof.append(Vector2(cos(a) * 0.1, 0.1 + sin(a) * 0.1))
	k.lathe("sp_plastic", p, prof, 12, c)


static func _hubcap(k: MillKit, p: Vector3, yaw: float) -> void:
	k.lathe("sp_metal", p, [Vector2(0, 0.0), Vector2(0.18, 0.0), Vector2(0.19, 0.012), Vector2(0.15, 0.035), Vector2(0.04, 0.045), Vector2(0, 0.045)],
		18, Color(0.7, 0.7, 0.7))
