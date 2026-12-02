class_name RoofDetail
extends RefCounted
## What sits on the town's roofs (WorldPass.build calls attach()):
##
## - On every pitched roof, an old TV aerial at one end of the ridge. It is a
##   mast with a boom and its crossed elements, and three guy wires down to the
##   roof. Some are bent over, and one has lost half its elements.
## - A satellite dish on a short arm beside some of the aerials, its face
##   grimed and its feed arm rusted.
## - On the flat roofs (the shops), a dish on a weighted stand, a vent box and
##   pipes.
##
## The roofs are found from the house meshes themselves: the ridge is the top
## line of each house's roof surfaces (roof_shingle, roof_slate, roof_tin).
## The player's own house is left as it is.

const ROOF_MATS := ["roof_shingle", "roof_slate", "roof_tin"]
const RANGE := 160.0

var rng := RandomNumberGenerator.new()
var _metal := SurfaceTool.new()
var _dish := SurfaceTool.new()
var _box := SurfaceTool.new()
var stats := {"aerials": 0, "dishes": 0, "flat_roofs": 0}


static func attach(wp: WorldPass) -> Dictionary:
	if wp.town == null:
		return {}
	return RoofDetail.new().build(wp.town)


func build(town: Node3D) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	rng.seed = 4410
	for st in [_metal, _dish, _box]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in town.get_children():
		var nm := String(n.name)
		if not (n is MeshInstance3D) or not nm.begins_with("house_"):
			continue
		var mi := n as MeshInstance3D
		var roof := _roof_points(mi)
		if roof.is_empty():
			continue
		if _is_flat(roof):
			_flat_roof(roof)
		else:
			_pitched_roof(roof)
	var mesh := ArrayMesh.new()
	_commit(_metal, mesh, _metal_material())
	_commit(_dish, mesh, _dish_material())
	_commit(_box, mesh, MillKit.material("painted"))
	var node := MeshInstance3D.new()
	node.name = "roof_detail"
	node.mesh = mesh
	node.visibility_range_end = RANGE
	town.add_child(node)
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


# --- Finding the roofs ------------------------------------------------------------

## World-space vertices of the house's roof surfaces.
func _roof_points(mi: MeshInstance3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var xf := mi.global_transform
	for s in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(s)
		if m == null or not (m.resource_name in ROOF_MATS):
			continue
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for p in v:
			out.append(xf * p)
	return out


func _is_flat(pts: PackedVector3Array) -> bool:
	var lo := INF
	var hi := -INF
	for p in pts:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	return hi - lo < 0.8


## The ridge: the two ends of the top line of the roof.
func _ridge(pts: PackedVector3Array) -> Array:
	var top := -INF
	for p in pts:
		top = maxf(top, p.y)
	var line := PackedVector3Array()
	for p in pts:
		if p.y > top - 0.06:
			line.append(p)
	var a := line[0]
	var b := line[0]
	var best := 0.0
	for p in line:
		var d := Vector2(p.x - line[0].x, p.z - line[0].z).length()
		if d > best:
			best = d
			b = p
	best = 0.0
	for p in line:
		var d := Vector2(p.x - b.x, p.z - b.z).length()
		if d > best:
			best = d
			a = p
	return [a, b]


# --- Pitched roofs: aerial and dish -----------------------------------------------------

func _pitched_roof(pts: PackedVector3Array) -> void:
	var ridge := _ridge(pts)
	var a: Vector3 = ridge[0]
	var b: Vector3 = ridge[1]
	if a.distance_to(b) < 1.5:
		return
	var along := (b - a).normalized()
	# a chimney stands at one end of most ridges: take the end with more
	# room, and step 0.9 m in from it
	var end := a if rng.randf() < 0.5 else b
	var inward := along if end == a else -along
	var base := end + inward * rng.randf_range(0.8, 1.4)
	var mast := rng.randf_range(1.8, 2.8)
	var lean := Vector3.ZERO
	if rng.randf() < 0.3:          # bent by the wind
		lean = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.25, 0.7)
	var top := base + Vector3(0, mast, 0) + lean
	WorldSurround.tube(_metal, [base, base + (top - base) * 0.5 + lean * 0.2, top], [0.048, 0.043, 0.036], 6)
	_aerial_head(top, Vector3(along.z, 0, -along.x).rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)), rng.randf() < 0.2)
	# guy wires from a collar part way up, out to the roof
	var collar := base + (top - base) * 0.6
	for k in 3:
		var ang := k * TAU / 3.0 + rng.randf() * 0.5
		var foot := base + Vector3(cos(ang), 0, sin(ang)) * 1.3
		foot.y = _roof_y(pts, foot) + 0.02
		if foot.y < base.y - 2.5:
			continue
		WorldSurround.tube(_metal, [collar, foot], [0.007, 0.007], 3)
	stats["aerials"] += 1
	if rng.randf() < 0.7:
		var dish_at := base + inward * 0.6 + Vector3(0, 0.6, 0)
		WorldSurround.tube(_metal, [base + inward * 0.6, dish_at], [0.03, 0.03], 6)
		_dish_on(dish_at, Vector3(rng.randf_range(-0.4, 0.4), 0, 1).normalized())
		stats["dishes"] += 1


