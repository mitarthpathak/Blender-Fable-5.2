class_name WoodFloor
extends RefCounted
## The floor of the dead wood round the map (WorldSurround calls build()).
##
## Past the edge walls the land was bare: trees standing on clean lawn shader.
## This lays what a wood floor has, thickest near the walls where the player
## sees it close, thinning out to REACH metres:
## - grass clumps, tufts and weeds (the town's own kit meshes), in patches;
## - loose branches and grass round the tree feet;
## - fallen trunks lying along the slope, and the stumps they broke from;
## - stones half sunk in the ground, and loose branches;
## - low dead shrubs.
## Kit meshes go into MultiMeshes per 48 m square, so their wind shaders see
## each instance; stones, logs and branches made here share one mesh per square.
## Small things are drawn to SMALL_RANGE, big ones to BIG_RANGE (WorldSurround
## follows the F1 quality setting for both).

const REACH := 90.0
const SMALL_RANGE := {"high": 52.0, "low": 34.0}
const BIG_RANGE := {"high": 95.0, "low": 60.0}
const KIT := {
	"clump": "town_kit_grass_clump_", "tuft": "town_kit_grass_tuft_", "weed": "town_kit_weed_",
	"shrub": "town_kit_shrub_",
}

var s: WorldSurround
var rng := RandomNumberGenerator.new()
var kit := {}           # KIT key -> Array[Mesh]
var _multi := {}        # [Mesh, chunk] -> [Array[Transform3D], big]
var _batch := {}        # chunk -> {Material: SurfaceTool}
var _logs: Array[ArrayMesh] = []
var _stones: Array[ArrayMesh] = []
var _branch: ArrayMesh
var _stumps: Array[ArrayMesh] = []
var _stump_h: Array[float] = []      # how tall each stump mesh stands to its break
var stats := {}


func _init(surround: WorldSurround) -> void:
	s = surround
	rng.seed = 6061


func build() -> Dictionary:
	var t0 := Time.get_ticks_msec()
	_collect()
	if kit.get("clump", []).is_empty():
		return {}
	_make_meshes()
	_ground_cover()
	_tree_feet()
	_scatter()
	_commit()
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


# --- What it is made of -----------------------------------------------------------

func _collect() -> void:
	for n in s.wp.town.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh
		if n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
			mesh = (n as MultiMeshInstance3D).multimesh.mesh
		if mesh == null:
			continue
		var rn := String(mesh.resource_name)
		for key: String in KIT:
			if rn.begins_with(KIT[key]):
				if not kit.has(key):
					kit[key] = []
				# two or three looks of each are plenty, and each look is a
				# draw per 48 m square
				if not mesh in kit[key] and kit[key].size() < (3 if key == "clump" else 2):
					kit[key].append(mesh)


## The bark of the wood's own trees, stilled (no wind) for things lying down.
func _bark() -> Material:
	for mm in s.wp.town.find_children("*", "MultiMeshInstance3D", true, false):
		var mesh := (mm as MultiMeshInstance3D).multimesh.mesh
		if mesh and String(mesh.resource_name).begins_with("town_kit_valley_tree"):
			var m := mesh.surface_get_material(0)
			if m is ShaderMaterial:
				var still := (m as ShaderMaterial).duplicate() as ShaderMaterial
				still.set_shader_parameter("wind", 0.0)
				still.set_shader_parameter("moss_amount", 0.05)   # lying down the shader reads it all as foot
				return still
			return m
	var plain := StandardMaterial3D.new()
	plain.albedo_color = Color(0.35, 0.32, 0.28)
	return plain


func _make_meshes() -> void:
	var bark := _bark()
	for i in 3:
		_logs.append(_log_mesh(i, bark))
	var stone := MillKit.material("concrete")
	for i in 4:
		_stones.append(_stone_mesh(i, stone))
	_branch = _branch_mesh(bark)
	for i in 2:
		_stumps.append(_stump_mesh(i, bark))


