class_name WorldSurround
extends Node3D
## The land round the map: WorldPass.build calls attach().
##
## The town and the mill were two islands in an empty grey void. The ground
## stopped at the edge of each model: the mill road's plains ran out flat to
## x = +-80, the town's lawns stopped behind the last fences, and between the
## two there was nothing. Flat tree cards (backdrop_valley, backdrop_ends)
## stood in for the woods, and from the road they read as black walls. Seen
## from the road, from the mill yard or from a window, the world looked cut off.
##
## This builds, once at load:
## - Terrain: a 6 m height grid 330 m round the map. Where a ground mesh is, the
##   grid sits just under it. Everywhere else the land carries on from the
##   nearest edge of the map at that edge's height (smoothed, so no cliffs where
##   two edges meet) and rises away into low wooded hills.
## - A far ring of hills out to 2 km, a skyline for the haze to lie against.
## - A dead wood on all of it: the mill road's own alder model up close,
##   a low-poly stand-in past NEAR_RANGE, out to WOOD_REACH metres.
## - The lawn shader (lawn.gdshader) on the terrain and on the mill road's
##   plains, which were one flat beige colour.
## The flat tree cards go. Nothing here has collision: the edge walls already
## keep the player in. `--no-surround` leaves it all out, to compare.

const STEP := 6.0
const GRID_MIN := Vector2(-330.0, -320.0)      # x, z
const GRID_MAX := Vector2(342.0, 514.0)
const CENTRE := Vector2(4.0, 90.0)
## The ground meshes the land joins (by name prefix).
const GROUND_PREFIXES := ["ground_", "backdrop_mill_ground"]
## Where the player can go (inside the edge walls), as x, z, width, depth.
const PLAY := [Rect2(-31.5, -19.0, 70.5, 76.0), Rect2(-1.9, 57.0, 10.9, 64.0), Rect2(-9.3, 121.0, 28.3, 16.0)]
## The mill and its yard buildings: no trees here.
const BUILDINGS := [Rect2(-50.0, 131.0, 94.0, 58.0)]
## How close a tree may come to where the player can walk.
const TREE_CLEAR := 8.0
## Trees past this distance from the player's ground are not planted.
const WOOD_REACH := 240.0
## The alder model is drawn to here; the low-poly tree from here on.
## Low (Intel UHD class) draws the alders to a shorter range, without shadows.
const NEAR_RANGE := {"high": 85.0, "low": 55.0}
const FAR_RANGE := {"high": 900.0, "low": 600.0}
## Trees go in CHUNK-metre squares, all one model to a square (the squares
## differ): each square is drawn as alders within NEAR_RANGE of the camera and
## as low-poly trees beyond, so no tree is drawn twice or goes missing.
const CHUNK := 48.0
## The plain flat tree cards the wood replaces.
const CARDS := ["backdrop_valley", "backdrop_ends"]
## The level the land settles to far from the map.
const FAR_BASE := -2.5

var wp: WorldPass
var stats := {}
var _nx := 0
var _nz := 0
var _height := PackedFloat32Array()     # final terrain height per grid vertex
var _hills := FastNoiseLite.new()
var _bumps := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _near_nodes: Array[MultiMeshInstance3D] = []
var _far_nodes: Array[MultiMeshInstance3D] = []
var _quality := ""
var _ground: TriangleMesh
## Every tree planted in the wood (WoodFloor puts leaves and roots round them).
var tree_xforms: Array[Transform3D] = []
## What WoodFloor laid on the ground, for what grows on it (WoodFungi):
## logs as [centre, along, up, length, thickness (the 1 m mesh's scale)],
## stumps as [transform, height of the 1-scale mesh].
var fallen_logs: Array = []
var stumps: Array = []
## [node, {"high": range, "low": range}, shadow on High]: WoodFloor's chunks.
var ranged: Array = []


static func attach(world_pass: WorldPass) -> Dictionary:
	if "--no-surround" in OS.get_cmdline_user_args():      # for comparing
		return {}
	var s := WorldSurround.new()
	s.name = "WorldSurround"
	world_pass.add_child(s)
	s.wp = world_pass
	s.build()
	return s.stats