## A Yagi head: a boom along `dir` with crossed elements; `broken` loses some.
func _aerial_head(top: Vector3, dir: Vector3, broken: bool) -> void:
	var length := rng.randf_range(1.3, 2.0)
	var start := top - dir * length * 0.35
	var end := top + dir * length * 0.65
	WorldSurround.tube(_metal, [start, end], [0.03, 0.025], 5)
	var side := dir.cross(Vector3.UP).normalized()
	var n := rng.randi_range(7, 11)
	for i in n:
		if broken and rng.randf() < 0.45:
			continue
		var t := float(i) / (n - 1)
		var c := start.lerp(end, t)
		var half := lerpf(0.55, 0.28, t) * rng.randf_range(0.95, 1.05)
		var droop := Vector3(0, -rng.randf_range(0.0, 0.03), 0)
		if broken and rng.randf() < 0.3:
			droop.y -= rng.randf_range(0.08, 0.2)
		WorldSurround.tube(_metal, [c - side * half + droop, c + side * half + droop], [0.014, 0.014], 3)
	# the reflector at the back: a short upright grid
	WorldSurround.tube(_metal, [start + Vector3(0, -0.25, 0), start + Vector3(0, 0.25, 0)], [0.006, 0.006], 3)


func _dish_on(at: Vector3, facing: Vector3) -> void:
	var r := rng.randf_range(0.32, 0.45)
	var depth := r * 0.28
	var up := Vector3.UP.rotated(facing.cross(Vector3.UP).normalized(), -0.35)   # tipped up at the sky
	var fwd := (facing + Vector3(0, 0.35, 0)).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	up = right.cross(fwd).normalized()
	var rings := 4
	var sides := 14
	var tone := rng.randf_range(0.6, 0.85)
	var col := Color(tone, tone, tone * 0.96)
	var prev: Array = []
	for i in rings + 1:
		var t := float(i) / rings
		var rr := r * t
		var off := fwd * (depth * t * t)
		var ring: Array = []
		for s in sides + 1:
			var a := TAU * s / sides
			ring.append(at + off + (right * cos(a) + up * sin(a)) * rr)
		if i > 0:
			for s in sides:
				_quad(_dish, prev[s], prev[s + 1], ring[s + 1], ring[s], col)
		prev = ring
	# the feed arm and the LNB at its end
	var feed := at + fwd * r * 0.9 - up * r * 0.1
	WorldSurround.tube(_metal, [at - up * r * 0.85 + fwd * depth, feed], [0.008, 0.008], 4)
	_box_at(_dish, feed, Vector3(0.05, 0.05, 0.09), fwd, Color(0.25, 0.25, 0.26))


func _roof_y(pts: PackedVector3Array, at: Vector3) -> float:
	var best := INF
	var y := at.y
	for p in pts:
		var d := Vector2(p.x - at.x, p.z - at.z).length_squared()
		if d < best:
			best = d
			y = p.y
	return y


# --- Flat roofs -----------------------------------------------------------------