## A fallen trunk 1 m long (scaled to length), lying along x, with snapped
## branch stubs and a ragged broken end.
func _log_mesh(seed_: int, bark: Material) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 300 + seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	var radii: Array = []
	for i in 6:
		var t := i / 5.0
		pts.append(Vector3(t - 0.5, r.randf_range(-0.01, 0.01), r.randf_range(-0.015, 0.015)))
		radii.append(lerpf(0.05, 0.032, t) * r.randf_range(0.9, 1.1))
	radii[5] = radii[4] * 0.55          # the snapped end narrows to splinters
	WorldSurround.tube(st, pts, radii, 8)
	for k in r.randi_range(2, 4):
		var base := Vector3(r.randf_range(-0.35, 0.4), 0.0, 0.0)
		var a := r.randf_range(-2.4, 2.4)
		var dir := Vector3(r.randf_range(0.2, 0.6), cos(a), sin(a)).normalized()
		WorldSurround.tube(st, [base, base + dir * r.randf_range(0.06, 0.14)], [0.016, 0.008], 5)
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, bark)
	return mesh


## A stone about 1 m across, flattened and lumpy.
func _stone_mesh(seed_: int, mat: Material) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = 70 + seed_
	noise.frequency = 1.4
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 10
	sphere.rings = 6
	var arrays := sphere.get_mesh_arrays()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var c := PackedColorArray()
	var tone := 0.62 + seed_ * 0.05
	for i in v.size():
		var p := v[i]
		var bump := 1.0 + noise.get_noise_3dv(p * 2.0) * 0.35
		p *= bump
		p.y *= 0.55 + seed_ * 0.06
		v[i] = p
		# the top weathers greener-grey, the foot stays dark and damp
		var top := clampf(p.y * 2.5 + 0.4, 0.0, 1.0)
		c.append(Color(tone, tone, tone * 0.95).lerp(Color(0.5, 0.55, 0.42), top * 0.35) * lerpf(0.6, 1.0, top))
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_NORMAL] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


## A stump about 0.6 m across: a root flare, the trunk, and a broken top
## that leans to one side in splinters.
func _stump_mesh(seed_: int, bark: Material) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 510 + seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := r.randf_range(0.45, 0.9)
	_stump_h.append(h)
	var tip := Vector3(r.randf_range(-0.08, 0.08), h + r.randf_range(0.15, 0.35), r.randf_range(-0.08, 0.08))
	WorldSurround.tube(st, [Vector3(0, -0.15, 0), Vector3(0, 0.08, 0), Vector3(0, h * 0.6, 0), Vector3(0, h, 0), tip],
		[0.42, 0.3, 0.25, 0.22, 0.04], 9)
	# roots running out into the ground
	for k in r.randi_range(3, 5):
		var a := k * TAU / 5.0 + r.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		WorldSurround.tube(st, [d * 0.15 + Vector3(0, 0.1, 0), d * 0.55 + Vector3(0, -0.02, 0), d * r.randf_range(0.8, 1.1) + Vector3(0, -0.12, 0)],
			[0.1, 0.06, 0.02], 5)
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, bark)
	return mesh


## A fallen branch 1 m long with two side twigs.
func _branch_mesh(bark: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldSurround.tube(st, [Vector3(-0.5, 0, 0), Vector3(0, 0.01, 0.03), Vector3(0.5, 0, -0.02)], [0.035, 0.026, 0.012], 5)
	WorldSurround.tube(st, [Vector3(-0.1, 0, 0.02), Vector3(0.12, 0.02, 0.3)], [0.014, 0.004], 4)
	WorldSurround.tube(st, [Vector3(0.2, 0, -0.01), Vector3(0.42, 0.01, -0.22)], [0.011, 0.003], 4)
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, bark)
	return mesh


# --- Where it goes ------------------------------------------------------------------