func build() -> void:
	var t0 := Time.get_ticks_msec()
	_hills.seed = 911
	_hills.frequency = 1.0 / 170.0
	_hills.fractal_octaves = 3
	_bumps.seed = 37
	_bumps.frequency = 1.0 / 28.0
	_bumps.fractal_octaves = 2
	_ridge.seed = 4242
	_ridge.frequency = 1.0 / 520.0
	_ridge.fractal_octaves = 3
	var town := wp.town
	for card in CARDS:
		var node := town.get_node_or_null(card) as Node3D
		if node:
			node.visible = false
			stats["cards_hidden"] = stats.get("cards_hidden", 0) + 1
	# the ground itself is drawn at any distance: it faded out at 46..88 m,
	# and the land below showed through
	for nm in ["ground_mill_road", "ground_mill_yard"]:
		var g := town.get_node_or_null(nm) as GeometryInstance3D
		if g:
			g.visibility_range_end = 0.0
	var lawn := _lawn_material()
	var ground := _ground_faces()
	_terrain(ground, lawn)
	_far_ring(lawn)
	_plains(lawn)
	_ground = ground
	_wood(ground)
	stats["floor"] = WoodFloor.new(self).build()   # grass, logs, stumps, stones under the trees (wood_floor.gd)
	stats["fungi"] = WoodFungi.new(self).build()   # bracket fungus and mushrooms on the logs and stumps (wood_fungi.gd)
	stats["snags"] = WoodSnags.new(self).build()   # snapped trunks, leaning and uprooted trees, nests (wood_snags.gd)
	stats["wrecks"] = WoodWrecks.new(self).build()   # cars left to rot past the wood's edge (wood_wrecks.gd)
	stats["hunting"] = HuntingStands.new(self).build()   # hunters' stands and posted boards on the trees (hunting_stands.gd)
	stats["landmarks"] = Landmarks.new(self).build()   # radio mast, water tower, pylons on the far hills (landmarks.gd)
	stats["wire_fence"] = WireFence.new(self).build()   # an old barbed-wire fence round the wood's edge (wire_fence.gd)
	stats["fly_tipping"] = FlyTipping.new(self).build()   # mattresses, a fridge, tyres dumped at the wood's edge (fly_tipping.gd)
	stats["mist"] = WoodMist.new(self).build()   # low mist lying in the wood's hollows (wood_mist.gd)
	_apply_quality(_quality if _quality != "" else "high")
	stats["ms"] = Time.get_ticks_msec() - t0


# --- Terrain -----------------------------------------------------------------

func _ground_faces() -> TriangleMesh:
	var faces := PackedVector3Array()
	for n in wp.town.get_children():
		if not (n is MeshInstance3D) or not (n as MeshInstance3D).visible:
			continue
		var nm := String(n.name)
		var keep := false
		for prefix: String in GROUND_PREFIXES:
			if nm.begins_with(prefix):
				keep = true
		if not keep:
			continue
		var mi := n as MeshInstance3D
		var f := mi.mesh.get_faces()
		var xf := mi.global_transform
		for i in f.size():
			faces.append(xf * f[i])
	var tm := TriangleMesh.new()
	tm.create_from_faces(faces)
	return tm


