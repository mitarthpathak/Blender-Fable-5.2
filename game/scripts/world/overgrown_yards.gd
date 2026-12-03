class_name OvergrownYards
extends RefCounted
## Nobody has cut anything in the town for a long time (WorldPass.build calls
## attach()): weeds and long grass have come up wherever a mower never
## reached.
##
## - along the foot of every house's walls, thick where the wall meets the
##   lawn;
## - along both sides of the picket and board fences, and round their posts;
## - shrubs gone wild in the corners of the yards.
##
## Only on lawn (the ground under each spot must be ground_lawns or
## ground_beyond), never on paths, paving, the road or the player's own yard
## (TownDetail.HOME). The town's own kit meshes, as MultiMeshes by kind.

const FENCES := ["fence_pickets", "fence_tall", "fence_chainlink"]
const RANGE := 55.0

var wp: WorldPass
var rng := RandomNumberGenerator.new()
var kit := {}           # key -> Array[Mesh]
var _xf := {}           # Mesh -> Array[Transform3D]
var stats := {"foundations": 0, "fence_lines": 0, "shrubs": 0}


static func attach(world_pass: WorldPass) -> Dictionary:
	if world_pass.town == null:
		return {}
	var o := OvergrownYards.new()
	o.wp = world_pass
	return o.build()


func build() -> Dictionary:
	var t0 := Time.get_ticks_msec()
	rng.seed = 7070
	_collect()
	if kit.get("clump", []).is_empty():
		return {}
	for n in wp.town.get_children():
		var nm := String(n.name)
		if n is MeshInstance3D and nm.begins_with("house_"):
			_foundation(n as MeshInstance3D)
	for nm: String in FENCES:
		var f := wp.town.get_node_or_null(nm) as MeshInstance3D
		if f:
			_fence(f)
	_commit()
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


func _collect() -> void:
	var prefixes := {"clump": "town_kit_grass_clump_", "tuft": "town_kit_grass_tuft_", "weed": "town_kit_weed_", "shrub": "town_kit_shrub_"}
	for n in wp.town.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh
		if n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
			mesh = (n as MultiMeshInstance3D).multimesh.mesh
		if mesh == null:
			continue
		for key: String in prefixes:
			if String(mesh.resource_name).begins_with(prefixes[key]):
				if not kit.has(key):
					kit[key] = []
				if not mesh in kit[key] and kit[key].size() < 3:
					kit[key].append(mesh)


## The ground at (x, z) if it is lawn and not in the player's yard, else INF.
func _lawn(x: float, z: float) -> Vector3:
	if TownDetail.HOME.has_point(Vector2(x, z)):
		return Vector3.INF
	var hit := wp._surface(x, z)
	if hit.is_empty() or not (String(hit[0]) in ["ground_lawns", "ground_beyond"]):
		return Vector3.INF
	return Vector3(x, float(hit[1]), z)


func _put(key: String, at: Vector3, scale: float, sink: float) -> void:
	var meshes: Array = kit.get(key, [])
	if meshes.is_empty():
		return
	var mesh: Mesh = meshes[rng.randi_range(0, meshes.size() - 1)]
	if not _xf.has(mesh):
		_xf[mesh] = []
	var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.08, 0.08))
	_xf[mesh].append(Transform3D(b.scaled(Vector3.ONE * scale), at - Vector3(0, sink, 0)))


## Round the foot of a house: its outline from the lowest band of its wall
## vertices, walked every 0.45 m, just outside the wall.
func _foundation(mi: MeshInstance3D) -> void:
	var box := mi.global_transform * mi.get_aabb()
	var lo := Vector2(box.position.x, box.position.z)
	var hi := Vector2(box.end.x, box.end.z)
	# the wall line: step in from the bounding box until the ground under the
	# spot is lawn right next to something solid
	var space := wp.get_world_3d().direct_space_state
	var edges := [[Vector2(lo.x, lo.y), Vector2(hi.x, lo.y), Vector2(0, -1)], [Vector2(hi.x, lo.y), Vector2(hi.x, hi.y), Vector2(1, 0)],
		[Vector2(hi.x, hi.y), Vector2(lo.x, hi.y), Vector2(0, 1)], [Vector2(lo.x, hi.y), Vector2(lo.x, lo.y), Vector2(-1, 0)]]
	for e: Array in edges:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var out: Vector2 = e[2]
		var n := int(a.distance_to(b) / 0.45)
		for i in n:
			var p := a.lerp(b, (i + 0.5) / n)
			# march inward until something solid stands there: the wall
			var wall := INF
			for step in 30:
				var q := p - out * step * 0.25
				var ray := PhysicsRayQueryParameters3D.create(Vector3(q.x, box.position.y + 1.2, q.y) - Vector3(out.x, 0, out.y) * 0.0,
					Vector3(q.x, box.position.y + 1.2, q.y) - Vector3(out.x, 0, out.y) * 0.3)
				if not space.intersect_ray(ray).is_empty():
					wall = step * 0.25
					break
			if wall == INF:
				continue
			var at := p - out * (wall - rng.randf_range(0.05, 0.4))
			var g := _lawn(at.x, at.y)
			if g == Vector3.INF:
				continue
			if rng.randf() < 0.7:
				var s := rng.randf_range(1.0, 1.9)
				_put("clump", g, s, 0.08 * s)
			if rng.randf() < 0.5:
				_put("weed", g + Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)), rng.randf_range(1.0, 1.6), 0.02)
			stats["foundations"] += 1
		# a wild shrub at the corners
		if rng.randf() < 0.6:
			var c := a + out * 0.6
			var g := _lawn(c.x, c.y)
			if g != Vector3.INF:
				_put("shrub", g, rng.randf_range(1.3, 2.2), 0.05)
				stats["shrubs"] += 1


## Along a fence: its bottom vertices, both sides.
func _fence(mi: MeshInstance3D) -> void:
	var xf := mi.global_transform
	var pts: Array[Vector3] = []
	for s in mi.mesh.get_surface_count():
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), 3):
			pts.append(xf * v[i])
	# keep one point per 0.7 m cell near the ground
	var cells := {}
	for p in pts:
		var c := Vector2i(floori(p.x / 0.7), floori(p.z / 0.7))
		if not cells.has(c) or p.y < (cells[c] as Vector3).y:
			cells[c] = p
	for c: Vector2i in cells:
		var p: Vector3 = cells[c]
		if rng.randf() > 0.55:
			continue
		for side in 2:
			var off := Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35))
			var g := _lawn(p.x + off.x, p.z + off.y)
			if g == Vector3.INF:
				continue
			var roll := rng.randf()
			if roll < 0.55:
				var s := rng.randf_range(1.0, 1.8)
				_put("clump", g, s, 0.08 * s)
			elif roll < 0.85:
				_put("tuft", g, rng.randf_range(1.0, 1.5), 0.02)
			else:
				_put("weed", g, rng.randf_range(1.0, 1.5), 0.02)
			stats["fence_lines"] += 1


func _commit() -> void:
	for mesh: Mesh in _xf:
		var list: Array = _xf[mesh]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var node := MultiMeshInstance3D.new()
		node.name = "overgrown_" + String(mesh.resource_name)
		node.multimesh = mm
		node.visibility_range_end = RANGE
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wp.add_child(node)
