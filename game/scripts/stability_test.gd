class_name StabilityTest
extends Node
## `-- --world=town --stability-selftest`: a sweep over everywhere the player
## can walk in the town, looking for the glitches a person finds by accident.
## No rendering needed. Prints TEST lines and quits.
##
## - ground: the player is set down all over the walkable ground (the town,
##   its roads and the mill yard), both floors of the house, the mill's halls
##   and both floors of its east wing, and must stand there, not sink through
##   a gap in the collision or hang in the air;
## - walks: from spots spread over the town the player walks a little way in
##   every direction and must never drop through the world or be thrown;
## - props: the physics props settle and stay at rest (nothing jitters,
##   nothing has fallen out);
## - planted: grass, weeds, shrubs, fungus and trees stand on the ground,
##   not floating over it or buried in it;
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
	_floating()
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


## The walkable floor under (x, z), or {} if there is none: the first thing
## a ray down from `from_y` meets, if it is near level and no higher than
## `top` (not a roof, a counter or a machine top).
func _floor(x: float, z: float, from_y := 4.0, top := 1.2) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, from_y - 34.0, z))
	q.collision_mask = 1
	var hit := _space().intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.75 or (hit["position"] as Vector3).y > top:
		return {}
	return hit


## Whether a person standing with their feet at `at` would be inside
## something solid (a capsule the player's size, held clear of the floor).
func _inside(at: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.25
	shape.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), at + Vector3(0, 0.95, 0))
	q.collision_mask = 1
	q.exclude = [player.get_rid()]
	return not _space().intersect_shape(q, 1).is_empty()


func _put(at: Vector3) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func _ground() -> void:
	var F := MillBuild.F
	var W := MillWing
	await _sweep("the town, its roads and the mill yard", WorldSurround.PLAY, 4.0, 1.2, STEP)
	# the player's house: both floors (ground 0.0, first floor 3.06)
	var house := [Rect2(-1.0, -11.0, 12.0, 11.5)]
	await _sweep("the house, ground floor", house, 2.2, 0.6, 1.0)
	await _sweep("the house, first floor", house, 5.2, 3.6, 1.0, 2.7)
	# the mill: the bay, the spinning block, the weaving shed, both floors of the wing
	var halls := [Rect2(MillBuild.A_X.x, MillBuild.A_Z.x, MillBuild.A_X.y - MillBuild.A_X.x, MillBuild.A_Z.y - MillBuild.A_Z.x),
		Rect2(MillBuild.B_X.x, MillBuild.B_Z.x, MillBuild.B_X.y - MillBuild.B_X.x, MillBuild.B_Z.y - MillBuild.B_Z.x),
		Rect2(MillBuild.C_X.x, MillBuild.C_Z.x, MillBuild.C_X.y - MillBuild.C_X.x, MillBuild.C_Z.y - MillBuild.C_Z.x)]
	await _sweep("the mill's halls", halls, F + 2.2, F + 1.2, 2.0)
	var wing := [Rect2(W.X0, W.Z0, W.X1 - W.X0, W.Z1 - W.Z0)]
	await _sweep("the mill's east wing, ground floor", wing, F + 2.2, F + 1.2, 1.5)
	await _sweep("the mill's east wing, upper floor", wing, W.U + 2.0, W.U + 1.0, 1.5, W.U - 0.5)


