class_name Crows
extends Node3D
## Crows over the town (WorldPass.build calls attach()):
##
## - rows of them sitting on the power lines, a few to a span, bunched the way
##   crows sit, and one or two on the pole tops; now and then one turns its
##   head or shuffles round on the wire;
## - a loose flock circling high over the wood to the north-west, a few over
##   the mill and more to the south-east, their wings beating and gliding.
##
## MultiMeshes, no shadows. The perches are found on the wire meshes
## themselves: the top of each wire, a span at a time.

const WIRES := ["wires", "wires_mill"]
const CELL := 0.2
## Circling flocks: centre (x, z), height above the ground, radius, birds.
## Wing poses (how far the tips lift): the birds step through them as they beat.
const POSES := [0.55, 0.0, -0.5]
var HIDDEN := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), Vector3(0, -500, 0))
const FLOCKS := [[Vector2(-70.0, 60.0), 34.0, 26.0, 11], [Vector2(5.0, 160.0), 30.0, 16.0, 3], [Vector2(60.0, -50.0), 40.0, 30.0, 6]]

var rng := RandomNumberGenerator.new()
var stats := {"perched": 0, "flying": 0}
var _sit: MultiMesh
var _fly: Array[MultiMesh] = []     # one per wing pose: up, level, down
var _seeds: Array[float] = []
var _yaws: Array[float] = []
var _flock: Array = []          # per flying bird: [centre, height, radius, phase, speed]
var _timer := 0.0
var _time := 0.0


static func attach(wp: WorldPass) -> Dictionary:
	if wp.town == null:
		return {}
	var c := Crows.new()
	c.name = "crows"
	wp.add_child(c)
	return c._build(wp.town)


func _build(town: Node3D) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	rng.seed = 6661
	var perches: Array[Transform3D] = []
	for nm: String in WIRES:
		var mi := town.get_node_or_null(nm) as MeshInstance3D
		if mi:
			_on_wires(mi, perches)
	for n in town.get_children():
		if String(n.name).begins_with("pole_P") and n is MeshInstance3D and not String(n.name).ends_with("transformer") and rng.randf() < 0.4:
			var mi := n as MeshInstance3D
			var box := mi.global_transform * mi.get_aabb()
			perches.append(_perch(Vector3(box.get_center().x, box.end.y, box.get_center().z), rng.randf() * TAU))
	if not perches.is_empty():
		_sitting(perches)
	_flying(town)
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


func _perch(at: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * rng.randf_range(0.9, 1.12)), at)


## The top of every wire, by 0.2 m cell; then bunches of birds along spans.
func _on_wires(mi: MeshInstance3D, perches: Array[Transform3D]) -> void:
	var xf := mi.global_transform
	var top := {}
	# the tube's vertices are only at its segment ends, so walk the edges
	var faces := mi.mesh.get_faces()
	for i in range(0, faces.size(), 3):
		for e in 3:
			var a := xf * faces[i + e]
			var b := xf * faces[i + (e + 1) % 3]
			var steps := maxi(int(a.distance_to(b) / (CELL * 0.5)), 1)
			for k in steps + 1:
				var w := a.lerp(b, float(k) / steps)
				var c := Vector2i(floori(w.x / CELL), floori(w.z / CELL))
				if not top.has(c) or w.y > (top[c] as Vector3).y:
					top[c] = w
	var cells := top.keys()
	if cells.is_empty():
		return
	var bunches := maxi(cells.size() / 400, 4)
	for b in bunches:
		var start: Vector3 = top[cells[rng.randi_range(0, cells.size() - 1)]]
		# which way the wire runs here: the neighbouring cell 0.6 m off at the
		# same height
		var dir := Vector3.ZERO
		for a in 24:
			var q := Vector2(start.x, start.z) + Vector2.from_angle(a * TAU / 24.0) * 0.6
			var c := Vector2i(floori(q.x / CELL), floori(q.y / CELL))
			if top.has(c) and absf((top[c] as Vector3).y - start.y) < 0.12:
				dir = ((top[c] as Vector3) - start)
				dir.y = 0.0
				dir = dir.normalized()
				break
		if dir == Vector3.ZERO:
			continue
		var at := start
		for i in rng.randi_range(2, 7):
			var c := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
			if not top.has(c):
				break
			var y: float = (top[c] as Vector3).y
			# they face across the wire, either side, a few turned along it
			var yaw := atan2(dir.x, dir.z) + (PI / 2.0 if rng.randf() < 0.5 else -PI / 2.0) + rng.randf_range(-0.35, 0.35)
			perches.append(_perch(Vector3(at.x, y + 0.005, at.z), yaw))
			at += dir * rng.randf_range(0.3, 0.75)


func _sitting(perches: Array[Transform3D]) -> void:
	_sit = MultiMesh.new()
	_sit.transform_format = MultiMesh.TRANSFORM_3D
	_sit.mesh = _crow_mesh(false)
	_sit.instance_count = perches.size()
	for i in perches.size():
		_sit.set_instance_transform(i, perches[i])
		_yaws.append(perches[i].basis.get_euler().y)
	var node := MultiMeshInstance3D.new()
	node.name = "crows_perched"
	# moved every drawn frame (_process): drawn where put, not smoothed between physics steps
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.multimesh = _sit
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 120.0
	add_child(node)
	stats["perched"] = perches.size()