func _terrain(ground: TriangleMesh, lawn: Material) -> void:
	_nx = int(round((GRID_MAX.x - GRID_MIN.x) / STEP)) + 1
	_nz = int(round((GRID_MAX.y - GRID_MIN.y) / STEP)) + 1
	var n := _nx * _nz
	var gh := PackedFloat32Array()        # the map's ground height, or NAN off it
	gh.resize(n)
	for j in _nz:
		for i in _nx:
			var x := GRID_MIN.x + i * STEP
			var z := GRID_MIN.y + j * STEP
			var hit := ground.intersect_segment(Vector3(x, 80.0, z), Vector3(x, -80.0, z))
			gh[j * _nx + i] = (hit["position"] as Vector3).y if not hit.is_empty() else NAN

	# Off-map vertices reached from the grid's border are open land; any others
	# are holes inside the map (under the houses, say), which stay hidden.
	var open := PackedByteArray()
	open.resize(n)
	var queue: Array[int] = []
	for j in _nz:
		for i in _nx:
			if (i == 0 or j == 0 or i == _nx - 1 or j == _nz - 1) and is_nan(gh[j * _nx + i]):
				open[j * _nx + i] = 1
				queue.append(j * _nx + i)
	var head := 0
	while head < queue.size():
		var k := queue[head]
		head += 1
		var i := k % _nx
		var j := k / _nx
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var a := i + d.x
			var b := j + d.y
			if a < 0 or b < 0 or a >= _nx or b >= _nz:
				continue
			var kk := b * _nx + a
			if open[kk] == 0 and is_nan(gh[kk]):
				open[kk] = 1
				queue.append(kk)

	# Distance to the map, and the height of the map's edge nearest each vertex
	# (two-pass chamfer).
	var dist := PackedFloat32Array()
	var edge := PackedFloat32Array()
	dist.resize(n)
	edge.resize(n)
	for k in n:
		dist[k] = 0.0 if not is_nan(gh[k]) else 1e9
		edge[k] = gh[k] if not is_nan(gh[k]) else 0.0
	var diag := STEP * sqrt(2.0)
	var fwd: Array = [[-1, 0, STEP], [-1, -1, diag], [0, -1, STEP], [1, -1, diag]]
	var back: Array = [[1, 0, STEP], [1, 1, diag], [0, 1, STEP], [-1, 1, diag]]
	for pass_ in 2:
		var offs: Array = fwd if pass_ == 0 else back
		for jj in _nz:
			var j := jj if pass_ == 0 else _nz - 1 - jj
			for ii in _nx:
				var i := ii if pass_ == 0 else _nx - 1 - ii
				var k := j * _nx + i
				for o: Array in offs:
					var a: int = i + o[0]
					var b: int = j + o[1]
					if a < 0 or b < 0 or a >= _nx or b >= _nz:
						continue
					var cand: float = dist[b * _nx + a] + o[2]
					if cand < dist[k]:
						dist[k] = cand
						edge[k] = edge[b * _nx + a]

	# Smooth the edge heights over open land, so where the nearest edge
	# changes (the 4.6 m west plateau, the -9.4 m east hollow, the town at
	# -0.5) the land runs between them instead of stepping.
	var base := edge.duplicate()
	var tmp := base.duplicate()
	for it in 48:
		for j in range(1, _nz - 1):
			for i in range(1, _nx - 1):
				var k := j * _nx + i
				if not is_nan(gh[k]):
					continue
				tmp[k] = (base[k - 1] + base[k + 1] + base[k - _nx] + base[k + _nx]) * 0.25
		var swap := base
		base = tmp
		tmp = swap

	_height.resize(n)
	for j in _nz:
		for i in _nx:
			var k := j * _nx + i
			var x := GRID_MIN.x + i * STEP
			var z := GRID_MIN.y + j * STEP
			if not is_nan(gh[k]):
				# under the map's own ground; close under it at the map's edge
				var at_edge := false
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var a := clampi(i + d.x, 0, _nx - 1)
					var b := clampi(j + d.y, 0, _nz - 1)
					if is_nan(gh[b * _nx + a]):
						at_edge = true
				_height[k] = gh[k] - (0.12 if at_edge else 0.8)
			elif open[k] == 0:
				_height[k] = base[k] - 1.5
			else:
				_height[k] = land_height(x, z, dist[k], edge[k], base[k])

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in _nz:
		for i in _nx:
			var k := j * _nx + i
			var x := GRID_MIN.x + i * STEP
			var z := GRID_MIN.y + j * STEP
			st.set_color(_land_colour(x, z, dist[k] if open[k] == 1 else 0.0))
			st.set_uv(Vector2(x, z) * 0.25)
			st.add_vertex(Vector3(x, _height[k], z))
	for j in _nz - 1:
		for i in _nx - 1:
			var k := j * _nx + i
			st.add_index(k)
			st.add_index(k + 1)
			st.add_index(k + _nx)
			st.add_index(k + 1)
			st.add_index(k + _nx + 1)
			st.add_index(k + _nx)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = "surround_land"
	mi.mesh = st.commit()
	mi.material_override = lawn
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	stats["land_vertices"] = n


