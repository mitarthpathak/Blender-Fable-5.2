class_name MillPigeons
extends Node3D
## Pigeons have the mill now (MillBuild.build adds this last):
##
## - perched in rows along the weaving shed's valley beams under the sawtooth
##   glass, and on the trusses of the receiving bay, each turning its head
##   now and then;
## - their droppings spattered on the floor and machines under the beams, and
##   streaked down the beam faces;
## - feathers drifted against the walls and between the looms;
## - one dead on the floor, on its back.
##
## A pigeon is a few dozen triangles; they are one MultiMesh, and the head
## turns are a yaw change on a few instances a second.

const F := MillBuild.F
const C_X := MillBuild.C_X
const C_WALL := MillBuild.C_WALL
const TOOTH := MillBuild.TOOTH
const COLLAPSE := MillBuild.COLLAPSE

var rng := RandomNumberGenerator.new()
var _mm: MultiMesh
var _yaws := PackedFloat32Array()
var _timer := 0.0
var stats := {"pigeons": 0, "droppings": 0, "feathers": 0}


static func build(parent: Node3D) -> Dictionary:
	var p := MillPigeons.new()
	p.name = "MillPigeons"
	parent.add_child(p)
	return p._build()


func _build() -> Dictionary:
	rng.seed = 1977
	var perches: Array[Transform3D] = []
	# the weaving shed's valley beams: z = 183 - t * TOOTH, top at C_WALL
	for t in range(1, 7):
		var z := 183.0 - t * TOOTH
		var x := C_X.x + rng.randf_range(1.0, 4.0)
		while x < C_X.y - 1.0:
			if COLLAPSE.has_point(Vector2(x, z)) or x < COLLAPSE.end.x + 1.0 and z > COLLAPSE.position.y:
				x += 3.0
				continue
			if rng.randf() < 0.35:
				# a little row of them, shoulder to shoulder
				for i in rng.randi_range(1, 4):
					var px := x + i * rng.randf_range(0.28, 0.4)
					var side := 1.0 if rng.randf() < 0.5 else -1.0
					perches.append(_perch(Vector3(px, C_WALL, z + rng.randf_range(-0.08, 0.08)), PI / 2.0 * side + rng.randf_range(-0.5, 0.5)))
			x += rng.randf_range(2.0, 5.0)
	# the receiving bay's trusses: along z at x0 + 1.5 + 3.2 n, flange top at A_TOP - 0.33
	var ax := MillBuild.A_X.x + 1.5
	while ax < MillBuild.A_X.y:
		if rng.randf() < 0.5:
			var z := rng.randf_range(MillBuild.A_Z.x + 0.6, MillBuild.A_Z.y - 0.6)
			perches.append(_perch(Vector3(ax + 0.07, MillBuild.A_TOP - 0.33, z), rng.randf() * TAU))
		ax += 3.2
	_birds(perches)
	_mess(perches)
	return stats


func _perch(at: Vector3, yaw: float) -> Transform3D:
	var s := rng.randf_range(0.9, 1.1)
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), at)


func _birds(perches: Array[Transform3D]) -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = _pigeon_mesh()
	_mm.instance_count = perches.size()
	for i in perches.size():
		_mm.set_instance_transform(i, perches[i])
		var tone := rng.randf_range(0.75, 1.15)
		# most are the blue-grey kind; a few are pale or dark
		var c := Color(tone, tone, tone)
		if rng.randf() < 0.12:
			c = Color(1.5, 1.45, 1.4)
		elif rng.randf() < 0.15:
			c = Color(0.45, 0.4, 0.38)
		_mm.set_instance_color(i, c)
		_yaws.append(perches[i].basis.get_euler().y)
	var node := MultiMeshInstance3D.new()
	node.name = "pigeons"
	# moved every drawn frame (_process): drawn where put, not smoothed between physics steps
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.multimesh = _mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	stats["pigeons"] = perches.size()


## Head turns: a few birds a second shift where they face.
func _process(delta: float) -> void:
	if _mm == null or _mm.instance_count == 0 or not is_visible_in_tree():
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = rng.randf_range(0.15, 0.6)
	var i := rng.randi_range(0, _mm.instance_count - 1)
	var xf := _mm.get_instance_transform(i)
	var s := xf.basis.get_scale().x
	_yaws[i] += rng.randf_range(-0.9, 0.9)
	_mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _yaws[i]).scaled(Vector3.ONE * s), xf.origin))


## About 30 cm long, facing +z: body, breast, head and beak, tail and the
## folded wings, coloured by vertex (white so the instance colour tints it).
func _pigeon_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grey := Color(0.55, 0.57, 0.62)
	var dark := Color(0.32, 0.33, 0.38)
	_blob(st, Vector3(0, 0.11, 0), Vector3(0.075, 0.07, 0.13), grey)                 # body
	_blob(st, Vector3(0, 0.13, 0.07), Vector3(0.065, 0.065, 0.07), Color(0.5, 0.55, 0.52))   # breast, the green-purple sheen
	_blob(st, Vector3(0, 0.2, 0.11), Vector3(0.035, 0.038, 0.04), dark)              # head
	_blob(st, Vector3(0, 0.195, 0.155), Vector3(0.008, 0.008, 0.02), Color(0.2, 0.18, 0.18))  # beak
	_blob(st, Vector3(0, 0.1, -0.14), Vector3(0.05, 0.015, 0.08), dark)              # tail
	for side: float in [-1.0, 1.0]:
		_blob(st, Vector3(side * 0.055, 0.125, -0.02), Vector3(0.025, 0.05, 0.12), Color(0.5, 0.52, 0.56))   # folded wing
	# legs
	for side: float in [-1.0, 1.0]:
		_blob(st, Vector3(side * 0.025, 0.03, 0.01), Vector3(0.008, 0.035, 0.008), Color(0.6, 0.25, 0.25))
	st.generate_normals()
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.8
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


