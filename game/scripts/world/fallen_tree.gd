class_name FallenTree
extends RefCounted
## The tree across the east end of Ashgrove (plan.BLOCKERS "fallen_tree",
## built by projects/03-town/tk/street_kit.py blockers()), told so a player
## can read how it came down (WorldPass.build calls attach() after RoadEdges):
##
## - where it failed: rotten at the heart (a dark punky core on the stump and
##   on the butt, bracket fungus on the stump's shaded side), snapped about
##   80 cm up. The fibres on the side away from the fall tore out long, on the
##   stump and on the top of the butt they match; the side it hinged on
##   crushed short. Chips and bark lie between them, a strip of bark hangs;
## - its weight: the butt drove down into the ground beside the stump (a
##   crater of thrown earth and broken turf), the trunk crushed the curb where
##   it crosses it, limbs snapped under it lie pinned on the road, and the
##   asphalt is gouged where they struck;
## - L9's fence: splintered where the crown came down on it (the generator
##   flattens the bay; the broken ends and the shards are here);
## - collision that follows it: the generator blocks only the trunk. Every
##   limb as thick as a wrist that lies low enough to walk into gets a box
##   here, so where the tree looks in the way, it is, and nowhere else.
##
## Everything is placed from the tree mesh as the town loads it, so a
## re-exported town keeps it.

const CELL := 0.35                  # the limb collision's grid
const THICK := 0.06                 # a limb at least this thick (its tube's ring edge) stops a walker
const LIMB_TOP := 1.75              # higher than this off the ground, the player walks under it
const STEP := 0.12                  # lower than this, it is stepped over

## The trunk's limb boxes and the low thick points of the tree, for the
## self-test (town.gd): [Vector3 lo, Vector3 hi] and Vector3s.
static var limb_boxes: Array = []
static var low_points: PackedVector3Array = []

var wp: WorldPass
var rng := RandomNumberGenerator.new()
var stats := {}
var root: Node3D
var tree: MeshInstance3D
var stump: MeshInstance3D
var axis: Vector3                   # along the trunk, from the butt to the crown
var fall: Vector3                   # the way it fell, level
var _ground_cache := {}
var _broken_limbs: Array = []       # [a, b, radius]: limbs that broke off, lying on the ground
var _fence_span := Vector2.ZERO
var _skip: Array[RID] = []


static func attach(world_pass: WorldPass) -> Dictionary:
	limb_boxes.clear()
	low_points.clear()
	if world_pass.town == null:
		return {}
	var f := FallenTree.new()
	f.wp = world_pass
	return f.build()


func build() -> Dictionary:
	tree = wp.town.find_child("fallen_tree", true, false) as MeshInstance3D
	stump = wp.town.find_child("fallen_tree_stump", true, false) as MeshInstance3D
	if tree == null or stump == null:
		return {}
	var t0 := Time.get_ticks_msec()
	rng.seed = 909
	root = Node3D.new()
	root.name = "FallenTreeDetail"
	wp.add_child(root)
	axis = tree.global_transform.basis.y.normalized()
	fall = Vector3(axis.x, 0.0, axis.z).normalized()
	# rays for the ground pass through the tree's own colliders
	for n in wp.town.find_children("*", "CollisionObject3D", true, false):
		if "fallen_tree" in String(n.name) or "fallen_tree" in String(n.get_parent().name):
			_skip.append((n as CollisionObject3D).get_rid())
	_fence_limb()
	_limbs()
	_failure()
	_weight()
	_fence()
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


## The ground under (x, z), the tree and the town's edge walls looked through.
func ground(x: float, z: float) -> float:
	var key := Vector2i(roundi(x * 10.0), roundi(z * 10.0))
	if _ground_cache.has(key):
		return _ground_cache[key]
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 6.0, z), Vector3(x, -10.0, z))
	q.collision_mask = 1
	var skip := _skip.duplicate()
	var y := -0.45
	for i in 8:
		q.exclude = skip
		var hit := wp.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			break
		var n := hit["collider"] as Node
		if String(n.name).begins_with("edge_wall") or "fallen_tree" in String(n.name):
			skip.append(hit["rid"])
			continue
		y = (hit["position"] as Vector3).y
		break
	_ground_cache[key] = y
	return y