## The land at (x, z), `d` metres from the map, whose nearest edge is at
## height `edge` and whose smoothed edge level is `base`.
func land_height(x: float, z: float, d: float, edge: float, base: float) -> float:
	var b := lerpf(edge, base, smoothstep(0.0, 24.0, d))
	b = lerpf(b, FAR_BASE, smoothstep(90.0, 250.0, d))
	var rise := 2.5 * smoothstep(0.0, 50.0, d) + 13.0 * smoothstep(30.0, 280.0, d) + 30.0 * smoothstep(240.0, 1000.0, d)
	var hills := (_hills.get_noise_2d(x, z) * 0.5 + 0.5) * 14.0 * smoothstep(15.0, 120.0, d)
	var ridges := (_ridge.get_noise_2d(x, z) * 0.5 + 0.5) * 120.0 * smoothstep(450.0, 1600.0, d)
	var bumps := _bumps.get_noise_2d(x, z) * 0.7 * smoothstep(2.0, 18.0, d)
	return b - 0.08 + rise + hills + ridges + bumps


## Dead grass near the map, darker and browner under the wood further out.
## Alpha is lawn.gdshader's bare-earth mask.
func _land_colour(x: float, z: float, d: float) -> Color:
	var v := _bumps.get_noise_2d(x * 0.37, z * 0.37) * 0.5 + 0.5
	var near := Color(0.5, 0.47, 0.4).lerp(Color(0.44, 0.42, 0.36), v)
	var wood := Color(0.3, 0.27, 0.22)
	var c := near.lerp(wood, smoothstep(20.0, 160.0, d))
	c.a = clampf(0.25 + v * 0.5 + smoothstep(30.0, 120.0, d) * 0.15, 0.0, 1.0)
	return c


## Hills out to 2 km round the map, under the grid where they overlap it.
func _far_ring(lawn: Material) -> void:
	var radii := [300.0, 350.0, 410.0, 480.0, 570.0, 680.0, 820.0, 990.0, 1200.0, 1450.0, 1750.0, 2100.0]
	var sides := 128
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: float in radii:
		for s in sides:
			var a := TAU * s / sides
			var x := CENTRE.x + cos(a) * r
			var z := CENTRE.y + sin(a) * r
			var d := _map_distance(x, z)
			var y := land_height(x, z, d, FAR_BASE, FAR_BASE)
			if x > GRID_MIN.x and x < GRID_MAX.x and z > GRID_MIN.y and z < GRID_MAX.y:
				y -= 6.0        # tucked under the grid
			st.set_color(_land_colour(x, z, d))
			st.set_uv(Vector2(x, z) * 0.25)
			st.add_vertex(Vector3(x, y, z))
	for ri in radii.size() - 1:
		for s in sides:
			var a := ri * sides + s
			var b := ri * sides + (s + 1) % sides
			st.add_index(a)
			st.add_index(a + sides)
			st.add_index(b)
			st.add_index(b)
			st.add_index(a + sides)
			st.add_index(b + sides)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = "surround_hills"
	mi.mesh = st.commit()
	mi.material_override = lawn
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Roughly how far (x, z) is from the map's ground (its bounding box).
func _map_distance(x: float, z: float) -> float:
	var dx := maxf(maxf(-80.0 - x, x - 80.0), 0.0)
	var dz := maxf(maxf(-22.0 - z, z - 197.0), 0.0)
	return sqrt(dx * dx + dz * dz)