# --- What they leave -----------------------------------------------------------

func _mess(perches: Array[Transform3D]) -> void:
	var space := get_world_3d().direct_space_state
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var feathers := SurfaceTool.new()
	feathers.begin(Mesh.PRIMITIVE_TRIANGLES)
	for xf in perches:
		var o := xf.origin
		# spatters on whatever is below the perch: the floor, a loom, a cart
		for k in rng.randi_range(4, 10):
			var p := Vector3(o.x + rng.randf_range(-0.4, 0.4), o.y - 0.1, o.z + rng.randf_range(-0.35, 0.35))
			var q := PhysicsRayQueryParameters3D.create(p, Vector3(p.x, F - 0.5, p.z))
			var hit := space.intersect_ray(q)
			var y := F
			if not hit.is_empty():
				y = (hit["position"] as Vector3).y
			_splat(st, Vector3(p.x, y + 0.004, p.z), rng.randf_range(0.015, 0.05))
			stats["droppings"] += 1
		# a streak down the beam face
		if o.y > C_WALL - 0.1 and rng.randf() < 0.5:
			var face := 1.0 if rng.randf() < 0.5 else -1.0
			var top := Vector3(o.x + rng.randf_range(-0.1, 0.1), C_WALL - 0.02, o.z + 0.185 * face)
			var len := rng.randf_range(0.12, 0.4)
			var w := rng.randf_range(0.015, 0.03)
			_quad(st, top + Vector3(-w, 0, 0), top + Vector3(w, 0, 0), top + Vector3(w * 0.4, -len, 0), top + Vector3(-w * 0.4, -len, 0), Color(0.85, 0.84, 0.8))
	# feathers in the weaving shed and the bay
	for i in 90:
		var inside_c := rng.randf() < 0.8
		var p: Vector3
		if inside_c:
			p = Vector3(rng.randf_range(C_X.x + 13.0, C_X.y - 0.5), F, rng.randf_range(157.6, 182.4))
		else:
			p = Vector3(rng.randf_range(MillBuild.A_X.x + 0.3, MillBuild.A_X.y - 0.3), F, rng.randf_range(MillBuild.A_Z.x + 0.3, MillBuild.A_Z.y - 0.3))
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3.0, 0), p - Vector3(0, 0.3, 0))
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit["position"] as Vector3).y > F + 0.05:
			continue          # on a machine: leave it
		_feather(feathers, Vector3(p.x, F + 0.006, p.z))
		stats["feathers"] += 1
	# one dead on the floor of the bay, on its back
	var dead := Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.FORWARD, PI * 0.92), Vector3(3.3, F + 0.17, 140.0))
	feathers.append_from(_pigeon_mesh(), 0, dead)
	var mesh := ArrayMesh.new()
	st.generate_normals()
	st.commit(mesh)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	mesh.surface_set_material(0, m)
	feathers.generate_normals()
	feathers.commit(mesh)
	var fm := StandardMaterial3D.new()
	fm.vertex_color_use_as_albedo = true
	fm.roughness = 0.85
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(1, fm)
	var node := MeshInstance3D.new()
	node.name = "pigeon_mess"
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 30.0
	add_child(node)


func _splat(st: SurfaceTool, c: Vector3, r: float) -> void:
	var n := 7
	var col := Color(0.9, 0.89, 0.84) if rng.randf() < 0.8 else Color(0.45, 0.42, 0.36)
	var pts: Array[Vector3] = []
	for i in n:
		var a := i * TAU / n
		pts.append(c + Vector3(cos(a), 0, sin(a)) * r * rng.randf_range(0.6, 1.3))
	for i in n:
		for v: Vector3 in [c + Vector3(0, 0.002, 0), pts[(i + 1) % n], pts[i]]:
			st.set_color(col)
			st.add_vertex(v)


func _feather(st: SurfaceTool, at: Vector3) -> void:
	var yaw := rng.randf() * TAU
	var b := Basis(Vector3.UP, yaw)
	var l := rng.randf_range(0.05, 0.12)
	var w := l * 0.25
	var tone := rng.randf_range(0.55, 0.95)
	var col := Color(tone, tone, tone * 1.04)
	var tip := at + b * Vector3(0, 0.01, l)
	var curl := Vector3(0, rng.randf_range(0.0, 0.015), 0)
	_quad(st, at + b * Vector3(-w * 0.3, 0, 0), at + b * Vector3(w * 0.3, 0, 0), at + b * Vector3(w, 0.004, l * 0.6) + curl, at + b * Vector3(-w, 0.004, l * 0.6) + curl, col)
	_quad(st, at + b * Vector3(-w, 0.004, l * 0.6) + curl, at + b * Vector3(w, 0.004, l * 0.6) + curl, tip + curl, tip + curl, col)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v: Vector3 in [a, c, b, a, d, c]:
		st.set_color(col)
		st.add_vertex(v)