func _surface_name(x: float, z: float) -> String:
	var h := wp._surface(x, z)
	return String(h[0]) if not h.is_empty() else ""


## Where the crown came down on L9's fence (the stretch the generator
## flattened: plan street_kit.fallen_tree_crush), and the limb that did it:
## it broke off and lies across the flattened bay, from the crown over the
## sidewalk into the yard.
func _fence_limb() -> void:
	var xf := tree.global_transform
	var xs: Array[float] = []
	var crown := Vector3.INF
	for si in tree.mesh.get_surface_count():
		for v: Vector3 in tree.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
			var w := xf * v
			if absf(w.z - 8.35) < 0.35 and w.y > -0.5 and w.y < 0.75 and w.x > 28.0 and w.x < 38.5:
				xs.append(w.x)
	if xs.is_empty():
		return
	xs.sort()
	_fence_span = Vector2(xs[0] - 0.3, xs[-1] + 0.3)
	stats["fence_crushed"] = [snappedf(_fence_span.x, 0.01), snappedf(_fence_span.y, 0.01)]
	var mid := (_fence_span.x + _fence_span.y) * 0.5
	# from the crown's edge on the road, over the curb and the sidewalk, into the yard
	var a := Vector3(mid - 0.9, 0, 11.4)
	var b := Vector3(mid + 0.5, 0, 7.0)
	var r := 0.085
	a.y = ground(a.x, a.z) + r * 0.9
	b.y = ground(b.x, b.z) + r * 0.7
	_broken_limbs.append([a, b, r])


# --- Collision -----------------------------------------------------------------------------------

## Boxes on a 35 cm grid wherever a limb as thick as a wrist lies between
## 12 cm and 1.75 m off the ground; runs along x merged.
func _limbs() -> void:
	var xf := tree.global_transform
	var cells := {}         # Vector2i -> top y
	for si in tree.mesh.get_surface_count():
		var arrays := tree.mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var count := idx.size() if idx.size() > 0 else v.size()
		for t in range(0, count, 3):
			var a := xf * v[idx[t] if idx.size() > 0 else t]
			var b := xf * v[idx[t + 1] if idx.size() > 0 else t + 1]
			var c := xf * v[idx[t + 2] if idx.size() > 0 else t + 2]
			if minf(a.distance_to(b), minf(b.distance_to(c), c.distance_to(a))) < THICK:
				continue
			for p: Vector3 in [a, b, c, (a + b + c) / 3.0, (a + b) * 0.5, (b + c) * 0.5, (c + a) * 0.5]:
				var g := ground(p.x, p.z)
				var h := p.y - g
				if h < STEP or h > LIMB_TOP:
					continue
				low_points.append(p)
				var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
				cells[key] = maxf(float(cells.get(key, -INF)), p.y)
	for e: Array in _broken_limbs:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var r: float = e[2]
		for k in 24:
			var p: Vector3 = a.lerp(b, k / 23.0) + Vector3.UP * r
			low_points.append(p)
			var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
			cells[key] = maxf(float(cells.get(key, -INF)), p.y)
	var body := StaticBody3D.new()
	body.name = "fallen_tree_limbs"
	body.collision_layer = 1
	root.add_child(body)
	var done := {}
	var keys := cells.keys()
	keys.sort()
	for key: Vector2i in keys:
		if done.has(key):
			continue
		var top: float = cells[key]
		var end := key
		while cells.has(end + Vector2i(1, 0)) and absf(float(cells[end + Vector2i(1, 0)]) - top) < 0.25:
			end += Vector2i(1, 0)
			top = maxf(top, cells[end])
			done[end] = true
		done[key] = true
		var x0 := key.x * CELL
		var x1 := (end.x + 1) * CELL
		var z0 := key.y * CELL
		var z1 := z0 + CELL
		var g := minf(ground(x0 + 0.1, (z0 + z1) * 0.5), ground(x1 - 0.1, (z0 + z1) * 0.5))
		var lo := Vector3(x0, g - 0.05, z0)
		var hi := Vector3(x1, top + 0.04, z1)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = hi - lo
		cs.shape = box
		cs.position = (lo + hi) * 0.5
		body.add_child(cs)
		limb_boxes.append([lo, hi])
	stats["limb_boxes"] = limb_boxes.size()
	stats["low_points"] = low_points.size()