## Grass, tufts and weeds in patches: dense by the walls, sparse deep in.
func _ground_cover() -> void:
	var patches := FastNoiseLite.new()
	patches.seed = 812
	patches.frequency = 1.0 / 9.0
	var step := 1.5
	var n := 0
	var z := WorldSurround.GRID_MIN.y
	while z < WorldSurround.GRID_MAX.y:
		var x := WorldSurround.GRID_MIN.x
		while x < WorldSurround.GRID_MAX.x:
			var p := Vector2(x + rng.randf_range(-0.7, 0.7), z + rng.randf_range(-0.7, 0.7))
			x += step
			var d := s.play_distance(p)
			if d < 0.5 or d > 65.0:
				continue
			var patch := patches.get_noise_2d(p.x, p.y) * 0.5 + 0.5
			var chance := lerpf(0.9, 0.18, smoothstep(3.0, 65.0, d)) * lerpf(0.25, 1.3, patch)
			if rng.randf() > chance or s.in_buildings(p):
				continue
			var at := s.spot(p)
			if at == Vector3.INF:
				continue
			var roll := rng.randf()
			if roll < 0.55:
				var sc := rng.randf_range(1.0, 1.9)
				_kit("clump", at, sc, 0.1 * sc, false)
			elif roll < 0.85:
				_kit("tuft", at, rng.randf_range(1.0, 1.6), 0.02, false)
			else:
				_kit("weed", at, rng.randf_range(0.8, 1.3), 0.02, false)
			n += 1
		z += step
	stats["grass"] = n


## Round the trees nearest the walls: branches they have dropped, and a
## clump or two of grass at their roots.
func _tree_feet() -> void:
	var dropped := 0
	for xf: Transform3D in s.tree_xforms:
		var o := xf.origin
		if s.play_distance(Vector2(o.x, o.z)) > 70.0:
			continue
		for k in rng.randi_range(0, 3):
			var a := rng.randf() * TAU
			var r := rng.randf_range(0.8, 3.5)
			var at := s.spot(Vector2(o.x + cos(a) * r, o.z + sin(a) * r))
			if at != Vector3.INF:
				_batched(_branch, _lie(at, 0.02, rng.randf_range(0.6, 1.6), 0.08), at)
				dropped += 1
		for k in rng.randi_range(0, 2):
			var a := rng.randf() * TAU
			var at := s.spot(Vector2(o.x + cos(a) * 0.6, o.z + sin(a) * 0.6))
			if at != Vector3.INF:
				var sc := rng.randf_range(1.1, 1.8)
				_kit("clump", at, sc, 0.1 * sc, false)
	stats["dropped_branches"] = dropped


## Logs, stumps, stones, branches and shrubs.
func _scatter() -> void:
	var counts := {"logs": 0, "stumps": 0, "stones": 0, "branches": 0, "shrubs": 0}
	var step := 3.0
	var z := WorldSurround.GRID_MIN.y
	while z < WorldSurround.GRID_MAX.y:
		var x := WorldSurround.GRID_MIN.x
		while x < WorldSurround.GRID_MAX.x:
			var p := Vector2(x + rng.randf_range(-1.4, 1.4), z + rng.randf_range(-1.4, 1.4))
			x += step
			var d := s.play_distance(p)
			if d < 1.0 or d > REACH or s.in_buildings(p):
				continue
			var near := 1.0 - smoothstep(10.0, REACH, d) * 0.7
			var roll := rng.randf() / near
			if roll < 0.035:
				if _place_log(p, d):
					counts["logs"] += 1
			elif roll < 0.06:
				var at := s.spot(p)
				if at != Vector3.INF:
					var sc := rng.randf_range(0.8, 1.3)
					var which := rng.randi_range(0, 1)
					var xf := _lie(at, 0.05 * sc, sc, 0.06)
					_batched(_stumps[which], xf, at)
					s.stumps.append([xf, _stump_h[which]])
					counts["stumps"] += 1
			elif roll < 0.17:
				var at := s.spot(p)
				if at != Vector3.INF:
					var sc := rng.randf_range(0.18, 0.5) if rng.randf() < 0.85 else rng.randf_range(0.6, 1.1)
					_batched(_stones[rng.randi_range(0, 3)], _lie(at, sc * 0.3, sc, 0.25), at)
					counts["stones"] += 1
			elif roll < 0.42 and d < 50.0:
				var at := s.spot(p)
				if at != Vector3.INF:
					_batched(_branch, _lie(at, 0.02, rng.randf_range(0.7, 1.8), 0.08), at)
					counts["branches"] += 1
			elif roll < 0.5 and d > 3.0:
				var at := s.spot(p)
				if at != Vector3.INF and kit.has("shrub"):
					_kit("shrub", at, rng.randf_range(1.0, 1.9), 0.05, true)
					counts["shrubs"] += 1
		z += step
	stats.merge(counts)