## Height of the terrain grid at (x, z) (bilinear).
func terrain_y(x: float, z: float) -> float:
	var fx := clampf((x - GRID_MIN.x) / STEP, 0.0, _nx - 1.001)
	var fz := clampf((z - GRID_MIN.y) / STEP, 0.0, _nz - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var k := j * _nx + i
	var top := lerpf(_height[k], _height[k + 1], u)
	var bottom := lerpf(_height[k + _nx], _height[k + _nx + 1], u)
	return lerpf(top, bottom, v)


# --- Materials ---------------------------------------------------------------

## The town's lawn shader, as on its dead lawns, with fewer leaves.
func _lawn_material() -> Material:
	var lawns := wp.town.get_node_or_null("ground_lawns") as MeshInstance3D
	var mat: ShaderMaterial = null
	if lawns:
		for s in lawns.mesh.get_surface_count():
			var m := lawns.get_surface_override_material(s) as ShaderMaterial
			if m:
				mat = m.duplicate() as ShaderMaterial
				break
	if mat == null:
		var plain := StandardMaterial3D.new()
		plain.albedo_color = Color(0.36, 0.33, 0.27)
		plain.vertex_color_use_as_albedo = true
		plain.roughness = 0.95
		return plain
	mat.set_shader_parameter("tint_gain", 1.25)
	mat.set_shader_parameter("leaf_amount", 0.4)
	mat.set_shader_parameter("grass_size", 3.5)
	return mat


## The mill road's plains (its lawn_dead surfaces) were one flat colour: the
## lawn shader on them too, with bare patches from a noise.
func _plains(lawn: Material) -> void:
	var mi := wp.town.get_node_or_null("ground_mill_road") as MeshInstance3D
	if mi == null or not (lawn is ShaderMaterial):
		return
	var mesh := ArrayMesh.new()
	var xf := mi.global_transform
	var changed := 0
	for si in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(si)
		var mat := mi.mesh.surface_get_material(si)
		if mat and mat.resource_name.begins_with("lawn"):
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var cols := PackedColorArray()
			cols.resize(v.size())
			for i in v.size():
				var w := xf * v[i]
				var road := absf(w.x - 3.5)     # the verges by the road are trodden
				var c := _land_colour(w.x, w.z, 0.0)
				c.a = clampf(c.a + 0.35 * (1.0 - smoothstep(4.0, 9.0, road)), 0.0, 1.0)
				cols[i] = c
			arrays[Mesh.ARRAY_COLOR] = cols
			mat = lawn
			changed += 1
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(si, mat)
	mi.mesh = mesh
	stats["plain_surfaces"] = changed


# --- The wood ----------------------------------------------------------------

func _wood(ground: TriangleMesh) -> void:
	var near_meshes: Array[Mesh] = []
	for mm in wp.town.find_children("*", "MultiMeshInstance3D", true, false):
		var mesh := (mm as MultiMeshInstance3D).multimesh.mesh
		if mesh and mesh.resource_name.begins_with("town_kit_valley_tree") and not mesh in near_meshes:
			near_meshes.append(mesh)
	if near_meshes.is_empty():
		return
	var bark := near_meshes[0].surface_get_material(0)
	var far_meshes: Array[Mesh] = [_far_tree(1, bark), _far_tree(2, bark), _far_tree(3, bark)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var space := get_world_3d().direct_space_state
	var groups := {}        # [chunk x, chunk z, variant] -> Array[Transform3D]
	var spacing := 6.5
	var planted := 0
	# Groves and clearings, not an even plantation: a slow noise thins the
	# wood to open ground in places and thickens it in others; some trees come
	# up in twos and threes from one spot, and a grove's trees stand taller.
	# Each square mixes two of the three models, so neighbours differ.
	var groves := FastNoiseLite.new()
	groves.seed = 77
	groves.frequency = 0.021
	groves.fractal_octaves = 2
	var z := GRID_MIN.y + 4.0
	while z < GRID_MAX.y - 4.0:
		var x := GRID_MIN.x + 4.0
		while x < GRID_MAX.x - 4.0:
			var p := Vector2(x + rng.randf_range(-2.6, 2.6), z + rng.randf_range(-2.6, 2.6))
			x += spacing
			var away := _play_distance(p)
			var grove := clampf(groves.get_noise_2d(p.x, p.y) * 0.9 + 0.5, 0.0, 1.0)
			var chance := minf(0.95, lerpf(0.8, 0.28, smoothstep(30.0, WOOD_REACH, away)) * lerpf(0.2, 1.3, grove))
			if away < TREE_CLEAR or away > WOOD_REACH or rng.randf() > chance or _in_buildings(p):
				continue
			var spots: Array[Vector2] = [p]
			var size := rng.randf_range(0.75, 1.45) * lerpf(0.88, 1.12, grove)
			if rng.randf() < 0.12 + 0.22 * grove:
				for k in 1 + int(rng.randf() < 0.35):
					var a := rng.randf() * TAU
					spots.append(p + Vector2(cos(a), sin(a)) * rng.randf_range(1.2, 2.6))
			for i in spots.size():
				var at := spots[i]
				if i > 0 and (_play_distance(at) < TREE_CLEAR or _in_buildings(at)):
					continue
				var y := terrain_y(at.x, at.y)
				var hit := ground.intersect_segment(Vector3(at.x, 80.0, at.y), Vector3(at.x, -80.0, at.y))
				if not hit.is_empty():
					y = (hit["position"] as Vector3).y
				# nothing solid in the way (the mill's wing, a car, a wall)
				var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, y + 30.0, at.y), Vector3(at.x, y + 0.3, at.y))
				if not space.intersect_ray(q).is_empty():
					continue
				var basis := Basis(Vector3.UP, rng.randf() * TAU)
				# the ones sharing a spot lean apart
				var lean_dir := Vector3(at.x - p.x, 0, at.y - p.y).normalized() if i > 0 else \
						Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
				var lean := rng.randf_range(0.06, 0.16) if i > 0 else rng.randf_range(0.0, 0.09)
				basis = Basis(lean_dir.cross(Vector3.UP).normalized() * -1.0, lean) * basis
				basis = basis.scaled(Vector3.ONE * (size * (rng.randf_range(0.6, 0.85) if i > 0 else 1.0)))
				var xf := Transform3D(basis, Vector3(at.x, y - 0.12, at.y))
				tree_xforms.append(xf)
				var cx := floori(at.x / CHUNK)
				var cz := floori(at.y / CHUNK)
				var variant := posmod(cx * 7 + cz * 13 + (1 if rng.randf() < 0.4 else 0), 3)
				var key := Vector3i(cx, cz, variant)
				if not groups.has(key):
					groups[key] = []
				groups[key].append(xf)
				planted += 1
		z += spacing
	for key: Vector3i in groups:
		var variant := key.z
		var near_node := _chunk(near_meshes[variant % near_meshes.size()], groups[key])
		near_node.visibility_range_end_margin = 6.0
		_near_nodes.append(near_node)
		var far_node := _chunk(far_meshes[variant], groups[key])
		far_node.visibility_range_begin_margin = 6.0
		far_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_far_nodes.append(far_node)
	_apply_quality("high")
	stats["trees"] = planted
	stats["wood_chunks"] = groups.size()