# --- Where it failed -------------------------------------------------------------------------------

func _failure() -> void:
	var g := Geo.new()
	var s0 := stump.global_position
	var top := Vector3(s0.x, -0.45 - 0.1 + 0.9, s0.z)      # the stump's top (street_kit: G - 0.1, 0.9 tall)
	# the punky heart, dark and crumbled, a little below the splinters
	g.disc("rot", top + Vector3.UP * 0.012, Vector3.UP, 0.19, 12, rng, 0.03)
	g.disc("rot_edge", top + Vector3.UP * 0.006, Vector3.UP, 0.25, 14, rng, 0.0)
	# the stump: long fibres on the side away from the fall, crushed short on the hinge
	var up := Vector3.UP
	for i in 26:
		var ang := TAU * (i + rng.randf_range(-0.3, 0.3)) / 26.0
		var dir := Vector3(cos(ang), 0, sin(ang))
		var back := maxf(0.0, -dir.dot(fall))             # 1 on the side away from the fall
		var r := rng.randf_range(0.24, 0.32)
		var foot := top + dir * r
		var length := lerpf(0.05, 0.62, pow(back, 1.4)) * rng.randf_range(0.5, 1.15)
		var lean := (up + fall * lerpf(0.55, 0.12, back) + dir * rng.randf_range(-0.1, 0.15)).normalized()
		if back < 0.15 and rng.randf() < 0.5:
			lean = (fall * 0.9 + up * 0.25).normalized()        # folded over on the hinge side
			length *= 1.6
		g.shard("wood", foot, lean, length, rng.randf_range(0.035, 0.075), rng)
	# the butt of the trunk: the same tear, mirrored
	var butt := tree.global_transform * Vector3(0, -0.3, 0)
	var tu := (Vector3.UP - axis * axis.dot(Vector3.UP)).normalized()     # up across the lying trunk
	var tv := axis.cross(tu).normalized()
	g.disc("rot", butt - axis * 0.01, -axis, 0.22, 12, rng, 0.03)
	g.disc("rot_edge", butt - axis * 0.004, -axis, 0.34, 14, rng, 0.0)
	for i in 28:
		var ang := TAU * (i + rng.randf_range(-0.3, 0.3)) / 28.0
		var dir := tu * cos(ang) + tv * sin(ang)
		var topside := maxf(0.0, dir.dot(tu))
		var r := rng.randf_range(0.3, 0.42)
		var length := lerpf(0.04, 0.55, pow(topside, 1.3)) * rng.randf_range(0.5, 1.15)
		var lean := (-axis + dir * rng.randf_range(-0.05, 0.2) + tu * 0.1).normalized()
		g.shard("wood", butt + dir * r - axis * 0.01, lean, length, rng.randf_range(0.04, 0.08), rng)
	# a strip of bark torn off the top of the butt, hanging down its side
	var strip_a := butt + tu * 0.44 + axis * 0.15
	var pts: Array[Vector3] = []
	for k in 7:
		var t := k / 6.0
		var around := lerpf(0.0, 1.9, t)
		var p := butt + axis * (0.15 - 0.25 * t) + (tu * cos(around) + tv * sin(around)) * (0.47 + 0.05 * t)
		p.y = maxf(p.y, ground(p.x, p.z) + 0.02)
		pts.append(p)
	g.ribbon("bark", pts, 0.16, axis)
	stats["shards"] = 54
	# bracket fungus on the stump's shaded side: the rot that brought it down
	for i in 5:
		var ang := atan2(fall.z, fall.x) + rng.randf_range(-0.9, 0.9)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var y := rng.randf_range(-0.35, 0.15)
		g.bracket(Vector3(s0.x, y, s0.z) + dir * 0.345, dir, rng.randf_range(0.07, 0.13), rng)
	g.commit(root, self)
	_chips(top, butt)
	_crater(butt)