## Set the player down every `step` metres over `rects` on whatever floor a
## ray from `from_y` finds (no higher than `top`, no lower than `bottom`).
func _sweep(label: String, rects: Array, from_y: float, top: float, step: float, bottom := -INF) -> void:
	var tried := 0
	var sank: Array[String] = []
	var hung: Array[String] = []
	for r: Rect2 in rects:
		var x := r.position.x + step * 0.5
		while x < r.end.x:
			var z := r.position.y + step * 0.5
			while z < r.end.y:
				var hit := _floor(x, z, from_y, top)
				var at := Vector2(x, z)
				z += step
				if hit.is_empty() or (hit["position"] as Vector3).y < bottom:
					continue
				var y: float = (hit["position"] as Vector3).y
				if _inside(Vector3(at.x, y + 0.05, at.y)):
					continue                         # under the stairs, in a cupboard: nowhere a person can stand
				_put(Vector3(at.x, y + 0.05, at.y))
				for i in SETTLE:
					await get_tree().physics_frame
				tried += 1
				var p := player.global_position
				var name_ := String((hit["collider"] as Node).get_parent().name)
				if p.y < y - 0.4:
					sank.append("(%.1f, %.1f) on %s fell to %.2f" % [at.x, at.y, name_, p.y])
				elif p.y > y + 0.6 and not player.is_on_floor():
					hung.append("(%.1f, %.1f) on %s hangs at %.2f" % [at.x, at.y, name_, p.y])
			x += step
	for s in sank.slice(0, 8):
		print("TEST   sank: ", s)
	for s in hung.slice(0, 8):
		print("TEST   hung: ", s)
	var good := tried > 0 and sank.is_empty() and hung.is_empty()
	ok = ok and good
	print("TEST stability: %s: set down on %d spots, %d sank through, %d hung in the air: %s" % [
		label, tried, sank.size(), hung.size(), "PASS" if good else "FAIL"])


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


## Things planted on the ground (grass, weeds, shrubs, fungus, stones,
## trees) must stand on it: none floating above it or buried under it. Each
## MultiMesh of them is sampled; its instances' feet are checked against the
## ground (the collision in the town, WorldSurround's terrain in the wood).
func _floating() -> void:
	var surround: WorldSurround
	for n in town.find_children("*", "Node3D", true, false):
		if n is WorldSurround:
			surround = n
			break
	var checked := 0
	var bad := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for n in town.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		var nm := String(mmi.name).to_lower()
		var mm := mmi.multimesh
		if mm == null or mm.instance_count == 0 or not mmi.is_visible_in_tree():
			continue
		if not _planted(nm, mm):
			continue
		var xf := mmi.global_transform
		var picks := mini(mm.instance_count, 60)
		for i in picks:
			var k := rng.randi_range(0, mm.instance_count - 1)
			var foot := xf * mm.get_instance_transform(k).origin
			var g := _ground_at(foot, surround)
			if is_nan(g):
				continue
			checked += 1
			var gap := foot.y - g
			if gap > 0.3 or gap < -0.6:
				var key := "%s [%s] under %s" % [mmi.name, mm.mesh.resource_name if mm.mesh else "", mmi.get_parent().name]
				if not bad.has(key):
					bad[key] = []
				bad[key].append("(%.1f, %.2f, %.1f) %+.2f m" % [foot.x, foot.y, foot.z, gap])
	var total := 0
	for key: String in bad:
		total += bad[key].size()
		print("TEST   off the ground: %s x%d, e.g. %s" % [key, bad[key].size(), bad[key][0]])
	var good := total <= checked / 100
	ok = ok and good
	print("TEST stability: %d planted things checked against the ground, %d floating or buried: %s" % [checked, total, "PASS" if good else "FAIL"])


## Whether a MultiMesh holds things that grow or lie on the ground.
func _planted(nm: String, mm: MultiMesh) -> bool:
	var mesh := String(mm.mesh.resource_name).to_lower() if mm.mesh else ""
	for w in ["grass", "weed", "shrub", "tuft", "clump", "mushroom", "stump", "tree", "overgrown"]:
		if w in nm or w in mesh:
			return true
	return false


## The ground under `p`: in the town (where the player walks) its collision;
## in the wood, the terrain WorldSurround drew (its collision is coarser).
func _ground_at(p: Vector3, surround: WorldSurround) -> float:
	var flat := Vector2(p.x, p.z)
	if surround and surround.play_distance(flat) > 0.5:
		var s := surround.spot(flat)
		return s.y if s != Vector3.INF else NAN
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p - Vector3(0, 3.0, 0))
	q.collision_mask = 1
	var hit := _space().intersect_ray(q)
	if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.6:
		return (hit["position"] as Vector3).y
	return NAN