func _flat_roof(pts: PackedVector3Array) -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var top := -INF
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
		top = maxf(top, p.y)
	var size := hi - lo
	if size.x < 3.0 or size.y < 3.0:
		return
	stats["flat_roofs"] += 1
	for k in rng.randi_range(1, 3):
		var at := Vector3(rng.randf_range(lo.x + 1.0, hi.x - 1.0), top, rng.randf_range(lo.y + 1.0, hi.y - 1.0))
		var roll := rng.randf()
		if roll < 0.4:
			# a dish on a stand weighted with blocks
			_box_at(_box, at + Vector3(0, 0.08, 0), Vector3(0.9, 0.16, 0.9), Vector3.FORWARD, Color(0.55, 0.55, 0.53))
			WorldSurround.tube(_metal, [at + Vector3(0, 0.16, 0), at + Vector3(0, 0.95, 0)], [0.03, 0.03], 6)
			_dish_on(at + Vector3(0, 0.95, 0), Vector3(rng.randf_range(-0.3, 0.3), 0, 1).normalized())
			stats["dishes"] += 1
		elif roll < 0.75:
			# a vent box with a turned cowl
			var w := rng.randf_range(0.5, 1.0)
			_box_at(_box, at + Vector3(0, 0.3, 0), Vector3(w, 0.6, w * 0.8), Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU), Color(0.6, 0.62, 0.6))
			WorldSurround.tube(_metal, [at + Vector3(0, 0.6, 0), at + Vector3(0, 1.1, 0)], [0.12, 0.12], 8)
		else:
			# a pipe run along the roof
			var dir := Vector3(1, 0, 0) if rng.randf() < 0.5 else Vector3(0, 0, 1)
			var l := rng.randf_range(2.0, 4.0)
			WorldSurround.tube(_metal, [at + Vector3(0, 0.12, 0), at + dir * l + Vector3(0, 0.12, 0)], [0.05, 0.05], 6)


# --- Geometry ---------------------------------------------------------------------

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_color(col)
		st.set_uv(Vector2(v.x + v.z, v.y))
		st.add_vertex(v)
	# the back of the dish, the other way round
	for v: Vector3 in [a, c, b, a, d, c]:
		st.set_color(col * 0.8)
		st.set_uv(Vector2(v.x + v.z, v.y))
		st.add_vertex(v)


func _box_at(st: SurfaceTool, c: Vector3, size: Vector3, fwd: Vector3, col: Color) -> void:
	var f := Vector3(fwd.x, 0, fwd.z).normalized() if Vector2(fwd.x, fwd.z).length() > 0.01 else Vector3.FORWARD
	var r := f.cross(Vector3.UP).normalized()
	var h := size / 2.0
	var corners: Array[Vector3] = []
	for k in 8:
		var sx := -1.0 if k & 1 == 0 else 1.0
		var sy := -1.0 if k & 2 == 0 else 1.0
		var sz := -1.0 if k & 4 == 0 else 1.0
		corners.append(c + r * sx * h.x + Vector3.UP * sy * h.y + f * sz * h.z)
	for q: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		var a: Vector3 = corners[q[0]]
		var b: Vector3 = corners[q[1]]
		var cc: Vector3 = corners[q[2]]
		var d: Vector3 = corners[q[3]]
		for v: Vector3 in [a, b, cc, a, cc, d]:
			st.set_color(col)
			st.set_uv(Vector2(v.x + v.z, v.y))
			st.add_vertex(v)


func _commit(st: SurfaceTool, mesh: ArrayMesh, mat: Material) -> void:
	if st == _box and stats["flat_roofs"] == 0 and stats["dishes"] == 0:
		return
	if st == _dish and stats["dishes"] == 0:
		return
	st.generate_normals()
	st.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


func _metal_material() -> Material:
	var m := StandardMaterial3D.new()
	m.resource_name = "roof_aerial_metal"
	m.albedo_color = Color(0.46, 0.46, 0.45)
	m.metallic = 0.6
	m.roughness = 0.55
	return m


func _dish_material() -> Material:
	var m := StandardMaterial3D.new()
	m.resource_name = "roof_dish"
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.92, 0.9, 0.86)
	m.roughness = 0.7
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