## Chips, splinters and bark round the break.
func _chips(top: Vector3, butt: Vector3) -> void:
	var xforms: Array = []
	var cols: Array = []
	var centre := (top + butt) * 0.5
	for i in 120:
		var d := sqrt(rng.randf()) * 1.5
		var a := rng.randf() * TAU
		var p := Vector3(centre.x + cos(a) * d, 0, centre.z + sin(a) * d) - fall * rng.randf_range(0.0, 0.5)
		p.y = ground(p.x, p.z) + 0.006
		var s := Vector3(rng.randf_range(0.012, 0.045), rng.randf_range(0.004, 0.01), rng.randf_range(0.03, 0.12))
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2))
		xforms.append(Transform3D(b.scaled(s), p))
		var pale := rng.randf() < 0.65
		cols.append(Color(0.5, 0.4, 0.27) * rng.randf_range(0.7, 1.0) if pale else Color(0.24, 0.2, 0.16) * rng.randf_range(0.7, 1.1))
	_multimesh(BoxMesh.new(), xforms, cols, "break_chips")
	stats["chips"] = xforms.size()


## The butt came down beside the stump and drove in: earth thrown out round
## it, the turf torn, clods on the sidewalk.
func _crater(butt: Vector3) -> void:
	var base := Vector3(butt.x, ground(butt.x, butt.z), butt.z)
	_decal(_blob_texture(Color(0.16, 0.12, 0.08), 7), base + Vector3.UP * 0.1, fall, 2.2, 1.8, 0.95)
	var xforms: Array = []
	var cols: Array = []
	for i in 60:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.45, 1.3)
		var p := base + Vector3(cos(a), 0, sin(a)) * d
		p.y = ground(p.x, p.z) + 0.01
		var s := rng.randf_range(0.03, 0.11)
		xforms.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.55, s * rng.randf_range(0.8, 1.4))), p))
		cols.append(Color(0.2, 0.15, 0.1) * rng.randf_range(0.7, 1.2))
	var clod := SphereMesh.new()
	clod.radial_segments = 6
	clod.rings = 3
	_multimesh(clod, xforms, cols, "crater_clods")


# --- Its weight ------------------------------------------------------------------------------------

func _weight() -> void:
	var xf := tree.global_transform
	# a shadow along it where it rests on the ground
	for t in [0.4, 1.4]:
		var p := xf * Vector3(0, t, 0)
		var g := ground(p.x, p.z)
		_decal(_blob_texture(Color(0.02, 0.02, 0.02), 9), Vector3(p.x, g + 0.1, p.z), fall, 1.0, 1.5, 0.7)
	# the curb, crushed where the trunk lies across it (Ashgrove's south curb,
	# z 18.1: the sidewalk mesh's kerb faces under the tree are hidden from
	# WorldPass's rays by the tree itself)
	var crossed := 0
	for kz: float in [18.1, 10.2]:
		var t := (kz - xf.origin.z) / axis.z if absf(axis.z) > 0.01 else -1.0
		if t < 0.0 or t > 4.6:
			continue
		var at := xf.origin + axis * t
		at.y = -0.53
		var out := Vector3(0, 0, -1.0 if kz > 14.0 else 1.0)       # into the road
		crossed += 1
		_decal(load("res://assets/town/textures/crack.png"), at + Vector3.UP * 0.2 - out * 0.15, Vector3.RIGHT, 1.5, 1.0, 1.0)
		_decal(_blob_texture(Color(0.55, 0.53, 0.5), 4), at + Vector3.UP * 0.1 + out * 0.4, Vector3.RIGHT, 1.6, 1.0, 0.6)
		var kit := MillKit.new()
		for i in 9:
			var p := at + Vector3.RIGHT * rng.randf_range(-0.6, 0.6) + out * rng.randf_range(0.05, 0.8)
			p.y = ground(p.x, p.z)
			var sz := Vector3(rng.randf_range(0.04, 0.14), rng.randf_range(0.03, 0.08), rng.randf_range(0.04, 0.12))
			kit.obox("concrete", Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.4, 0.4)),
					p + Vector3.UP * sz.y * 0.4), sz, Color(0.78, 0.76, 0.72))
		kit.build(root, "kerb_rubble")
	stats["kerbs_crushed"] = crossed
	# limbs that snapped off under the crown, on the road, and gouges where they hit
	var placed := 0
	var spots: Array[Vector3] = []
	for p in low_points:
		if p.y - ground(p.x, p.z) > 1.0 or absf(ground(p.x, p.z) + 0.53) > 0.04:      # over the road
			continue
		var far := true
		for q in spots:
			if q.distance_to(p) < 1.6:
				far = false
				break
		if far:
			spots.append(p)
	var g := Geo.new()
	for p in spots:
		if placed >= 9:
			break
		var y := ground(p.x, p.z)
		var dir := Vector3(cos(rng.randf() * TAU), 0, sin(rng.randf() * TAU))
		var length := rng.randf_range(0.5, 1.3)
		var a := Vector3(p.x, y, p.z) - dir * length * 0.5 + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
		var r := rng.randf_range(0.025, 0.055)
		g.log_piece(a + Vector3.UP * r * 0.8, dir, length, r, rng)
		_decal(load("res://assets/town/textures/crack.png"), Vector3(p.x, y + 0.2, p.z), dir, 0.9, 0.6, 0.85)
		placed += 1
	# twigs broken off across the road under the crown
	for i in 70:
		if spots.is_empty():
			break
		var c := spots[i % spots.size()]
		var a := Vector3(c.x + rng.randf_range(-2.0, 2.0), 0, c.z + rng.randf_range(-1.6, 1.6))
		a.y = ground(a.x, a.z)
		var dir := Vector3(cos(rng.randf() * TAU), 0, sin(rng.randf() * TAU))
		g.log_piece(a + Vector3.UP * 0.01, dir, rng.randf_range(0.15, 0.5), rng.randf_range(0.005, 0.014), rng)
	g.commit(root, self)
	stats["pinned_limbs"] = placed


