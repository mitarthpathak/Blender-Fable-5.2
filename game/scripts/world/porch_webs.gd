class_name PorchWebs
extends RefCounted
## Cobwebs and drifted leaves in the sheltered corners of the neighbours'
## houses (WorldPass.build calls attach()): under the porch roofs and the
## eaves, where a ceiling meets a wall, nobody has swept for years.
##
## The corners are found by ray on each house's mesh: points round it at
## chest height that have a ceiling 1.6..3.4 m above the floor, open air to
## one side, and a wall within reach just under the ceiling. Where two walls meet under the ceiling the web spans the
## angle. Dead leaves drift in below, on the floor against the wall.
##
## The player's own house (TownDetail.HOME) is left as it is.

const MAX_PER_HOUSE := 6
const STEP := 0.9

var wp: WorldPass
var rng := RandomNumberGenerator.new()
var _tm: TriangleMesh             # the house being searched, in world space
var stats := {"webs": 0, "leaves": 0, "houses": 0}


static func attach(world_pass: WorldPass) -> Dictionary:
	if world_pass.town == null:
		return {}
	var p := PorchWebs.new()
	p.wp = world_pass
	return p.build()


func build() -> Dictionary:
	var t0 := Time.get_ticks_msec()
	rng.seed = 1313
	for n in wp.town.get_children():
		if n is MeshInstance3D and String(n.name).begins_with("house_"):
			var mi := n as MeshInstance3D
			var box := mi.global_transform * mi.get_aabb()
			var c := Vector2(box.get_center().x, box.get_center().z)
			if TownDetail.HOME.has_point(c):
				continue
			var faces := mi.mesh.get_faces()
			var xf := mi.global_transform
			for i in faces.size():
				faces[i] = xf * faces[i]
			_tm = TriangleMesh.new()
			_tm.create_from_faces(faces)
			if _house(box) > 0:
				stats["houses"] += 1
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


## The first hit from a to b on the house's own mesh (its porch roofs and
## eaves have no collision), as {position, normal}.
func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return _tm.intersect_segment(a, b)


func _house(box: AABB) -> int:
	var found: Array[Vector3] = []
	var x := box.position.x - 1.5
	while x < box.end.x + 1.5:
		var z := box.position.z - 1.5
		while z < box.end.z + 1.5:
			_try(Vector3(x + rng.randf_range(-0.3, 0.3), 0, z + rng.randf_range(-0.3, 0.3)), box, found)
			if found.size() >= MAX_PER_HOUSE:
				return found.size()
			z += STEP
		x += STEP
	return found.size()


func _try(p: Vector3, box: AABB, found: Array[Vector3]) -> void:
	# the floor under it: a porch deck (on the house mesh, below 1.5 m) or
	# the ground at the house's foot (a ray from above would stop on the
	# roof's collision)
	var floor_y := box.position.y + 0.03
	var deck := _ray(Vector3(p.x, floor_y + 1.5, p.z), Vector3(p.x, floor_y - 0.3, p.z))
	if not deck.is_empty():
		if absf((deck["normal"] as Vector3).y) < 0.7:
			return                                  # inside a wall
		floor_y = deck["position"].y
	# a ceiling over it (a roof face: its winding may face up or down), so the
	# point is outside, under a
	# porch roof or the eaves
	var chest := Vector3(p.x, floor_y + 1.3, p.z)
	var up := _ray(chest, chest + Vector3(0, 2.2, 0))
	if up.is_empty() or absf((up["normal"] as Vector3).y) < 0.5:
		return
	# and open sky somewhere beside it: a room has walls all round
	var open := 0
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		if _ray(chest, chest + d * 4.0).is_empty():
			open += 1
	if open == 0:
		return
	var ceil_y: float = up["position"].y
	if ceil_y - floor_y < 1.6 or ceil_y - floor_y > 3.4:
		return
	# walls just under the ceiling
	var probe := Vector3(p.x, ceil_y - 0.12, p.z)
	var walls: Array = []
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var hit := _ray(probe, probe + d * 0.9)
		if not hit.is_empty() and absf((hit["normal"] as Vector3).y) < 0.3:
			walls.append(hit)
	if walls.is_empty():
		return
	for f in found:
		if f.distance_to(probe) < 2.5:
			return
	found.append(probe)
	# the web on the nearest wall, up in the angle with the ceiling; if a
	# second wall meets it, the web reaches into that corner
	walls.sort_custom(func(a, b): return (a["position"] as Vector3).distance_to(probe) < (b["position"] as Vector3).distance_to(probe))
	var w: Dictionary = walls[0]
	var n: Vector3 = (w["normal"] as Vector3)
	n.y = 0.0
	n = n.normalized()
	var at: Vector3 = w["position"]
	var s := rng.randf_range(0.7, 1.15)
	var b := Basis(Vector3.UP, atan2(n.x, n.z))
	var right := b * Vector3.RIGHT
	var web_left := rng.randf() < 0.5
	if walls.size() > 1:
		# the second wall is to the card's left or right
		var other: Vector3 = walls[1]["position"]
		web_left = (other - at).dot(right) < 0.0
		at = at + right * ((other - at).dot(right) - (s * 0.5 if not web_left else -s * 0.5))
	var top := Vector3(at.x, ceil_y - s * 0.5 - 0.01, at.z) + n * 0.015
	PhotoTextures.card(wp, "cobwebs_atlas.png", top, b, Vector2(s, s), 2, 0 if web_left else 1).visibility_range_end = 30.0
	stats["webs"] += 1
	# sometimes a second, smaller one strung lower
	if rng.randf() < 0.35:
		var s2 := s * 0.6
		PhotoTextures.card(wp, "cobwebs_atlas.png", top + right * rng.randf_range(-0.6, 0.6) - Vector3(0, s * 0.4, 0) + n * 0.003, b,
			Vector2(s2, s2), 2, rng.randi_range(0, 1)).visibility_range_end = 25.0
		stats["webs"] += 1
	# leaves drifted against the foot of the wall
	var foot := Vector3(at.x, floor_y, at.z) + n * 0.35
	wp.decal("leaf_litter.png", foot, Vector3.DOWN, rng.randf_range(0.8, 1.4), rng.randf_range(0.5, 0.8), 0.4,
		Color(1, 1, 1, 0.95), right, 30.0)
	stats["leaves"] += 1
