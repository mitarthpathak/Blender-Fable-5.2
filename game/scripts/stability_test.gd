class_name StabilityTest
extends Node
## `-- --world=town --stability-selftest`: a sweep over everywhere the player
## can walk in the town, looking for the glitches a person finds by accident.
## No rendering needed. Prints TEST lines and quits.
##
## - ground: the player is set down every STEP metres over the walkable
##   ground (WorldSurround.PLAY) and must stand on it, not sink through a gap
##   in the collision or hang in the air;
## - walks: from spots spread over the town the player walks a little way in
##   every direction and must never drop through the world or be thrown;
## - props: the physics props settle and stay at rest (nothing jitters,
##   nothing has fallen out);
## - nodes: after all of it the scene holds no more nodes than it began with
##   (nothing is made every frame and left behind).

const STEP := 4.0
const SETTLE := 8               # physics frames a dropped player gets to land

var town: Node3D
var player: CharacterBody3D
var ok := true


static func run(town_node: Node3D) -> void:
	var t := StabilityTest.new()
	t.name = "StabilityTest"
	t.town = town_node
	town_node.add_child(t)
	t._run.call_deferred()


func _run() -> void:
	# the physics props are dropped one a frame after the town is ready: wait
	# until no more come, so they are not counted as a leak
	var count := -1
	var still := 0
	while still < 60:
		await get_tree().physics_frame
		var n := get_tree().get_node_count()
		still = still + 1 if n == count else 0
		count = n
	player = town.get_parent().get("player") as CharacterBody3D
	var nodes_before := get_tree().get_node_count()
	await _ground()
	await _walks()
	await _props()
	# let everything that runs every frame run for ten seconds more
	for i in 600:
		await get_tree().physics_frame
	var nodes_after := get_tree().get_node_count()
	var good := nodes_after <= nodes_before + 5
	ok = ok and good
	print("TEST stability: nodes %d before the sweep, %d after (no more than +5): %s" % [nodes_before, nodes_after, "PASS" if good else "FAIL"])
	print("TEST stability-selftest passed: ", ok)
	get_tree().quit()


func _space() -> PhysicsDirectSpaceState3D:
	return town.get_world_3d().direct_space_state


## The walkable ground under (x, z), or {} if there is none: the first thing
## a ray from above meets, if it is near level and low enough to be ground
## (not a roof).
func _floor(x: float, z: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 4.0, z), Vector3(x, -30.0, z))
	q.collision_mask = 1
	var hit := _space().intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.75 or (hit["position"] as Vector3).y > 1.2:
		return {}
	return hit


func _put(at: Vector3) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func _ground() -> void:
	var tried := 0
	var sank: Array[String] = []
	var hung: Array[String] = []
	for r: Rect2 in WorldSurround.PLAY:
		var x := r.position.x + STEP * 0.5
		while x < r.end.x:
			var z := r.position.y + STEP * 0.5
			while z < r.end.y:
				var hit := _floor(x, z)
				z += STEP
				if hit.is_empty():
					continue
				var y: float = (hit["position"] as Vector3).y
				_put(Vector3(x, y + 0.05, z - STEP))
				for i in SETTLE:
					await get_tree().physics_frame
				tried += 1
				var p := player.global_position
				var name_ := String((hit["collider"] as Node).get_parent().name)
				if p.y < y - 0.4:
					sank.append("(%.1f, %.1f) on %s fell to %.2f" % [x, z - STEP, name_, p.y])
				elif p.y > y + 0.6 and not player.is_on_floor():
					hung.append("(%.1f, %.1f) on %s hangs at %.2f" % [x, z - STEP, name_, p.y])
			x += STEP
	for s in sank.slice(0, 8):
		print("TEST   sank: ", s)
	for s in hung.slice(0, 8):
		print("TEST   hung: ", s)
	var good := sank.is_empty() and hung.is_empty()
	ok = ok and good
	print("TEST stability: player set down on %d spots of ground, %d sank through, %d hung in the air: %s" % [
		tried, sank.size(), hung.size(), "PASS" if good else "FAIL"])


func _walks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var walks := 0
	var bad: Array[String] = []
	for n in 48:
		var r: Rect2 = WorldSurround.PLAY[0] if n < 32 else WorldSurround.PLAY[1 if n < 40 else 2]
		var x := rng.randf_range(r.position.x + 1.0, r.end.x - 1.0)
		var z := rng.randf_range(r.position.y + 1.0, r.end.y - 1.0)
		var hit := _floor(x, z)
		if hit.is_empty():
			continue
		var start: Vector3 = (hit["position"] as Vector3) + Vector3(0, 0.05, 0)
		for k in 4:
			_put(start)
			for i in 4:
				await get_tree().physics_frame
			player.face(k * PI / 2.0 + rng.randf_range(-0.3, 0.3))
			Input.action_press("move_forward")
			var low := start.y
			var jump := 0.0
			var last := player.global_position
			for i in 70:
				await get_tree().physics_frame
				var p := player.global_position
				low = minf(low, p.y)
				jump = maxf(jump, p.distance_to(last))
				last = p
			Input.action_release("move_forward")
			walks += 1
			# walking speed is ~1.6 m/s, 0.03 m a frame: anything over 0.5 m in a
			# frame is the player thrown or teleported
			if low < start.y - 3.5 or jump > 0.5 or is_nan(last.y):
				bad.append("from (%.1f, %.2f, %.1f) facing %d: lowest %.2f, biggest step %.2f m" % [start.x, start.y, start.z, k * 90, low, jump])
	for s in bad.slice(0, 10):
		print("TEST   walk: ", s)
	var good := bad.is_empty()
	ok = ok and good
	print("TEST stability: %d short walks over the town, %d fell or were thrown: %s" % [walks, bad.size(), "PASS" if good else "FAIL"])
	# back home
	_put(Vector3(6.0, 0.1, -2.0))


func _props() -> void:
	var bodies := town.get_tree().root.find_children("*", "RigidBody3D", true, false)
	var lost := 0
	var jitter: Array[String] = []
	for b in bodies:
		var rb := b as RigidBody3D
		if rb.global_position.y < -20.0:
			lost += 1
		elif not rb.sleeping and rb.linear_velocity.length() > 0.15:
			jitter.append("%s at %s moving %.2f m/s" % [rb.name, rb.global_position, rb.linear_velocity.length()])
	for s in jitter.slice(0, 8):
		print("TEST   restless: ", s)
	var good := lost == 0 and jitter.size() <= maxi(bodies.size() / 50, 1)
	ok = ok and good
	print("TEST stability: %d physics bodies, %d fell out, %d still moving: %s" % [bodies.size(), lost, jitter.size(), "PASS" if good else "FAIL"])