## Where the segment p0..p1 crosses a..b in plan: [point on a..b], or [].
func _cross_xz(p0: Vector3, p1: Vector3, a: Vector3, b: Vector3) -> Array:
	var r := Vector2(p1.x - p0.x, p1.z - p0.z)
	var s := Vector2(b.x - a.x, b.z - a.z)
	var den := r.cross(s)
	if absf(den) < 1e-6:
		return []
	var qp := Vector2(a.x - p0.x, a.z - p0.z)
	var t := qp.cross(s) / den
	var u := qp.cross(r) / den
	if t < 0.0 or t > 1.0 or u < 0.0 or u > 1.0:
		return []
	return [a + (b - a) * u]


# --- L9's fence ------------------------------------------------------------------------------------

## The crown came down on the picket fence along the front of L9 (z 8.35):
## shards of picket and the snapped ends of the rails where it broke.
func _fence() -> void:
	if _fence_span == Vector2.ZERO:
		return
	var x0 := _fence_span.x
	var x1 := _fence_span.y
	var g := Geo.new()
	for e: Array in _broken_limbs:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		g.log_piece(a, (b - a).normalized(), a.distance_to(b), e[2], rng)
		# its side branches, snapped short
		for k in 3:
			var p: Vector3 = a.lerp(b, rng.randf_range(0.2, 0.8))
			var d := ((b - a).normalized() * 0.5 + Vector3(rng.randf_range(-1, 1), 0.35, rng.randf_range(-1, 1)).normalized()).normalized()
			g.log_piece(p, d, rng.randf_range(0.3, 0.7), 0.025, rng)
	var y := -0.45
	# the broken ends of the standing fence either side: pickets snapped off
	# jagged, raw wood showing under the paint
	for end: float in [x0, x1]:
		for k in 4:
			var p := Vector3(end + rng.randf_range(-0.15, 0.15), y + rng.randf_range(0.2, 0.75), 8.33 + rng.randf_range(-0.04, 0.04))
			var dir := (Vector3(signf(end - (x0 + x1) * 0.5) * -1.0, rng.randf_range(-0.2, 0.6), rng.randf_range(-0.3, 0.3))).normalized()
			g.shard("wood", p, dir, rng.randf_range(0.08, 0.22), rng.randf_range(0.02, 0.04), rng)
	# shards of picket scattered out over the sidewalk and the yard
	for i in 46:
		var p := Vector3(rng.randf_range(x0, x1), 0, 8.35 + rng.randf_range(-1.4, 1.9))
		p.y = ground(p.x, p.z) + 0.008
		var dir := Vector3(cos(rng.randf() * TAU), rng.randf_range(-0.05, 0.05), sin(rng.randf() * TAU)).normalized()
		g.shard("paint" if rng.randf() < 0.55 else "wood", p, dir, rng.randf_range(0.05, 0.28), rng.randf_range(0.012, 0.035), rng, true)
	g.commit(root, self)