func _flying(town: Node3D) -> void:
	var n := 0
	for f: Array in FLOCKS:
		n += int(f[3])
	for f: Array in FLOCKS:
		for k in int(f[3]):
			var r: float = f[2] * rng.randf_range(0.55, 1.15)
			_flock.append([f[0], float(f[1]) + rng.randf_range(-6.0, 6.0), r, rng.randf() * TAU,
				rng.randf_range(7.0, 10.0) / r * (1.0 if rng.randf() < 0.85 else -1.0)])
			_seeds.append(rng.randf())
	for lift: float in POSES:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _crow_mesh(true, lift)
		mm.instance_count = n
		_fly.append(mm)
		var node := MultiMeshInstance3D.new()
		node.name = "crows_flying_%d" % _fly.size()
		# moved every drawn frame (_process): drawn where put, not smoothed between physics steps
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		node.multimesh = mm
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	stats["flying"] = n
	_place_flock(0.0)


func _place_flock(t: float) -> void:
	for i in _flock.size():
		var f: Array = _flock[i]
		var a: float = f[3] + t * f[4]
		var c: Vector2 = f[0]
		var r: float = f[2]
		# a wandering circle: the radius breathes, the height bobs
		var rr := r * (1.0 + 0.18 * sin(a * 1.7 + f[3]))
		var p := Vector3(c.x + cos(a) * rr, f[1] + 2.5 * sin(a * 2.3 + f[3]), c.y + sin(a) * rr)
		var vel := Vector3(-sin(a), 0, cos(a)) * signf(f[4])
		var bank := -0.35 * signf(f[4])
		var b := Basis.looking_at(vel, Vector3.UP, true) * Basis(Vector3.FORWARD, bank)
		var xf := Transform3D(b.scaled(Vector3.ONE * 1.1), p)
		# beat a while, then glide with the wings level
		var s: float = _seeds[i]
		var pose := 1
		if sin(t * 0.9 + s * 6.0) > -0.2:
			var beat := sin(t * 7.0 + s * 40.0)
			pose = 0 if beat > 0.35 else (2 if beat < -0.35 else 1)
		for k in _fly.size():
			_fly[k].set_instance_transform(i, xf if k == pose else HIDDEN)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	if not _flock.is_empty():
		_place_flock(_time)
	if _sit == null or _sit.instance_count == 0:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = rng.randf_range(0.3, 1.2)
	var i := rng.randi_range(0, _sit.instance_count - 1)
	var xf := _sit.get_instance_transform(i)
	var s := xf.basis.get_scale().x
	_yaws[i] += rng.randf_range(-0.6, 0.6) if rng.randf() < 0.8 else PI
	_sit.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _yaws[i]).scaled(Vector3.ONE * s), xf.origin))


## About 45 cm, facing +z: a glossy black body, heavy beak, wedge tail. The
## flying one has its wings out and the shader beats them.
func _crow_mesh(wings_out: bool, lift := 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var black := Color(0.06, 0.06, 0.07)
	var y0 := 0.0 if wings_out else 0.13
	_blob(st, Vector3(0, y0, 0), Vector3(0.07, 0.075, 0.16), black)                      # body
	_blob(st, Vector3(0, y0 + (0.0 if wings_out else 0.09), 0.15), Vector3(0.05, 0.05, 0.055), black)   # head
	_blob(st, Vector3(0, y0 + (0.0 if wings_out else 0.085), 0.215), Vector3(0.014, 0.018, 0.045), Color(0.03, 0.03, 0.03))   # beak
	_blob(st, Vector3(0, y0 - (0.0 if wings_out else 0.03), -0.2), Vector3(0.06, 0.012, 0.1), black)   # tail
	if wings_out:
		for side: float in [-1.0, 1.0]:
			# a broad wing, fingered at the tip
			var root_f := Vector3(side * 0.05, 0, 0.07)
			var root_b := Vector3(side * 0.05, 0, -0.08)
			var mid_f := Vector3(side * 0.28, 0.01, 0.06)
			var mid_b := Vector3(side * 0.28, 0.01, -0.1)
			var tip := Vector3(side * 0.48, 0.0, -0.04)
			for tri in [[root_f, mid_f, root_b], [root_b, mid_f, mid_b], [mid_f, tip, mid_b]]:
				for v: Vector3 in tri:
					st.set_color(black)
					st.add_vertex(v + Vector3(0, maxf(absf(v.x) - 0.05, 0.0) * lift * 1.2, 0))
	else:
		for side: float in [-1.0, 1.0]:
			_blob(st, Vector3(side * 0.06, y0 + 0.01, -0.03), Vector3(0.022, 0.055, 0.15), black)    # folded wing
			_blob(st, Vector3(side * 0.02, 0.06, 0.02), Vector3(0.007, 0.06, 0.007), Color(0.05, 0.05, 0.05))   # leg
	st.generate_normals()
	var mesh := st.commit()
	# a plain material: a custom vertex shader for the wing beat ran the
	# software renderer out of memory, so the beat is three meshes (POSES)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED if wings_out else BaseMaterial3D.CULL_BACK
	mesh.surface_set_material(0, m)
	return mesh


func _blob(st: SurfaceTool, c: Vector3, r: Vector3, col: Color) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	var a := sphere.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in idx:
		st.set_color(col)
		st.add_vertex(c + v[i] * r)