## Follows main.gd's quality setting (F1), as town.gd does.
func _process(_delta: float) -> void:
	var main := wp.get_parent().get_parent() if wp and wp.get_parent() else null
	if main and "quality" in main and main.quality != _quality:
		_apply_quality(main.quality)


func _apply_quality(level: String) -> void:
	_quality = level
	var key := "high" if level == "high" else "low"
	for node in _near_nodes:
		node.visibility_range_end = NEAR_RANGE[key]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key == "high" \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for node in _far_nodes:
		node.visibility_range_begin = NEAR_RANGE[key]
		node.visibility_range_end = FAR_RANGE[key]
	for r: Array in ranged:
		var node := r[0] as GeometryInstance3D
		node.visibility_range_end = r[1][key]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key == "high" and r[2] \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _chunk(mesh: Mesh, list: Array) -> MultiMeshInstance3D:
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
	node.name = "wood_" + mesh.resource_name
	node.multimesh = mm
	node.position = centre
	node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	add_child(node)
	return node


## Where something can stand at p: on the map's ground or the terrain, with
## nothing solid over it. INF if a wall, a car or a building is in the way.
func spot(p: Vector2) -> Vector3:
	var y := terrain_y(p.x, p.y)
	var hit := _ground.intersect_segment(Vector3(p.x, 80.0, p.y), Vector3(p.x, -80.0, p.y))
	if not hit.is_empty():
		y = (hit["position"] as Vector3).y
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 30.0, p.y), Vector3(p.x, y - 0.4, p.y))
	var solid := get_world_3d().direct_space_state.intersect_ray(q)
	if not solid.is_empty():
		var body := solid["collider"] as Node
		var owner_name := String(body.get_parent().name) if body.get_parent() else String(body.name)
		# soft ground is fine; tarmac, paving and anything standing up is not
		if not (owner_name.begins_with("ground_lawns") or owner_name.begins_with("ground_mill_road")
				or owner_name.begins_with("ground_beyond") or owner_name.begins_with("backdrop_mill_ground")):
			return Vector3.INF
		if (solid["position"] as Vector3).y > y + 0.3:
			return Vector3.INF
	return Vector3(p.x, y, p.y)