# --- Helpers ---------------------------------------------------------------------------------------------

func _multimesh(mesh: Mesh, xforms: Array, cols: Array, label: String) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = label
	mmi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 40.0
	root.add_child(mmi)


func _decal(tex: Texture2D, at: Vector3, along: Vector3, length: float, width: float, strength: float) -> void:
	var d := Decal.new()
	d.texture_albedo = tex
	d.modulate = Color(1, 1, 1, strength)
	d.size = Vector3(length, 0.6, width)
	var x := Vector3(along.x, 0, along.z).normalized()
	d.transform = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), at)
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.normal_fade = 0.3
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 45.0
	d.distance_fade_length = 10.0
	root.add_child(d)


static func _blob_texture(col: Color, seed_: int) -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = 0.09
	for y in 64:
		for x in 64:
			var u := (x + 0.5) / 32.0 - 1.0
			var v := (y + 0.5) / 32.0 - 1.0
			var r := sqrt(u * u + v * v)
			var a := clampf((1.0 - smoothstep(0.25, 1.0, r)) * 1.5 + n.get_noise_2d(x, y) * 0.7 - 0.3, 0.0, 1.0)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func material(key: String) -> Material:
	var found: Material = null
	match key:
		"bark":
			found = tree.get_active_material(0)
		"paint":
			for mi in wp.town.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				if m.mesh == null or found:
					continue
				for i in m.mesh.get_surface_count():
					var mat := m.get_active_material(i)
					if mat and mat.resource_name in ["trim", "ext_trim"]:
						found = mat
						break
	if found is BaseMaterial3D:
		var dup := found.duplicate() as BaseMaterial3D
		dup.cull_mode = BaseMaterial3D.CULL_DISABLED      # the bits here are not closed
		return dup
	elif found:
		return found
	var s := StandardMaterial3D.new()
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.vertex_color_use_as_albedo = true
	match key:
		"wood":     # torn, fresh fibres
			s.albedo_color = Color(1.0, 0.92, 0.78)
			s.roughness = 0.88
			if UserPhotos.enabled() and UserPhotos.photo("wood_splinter.png") != null:
				s.albedo_texture = UserPhotos.photo("wood_splinter.png")   # the user's photo
				s.uv1_triplanar = true
				s.uv1_scale = Vector3(4, 4, 4)
		"rot":      # the punky heart
			s.albedo_color = Color(0.16, 0.1, 0.06)
			s.roughness = 1.0
		"rot_edge":
			s.albedo_color = Color(0.42, 0.3, 0.2)
			s.roughness = 0.95
		"fungus":
			s.roughness = 0.75
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return s


