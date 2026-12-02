class_name WoodSnags
extends RefCounted
## Variety in the dead wood (WorldSurround calls build()). Every tree was the
## same whole alder, standing straight; a dead wood is mostly ruin:
##
## - snags: trunks snapped off at 2 to 6 m, the top splintered, a few dead
##   stubs left on them;
## - trees that have died and leant over onto their neighbours, or lie
##   uprooted with the root plate standing up out of the ground;
## - crows' nests, dark lumps of twigs in the forks of the trees nearest the
##   walls.
##
## All within REACH of the play area, where the player sees them; chunked
## like the wood, and drawn to the wood's near range.

const REACH := 110.0
const RANGE := {"high": 95.0, "low": 60.0}

var s: WorldSurround
var rng := RandomNumberGenerator.new()
var _bark: Material
var _batch := {}         # chunk -> SurfaceTool (bark)
var _nests := {}         # chunk -> SurfaceTool (nest)
var stats := {"snags": 0, "leaning": 0, "uprooted": 0, "nests": 0}


func _init(surround: WorldSurround) -> void:
	s = surround
	rng.seed = 3343


func build() -> Dictionary:
	var t0 := Time.get_ticks_msec()
	_bark = _find_bark()
	if _bark == null:
		return {}
	var snag_meshes: Array[ArrayMesh] = []
	for i in 4:
		snag_meshes.append(_snag_mesh(i))
	var lean_mesh := _snag_mesh(9, 7.5)
	var step := 9.0
	var z := WorldSurround.GRID_MIN.y
	while z < WorldSurround.GRID_MAX.y:
		var x := WorldSurround.GRID_MIN.x
		while x < WorldSurround.GRID_MAX.x:
			var p := Vector2(x + rng.randf_range(-4, 4), z + rng.randf_range(-4, 4))
			x += step
			var d := s.play_distance(p)
			if d < WorldSurround.TREE_CLEAR or d > REACH or s.in_buildings(p):
				continue
			var roll := rng.randf()
			if roll > 0.3:
				continue
			var at := s.spot(p)
			if at == Vector3.INF:
				continue
			if roll < 0.2:
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3))
				_add(snag_meshes[rng.randi_range(0, 3)], Transform3D(b, at - Vector3(0, 0.1, 0)))
				stats["snags"] += 1
			elif roll < 0.26:
				var yaw := rng.randf() * TAU
				var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, rng.randf_range(0.35, 0.6))
				_add(lean_mesh, Transform3D(b, at - Vector3(0, 0.1, 0)))
				stats["leaning"] += 1
			else:
				_uprooted(at)
				stats["uprooted"] += 1
		z += step
	_nests_in_trees()
	_commit()
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


func _find_bark() -> Material:
	for mm in s.wp.town.find_children("*", "MultiMeshInstance3D", true, false):
		var mesh := (mm as MultiMeshInstance3D).multimesh.mesh
		if mesh and String(mesh.resource_name).begins_with("town_kit_valley_tree"):
			var m := mesh.surface_get_material(0)
			if m is ShaderMaterial:
				# these are batched into one mesh per square: the shader's wind
				# works from the node's origin and would swing them metres
				var still := (m as ShaderMaterial).duplicate() as ShaderMaterial
				still.set_shader_parameter("wind", 0.0)
				return still
			return m
	return null


## A trunk snapped off at `height` (2..6 m if not given), with stubs.
func _snag_mesh(seed_: int, height := 0.0) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 900 + seed_
	var h := height if height > 0.0 else r.randf_range(2.0, 6.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	var radii: Array = []
	var lean := Vector3(r.randf_range(-0.15, 0.15), 0, r.randf_range(-0.15, 0.15))
	for i in 6:
		var t := i / 5.0
		pts.append(Vector3(0, t * h, 0) + lean * t * t * h * 0.3)
		radii.append(lerpf(0.3, 0.17, t))
	radii[0] = 0.42                      # the root flare
	WorldSurround.tube(st, pts, radii, 8)
	# the break: splinters standing up out of the top
	var top: Vector3 = pts[5]
	for k in r.randi_range(3, 5):
		var a := k * TAU / 5.0 + r.randf_range(-0.4, 0.4)
		var off := Vector3(cos(a), 0, sin(a)) * 0.1
		WorldSurround.tube(st, [top + off, top + off * 1.2 + Vector3(0, r.randf_range(0.2, 0.7), 0)], [0.06, 0.005], 3)
	# a few dead branch stubs
	for k in r.randi_range(2, 5):
		var t := r.randf_range(0.35, 0.9)
		var base := Vector3(0, t * h, 0) + lean * t * t * h * 0.3
		var a := r.randf() * TAU
		var dir := Vector3(cos(a), r.randf_range(0.3, 0.9), sin(a)).normalized()
		WorldSurround.tube(st, [base, base + dir * r.randf_range(0.3, 1.4)], [0.06, 0.015], 4)
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, _bark)
	return mesh


