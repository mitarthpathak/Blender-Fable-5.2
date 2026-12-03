class_name DoorTest
extends Node
## `-- --door-selftest`: every door the player can open is swung through a
## player standing in its way, twice: once standing in its arc while it opens,
## once standing in the doorway while it shuts. Afterwards the player must be
## clear of every wall and piece of furniture, on the floor, not thrown, and
## the door either where it was sent (easing them aside) or stopped against
## them where a wall leaves them nowhere to go. Then, with nobody in the way, every door must swing fully open and
## fully shut. Prints TEST lines and quits.

const HALL := Vector3(0.9, 0.05, -2.6)   # the ground floor hall, out of every door's swing

var main: Node
var player: CharacterBody3D
var ok := true


static func run(main_node: Node) -> void:
	var t := DoorTest.new()
	t.name = "DoorTest"
	t.main = main_node
	main_node.add_child(t)
	t._run.call_deferred()


func _space() -> PhysicsDirectSpaceState3D:
	return main.get_world_3d().direct_space_state


## Bodies that belong to a door leaf (its trimesh collision is its child).
func _door_rids(door: Node3D) -> Array[RID]:
	var out: Array[RID] = []
	for c in door.find_children("*", "CollisionObject3D", true, false):
		out.append((c as CollisionObject3D).get_rid())
	return out


## Whether the player's capsule at `at` overlaps anything solid but the doors.
func _stuck(at: Vector3, doors: Array[RID]) -> String:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.24
	shape.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), at + Vector3(0, 0.9, 0))
	q.collision_mask = 1
	var skip: Array[RID] = [player.get_rid()]
	skip.append_array(doors)
	q.exclude = skip
	var hits := _space().intersect_shape(q, 1)
	if hits.is_empty():
		return ""
	var c := hits[0]["collider"] as Node
	return String(c.get_parent().name if c and c.get_parent() else "?")


func _floor_y(x: float, z: float, near_y: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, near_y + 1.2, z), Vector3(x, near_y - 1.5, z))
	q.collision_mask = 1
	q.exclude = [player.get_rid()]
	var hit := _space().intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.75:
		return NAN
	return (hit["position"] as Vector3).y


func _put(at: Vector3) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Snap a door to an angle at once, with any swing running stopped.
func _set_door(door: Node3D, y: float) -> void:
	var tweens: Dictionary = main.get("_door_tweens")
	if tweens.has(door) and is_instance_valid(tweens[door]):
		(tweens[door] as Tween).kill()
	door.rotation.y = y
	(main.get("_door_open") as Dictionary)[door] = absf(angle_difference(y, float(door.get_meta("closed_y")))) > 0.05


func _run() -> void:
	await _frames(30)
	player = main.get("player") as CharacterBody3D
	var doors: Array = main.get("_doors")
	var all_rids: Array[RID] = []
	for d: Node3D in doors:
		all_rids.append_array(_door_rids(d))
	var tried := 0
	var stopped := 0
	var bad: Array[String] = []
	for d: Node3D in doors:
		var door := d as MeshInstance3D
		var closed := float(door.get_meta("closed_y"))
		var swing := deg_to_rad(float(main.call("_door_swing", door)))
		var was := door.rotation.y
		# the leaf's middle when shut, seen from its hinge
		_set_door(door, closed)
		await _frames(2)
		var hinge := door.global_position
		var shut_mid := door.global_transform * door.get_aabb().get_center()
		var arm := Vector2(shut_mid.x - hinge.x, shut_mid.z - hinge.z)
		var floor := _floor_y(shut_mid.x, shut_mid.z, hinge.y)
		if is_nan(floor):
			floor = _floor_y(hinge.x, hinge.z, hinge.y)
		if is_nan(floor):
			print("TEST   door %s: no floor found by it, skipped" % door.name)
			continue
		# 1. in the arc, half-way round, while it opens
		var mid := arm.rotated(-swing * 0.5)
		var in_arc := Vector3(hinge.x + mid.x, floor + 0.02, hinge.z + mid.y)
		# 2. in the doorway (where the shut leaf stands), while it shuts
		var doorway := Vector3(shut_mid.x, floor + 0.02, shut_mid.z)
		for case in [["opening on a player in its arc", in_arc, closed, closed + swing],
				["shutting on a player in the doorway", doorway, closed + swing, closed]]:
			var label: String = case[0]
			var at: Vector3 = case[1]
			_set_door(door, case[2])
			await _frames(2)
			if _stuck(at, all_rids) != "":
				continue                          # a wall or a cupboard stands there anyway
			_put(at)
			await _frames(10)
			var start := player.global_position
			main.call("toggle_door", door)
			await _frames(75)
			await _frames(20)
			tried += 1
			var end := player.global_position
			var problems: Array[String] = []
			var in_what := _stuck(end, all_rids)
			if in_what != "":
				problems.append("inside %s" % in_what)
			if Vector2(end.x - start.x, end.z - start.z).length() > 1.6:
				problems.append("thrown %.2f m" % Vector2(end.x - start.x, end.z - start.z).length())
			if end.y < start.y - 0.3 or end.y > start.y + 0.6:
				problems.append("y %.2f -> %.2f" % [start.y, end.y])
			if absf(angle_difference(door.rotation.y, float(case[3]))) > 0.05:
				stopped += 1                      # it met the player and stood still: fine
				if absf(angle_difference(door.rotation.y, float(case[2]))) > absf(angle_difference(float(case[3]), float(case[2]))) + 0.05:
					problems.append("door went past where it was sent")
			if not problems.is_empty():
				bad.append("%s %s: %s (stood %s, ended %s, hinge %s, swing %.0f)" % [door.name, label, ", ".join(problems), start, end, hinge, rad_to_deg(swing)])
		_set_door(door, was)
	for line in bad:
		print("TEST   ", line)
	var good := bad.is_empty() and tried > 0
	ok = good
	print("TEST doors: %d doors swung %d times through a player (%d stopped against them), %d went wrong: %s" % [
		doors.size(), tried, stopped, bad.size(), "PASS" if good else "FAIL"])

	# nobody in the way (the player waits in the hall, clear of every leaf):
	# each door opens all the way and shuts all the way
	_put(HALL)
	await _frames(10)
	var stuck: Array[String] = []
	for d: Node3D in doors:
		var closed := float(d.get_meta("closed_y"))
		var open_y := closed + deg_to_rad(float(main.call("_door_swing", d)))
		var was := d.rotation.y
		_set_door(d, closed)
		main.call("toggle_door", d)
		await _frames(70)
		var opened := absf(angle_difference(d.rotation.y, open_y)) < 0.02
		main.call("toggle_door", d)
		await _frames(70)
		var shut := absf(angle_difference(d.rotation.y, closed)) < 0.02
		if not (opened and shut):
			stuck.append("%s (open %s, shut %s)" % [d.name, opened, shut])
		_set_door(d, was)
	var free := stuck.is_empty()
	ok = ok and free
	print("TEST doors: with nobody in the way all %d open and shut fully%s: %s" % [
		doors.size(), (" except " + ", ".join(stuck)) if stuck else "", "PASS" if free else "FAIL"])
	print("TEST door-selftest passed: ", ok)
	await get_tree().create_timer(3.0).timeout     # let the last door sounds end before quitting
	get_tree().quit()