## Simple shapes into one SurfaceTool per material.
class Geo:
	var tools := {}

	func _st(key: String) -> SurfaceTool:
		if not tools.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[key] = st
		return tools[key]

	func tri(key: String, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
		var st := _st(key)
		var n := (b - a).cross(c - a).normalized()
		for p: Vector3 in [a, c, b]:            # Godot's front faces are clockwise
			st.set_color(col)
			st.set_normal(n)
			st.set_uv(Vector2(p.x + p.z, p.y) * 2.0)
			st.add_vertex(p)

	## A torn fibre: a three-sided spike from `foot` along `dir`. `lying`: flat
	## on the ground (a shard), so its base is not buried.
	func shard(key: String, foot: Vector3, dir: Vector3, length: float, width: float, rng: RandomNumberGenerator, lying := false) -> void:
		var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(dir).normalized()
		var tip := foot + dir * length + side * rng.randf_range(-0.2, 0.2) * width
		var a := foot + side * width * 0.5
		var b := foot - side * width * 0.5
		var c := foot + up * width * (0.35 if lying else 0.6)
		var k := rng.randf_range(0.8, 1.1)
		var col := Color(0.86 * k, 0.76 * k, 0.6 * k)
		tri(key, a, b, tip, col * 0.85)
		tri(key, b, c, tip, col)
		tri(key, c, a, tip, col * 0.95)
		if not lying:
			tri(key, a, c, b, col * 0.7)

	## A rough disc facing `n`: the broken face of the heart.
	func disc(key: String, centre: Vector3, n: Vector3, radius: float, segments: int, rng: RandomNumberGenerator, rough: float) -> void:
		var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := n.cross(u).normalized()
		var ring: Array[Vector3] = []
		for i in segments:
			var a := TAU * i / segments
			var r := radius * rng.randf_range(0.8, 1.05)
			ring.append(centre + (u * cos(a) + v * sin(a)) * r + n * rng.randf_range(-rough, rough))
		for i in segments:
			var mid := centre - n * rough
			tri(key, mid, ring[(i + 1) % segments], ring[i], Color.WHITE * rng.randf_range(0.8, 1.0))

	## A strip of bark through `pts`, `width` wide across `across`.
	func ribbon(key: String, pts: Array[Vector3], width: float, across: Vector3) -> void:
		for i in pts.size() - 1:
			var w := across * width * 0.5 * (1.0 - 0.5 * i / pts.size())
			var a := pts[i] - w
			var b := pts[i] + w
			var c := pts[i + 1] + w
			var d := pts[i + 1] - w
			tri(key, a, b, c, Color.WHITE)
			tri(key, a, c, d, Color.WHITE)
			tri(key, a, c, b, Color.WHITE * 0.6)
			tri(key, a, d, c, Color.WHITE * 0.6)

	## A shelf of bracket fungus on a trunk, sticking out along `out`.
	func bracket(at: Vector3, out: Vector3, size: float, rng: RandomNumberGenerator) -> void:
		var side := out.cross(Vector3.UP).normalized()
		var n := 9
		var rim: Array[Vector3] = []
		for i in n + 1:
			var a := PI * i / n
			rim.append(at + side * cos(a) * size + out * sin(a) * size * 0.8 + Vector3.UP * (sin(a) * 0.012 - 0.004))
		var top := Color(0.5, 0.38, 0.24) * rng.randf_range(0.8, 1.1)
		var under := Color(0.86, 0.8, 0.66)
		for i in n:
			tri("fungus", at + Vector3.UP * 0.02, rim[i] + Vector3.UP * 0.01, rim[i + 1] + Vector3.UP * 0.01, top)
			tri("fungus", at - Vector3.UP * 0.005, rim[i + 1] - Vector3.UP * 0.006, rim[i] - Vector3.UP * 0.006, under)
			tri("fungus", rim[i] + Vector3.UP * 0.01, rim[i] - Vector3.UP * 0.006, rim[i + 1] - Vector3.UP * 0.006, under * 0.8)
			tri("fungus", rim[i] + Vector3.UP * 0.01, rim[i + 1] - Vector3.UP * 0.006, rim[i + 1] + Vector3.UP * 0.01, under * 0.8)

	## A broken length of branch lying on the ground, splintered pale at the
	## end it broke.
	func log_piece(a: Vector3, dir: Vector3, length: float, r: float, rng: RandomNumberGenerator) -> void:
		var b := a + dir * length + Vector3.UP * rng.randf_range(-0.01, 0.01)
		var side := dir.cross(Vector3.UP).normalized()
		var up := side.cross(dir).normalized()
		var seg := 5
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var o0 := (side * cos(a0) + up * sin(a0))
			var o1 := (side * cos(a1) + up * sin(a1))
			var k := 0.7 + 0.3 * maxf(0.0, sin((a0 + a1) * 0.5))
			tri("bark", a + o0 * r, b + o0 * r * 0.8, b + o1 * r * 0.8, Color.WHITE * k)
			tri("bark", a + o0 * r, b + o1 * r * 0.8, a + o1 * r, Color.WHITE * k)
			tri("bark", a, a + o1 * r, a + o0 * r, Color.WHITE * 0.6)
		# the broken end
		for i in 3:
			shard("wood", b + side * r * rng.randf_range(-0.6, 0.6) + up * r * rng.randf_range(-0.4, 0.6), (dir + side * rng.randf_range(-0.3, 0.3)).normalized(),
					r * rng.randf_range(1.5, 4.0), r * 0.9, rng)

	func commit(parent: Node3D, owner: FallenTree) -> void:
		for key: String in tools:
			var st: SurfaceTool = tools[key]
			var mi := MeshInstance3D.new()
			mi.name = "fallen_" + key
			mi.mesh = st.commit()
			mi.material_override = owner.material(key)
			if key in ["wood", "paint"]:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)
		tools.clear()