## A fallen trunk 3..8 m long, lying along the ground between its two ends.
func _place_log(p: Vector2, d: float) -> bool:
	var length := rng.randf_range(3.0, 8.0)
	var yaw := rng.randf() * TAU
	var dir := Vector2(cos(yaw), sin(yaw))
	var a := p - dir * length * 0.5
	var b := p + dir * length * 0.5
	# the whole log stays out of the play area
	if s.play_distance(a) < 1.0 or s.play_distance(b) < 1.0 or s.play_distance(p) < 1.0:
		return false
	var at := s.spot(a)
	var bt := s.spot(b)
	var mid := s.spot(p)
	if at == Vector3.INF or bt == Vector3.INF or mid == Vector3.INF:
		return false
	var thick := rng.randf_range(4.0, 7.0) * lerpf(0.9, 1.15, rng.randf())   # radius 0.2..0.35 m
	var along := (bt - at).normalized()
	var side := along.cross(Vector3.UP).normalized()
	var up := side.cross(along).normalized()
	var basis := Basis(along * length, up * thick, -side * thick)
	basis = basis * Basis(Vector3.RIGHT, rng.randf() * TAU)
	var centre := (at + bt) * 0.5
	centre.y = minf(centre.y, mid.y) + thick * 0.032      # sunk a little into the ground
	_batched(_logs[rng.randi_range(0, 2)], Transform3D(basis, centre), centre)
	s.fallen_logs.append([centre, along, up, length, thick])
	return true


## A transform for something lying on the ground at `at`, sunk `sink` metres,
## scaled `scale`, turned and tipped up to `tilt` radians.
func _lie(at: Vector3, sink: float, scale: float, tilt: float) -> Transform3D:
	var b := Basis(Vector3.UP, rng.randf() * TAU)
	b = Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, tilt)) * b
	return Transform3D(b.scaled(Vector3.ONE * scale), at - Vector3(0, sink, 0))


func _kit(key: String, at: Vector3, scale: float, sink: float, big: bool) -> void:
	var meshes: Array = kit.get(key, [])
	if meshes.is_empty():
		return
	var mesh: Mesh = meshes[rng.randi_range(0, meshes.size() - 1)]
	var b := Basis(Vector3.UP, rng.randf() * TAU)
	b = Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.12)) * b
	var xf := Transform3D(b.scaled(Vector3.ONE * scale), at - Vector3(0, sink, 0))
	var k := [mesh, _chunk_of(at)]
	if not _multi.has(k):
		_multi[k] = [[], big]
	_multi[k][0].append(xf)


func _batched(mesh: ArrayMesh, xf: Transform3D, at: Vector3) -> void:
	var c := _chunk_of(at)
	if not _batch.has(c):
		_batch[c] = {}
	var mat := mesh.surface_get_material(0)
	if not _batch[c].has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batch[c][mat] = st
	(_batch[c][mat] as SurfaceTool).append_from(mesh, 0, xf)


func _chunk_of(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / WorldSurround.CHUNK), floori(at.z / WorldSurround.CHUNK))


# --- Into the scene -----------------------------------------------------------------

func _commit() -> void:
	var nodes := 0
	var instances := 0
	for k: Array in _multi:
		var mesh: Mesh = k[0]
		var list: Array = _multi[k][0]
		var centre := Vector3.ZERO
		for xf: Transform3D in list:
			centre += xf.origin
		centre /= list.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, (list[i] as Transform3D).translated(-centre))
		var node := MultiMeshInstance3D.new()
		node.name = "floor_" + String(mesh.resource_name)
		node.multimesh = mm
		node.position = centre
		_add(node, _multi[k][1])
		nodes += 1
		instances += list.size()
	for c: Vector2i in _batch:
		var mesh := ArrayMesh.new()
		for mat: Material in _batch[c]:
			(_batch[c][mat] as SurfaceTool).commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		var node := MeshInstance3D.new()
		node.name = "floor_wood_%d_%d" % [c.x, c.y]
		node.mesh = mesh
		_add(node, true)
		nodes += 1
	stats["nodes"] = nodes
	stats["kit_instances"] = instances


func _add(node: GeometryInstance3D, big: bool) -> void:
	node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	node.visibility_range_end_margin = 4.0
	s.add_child(node)
	s.ranged.append([node, BIG_RANGE if big else SMALL_RANGE, big])