## A tree blown over, lying along the ground, its root plate stood up on end
## with the earth still in it.
func _uprooted(at: Vector3) -> void:
	var yaw := rng.randf() * TAU
	var dir := Vector3(cos(yaw), 0, sin(yaw))
	var length := rng.randf_range(6.0, 9.0)
	var tip := at + dir * length
	var tip_y := s.terrain_y(tip.x, tip.z)
	var st := _st(_batch, at)
	var pts: Array[Vector3] = []
	var radii: Array = []
	for i in 6:
		var t := i / 5.0
		var p := at.lerp(Vector3(tip.x, tip_y, tip.z), t) + Vector3(0, 0.3 - t * 0.1, 0)
		pts.append(p)
		radii.append(lerpf(0.28, 0.06, t))
	WorldSurround.tube(st, pts, radii, 7)
	for k in rng.randi_range(3, 5):
		var t := rng.randf_range(0.4, 0.95)
		var base: Vector3 = (pts[0] as Vector3).lerp(pts[5], t)
		var side := dir.cross(Vector3.UP).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
		WorldSurround.tube(st, [base, base + (side + Vector3(0, 0.6, 0) + dir * 0.3).normalized() * rng.randf_range(0.8, 2.2)], [0.05, 0.01], 4)
	# the root plate: a disc of roots and earth, standing on end behind the trunk
	var plate := at - dir * 0.3 + Vector3(0, 0.7, 0)
	var ring: Array[Vector3] = []
	var rr: Array = []
	var side := dir.cross(Vector3.UP).normalized()
	for i in 9:
		var a := i * TAU / 8.0
		ring.append(plate + (side * cos(a) + Vector3.UP * sin(a)) * rng.randf_range(0.8, 1.1) - dir * 0.1)
		rr.append(0.18)
	WorldSurround.tube(st, ring, rr, 5)
	for i in 6:
		var a := rng.randf() * TAU
		var root_end := plate + (side * cos(a) + Vector3.UP * sin(a)) * rng.randf_range(1.1, 1.6) - dir * rng.randf_range(0.2, 0.5)
		WorldSurround.tube(st, [plate, root_end], [0.08, 0.01], 4)


## Nests in the forks of the trees nearest the walls.
func _nests_in_trees() -> void:
	for xf: Transform3D in s.tree_xforms:
		var o := xf.origin
		if s.play_distance(Vector2(o.x, o.z)) > 60.0 or rng.randf() > 0.07:
			continue
		var at := xf * Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(5.0, 6.2), rng.randf_range(-0.15, 0.15))
		var st := _st(_nests, at)
		var noise_r := rng.randf_range(0.28, 0.4)
		var sphere := SphereMesh.new()
		sphere.radius = noise_r
		sphere.height = noise_r * 1.1
		sphere.radial_segments = 8
		sphere.rings = 4
		st.append_from(sphere, 0, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.2, 0.7, 1.0)), at))
		# sticks poking out of it
		for k in 6:
			var a := rng.randf() * TAU
			var d := Vector3(cos(a), rng.randf_range(-0.2, 0.3), sin(a))
			WorldSurround.tube(st, [at + d * noise_r * 0.6, at + d * (noise_r + rng.randf_range(0.1, 0.3))], [0.012, 0.004], 3)
		stats["nests"] += 1


func _add(mesh: ArrayMesh, xf: Transform3D) -> void:
	_st(_batch, xf.origin).append_from(mesh, 0, xf)


func _st(table: Dictionary, at: Vector3) -> SurfaceTool:
	var c := Vector2i(floori(at.x / WorldSurround.CHUNK), floori(at.z / WorldSurround.CHUNK))
	if not table.has(c):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		table[c] = st
	return table[c]


func _commit() -> void:
	var nest_mat := StandardMaterial3D.new()
	nest_mat.albedo_color = Color(0.13, 0.11, 0.09)
	nest_mat.roughness = 1.0
	nest_mat.albedo_texture = load("res://assets/town/textures/gen/twigs_atlas.png")
	nest_mat.uv1_scale = Vector3(3, 3, 3)
	for table: Dictionary in [_batch, _nests]:
		for c: Vector2i in table:
			var st := table[c] as SurfaceTool
			st.generate_normals()
			st.generate_tangents()
			var mesh := st.commit()
			mesh.surface_set_material(0, _bark if table == _batch else nest_mat)
			var node := MeshInstance3D.new()
			node.name = "wood_ruin_%d_%d" % [c.x, c.y]
			node.mesh = mesh
			node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			s.add_child(node)
			s.ranged.append([node, RANGE, true])