## How far p is from the nearest place the player can walk.
func play_distance(p: Vector2) -> float:
	return _play_distance(p)


func in_buildings(p: Vector2) -> bool:
	return _in_buildings(p)


func _play_distance(p: Vector2) -> float:
	var best := INF
	for r: Rect2 in PLAY:
		var dx := maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0)
		var dz := maxf(maxf(r.position.y - p.y, p.y - r.end.y), 0.0)
		best = minf(best, sqrt(dx * dx + dz * dz))
	return best


func _in_buildings(p: Vector2) -> bool:
	for r: Rect2 in BUILDINGS:
		if r.has_point(p):
			return true
	return false


## A dead tree in about 55 triangles, seen from NEAR_RANGE on: a leaning
## trunk and five branches, the alder's height (about 7 m). At that distance
## it is a silhouette.
func _far_tree(seed_: int, bark: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean := Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.5, 0.5))
	var trunk: Array[Vector3] = []
	for i in 4:
		var t := i / 3.0
		trunk.append(lean * t * t + Vector3(0.0, t * 7.4, 0.0))
	tube(st, trunk, [0.27, 0.17, 0.09, 0.02], 4)
	for b in 5:
		var base: Vector3 = trunk[1].lerp(trunk[2], rng.randf_range(0.0, 1.0))
		var a := b * 2.4 + rng.randf_range(-0.4, 0.4)
		var tip := base + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(1.3, 2.3) + Vector3(0.0, rng.randf_range(1.2, 2.4), 0.0)
		tube(st, [base, tip], [0.07, 0.015], 3)
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.resource_name = "far_tree_%d" % seed_
	mesh.surface_set_material(0, bark)
	return mesh


static func tube(st: SurfaceTool, pts: Array, radii: Array, sides: int) -> void:
	var rings: Array = []
	for i in pts.size():
		var p: Vector3 = pts[i]
		var dir: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var side := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.FORWARD).normalized()
		var up := dir.cross(side).normalized()
		var ring: Array = []
		for s in sides + 1:
			var a := TAU * s / sides
			ring.append(p + (side * cos(a) + up * sin(a)) * float(radii[i]))
		rings.append(ring)
	for i in pts.size() - 1:
		for s in sides:
			var a: Vector3 = rings[i][s]
			var b: Vector3 = rings[i][s + 1]
			var c: Vector3 = rings[i + 1][s + 1]
			var d: Vector3 = rings[i + 1][s]
			var u0 := float(s) / sides
			var u1 := float(s + 1) / sides
			for v: Array in [[a, Vector2(u0, i)], [c, Vector2(u1, i + 1)], [b, Vector2(u1, i)],
					[a, Vector2(u0, i)], [d, Vector2(u0, i + 1)], [c, Vector2(u1, i + 1)]]:
				st.set_uv(v[1])
				st.add_vertex(v[0])
