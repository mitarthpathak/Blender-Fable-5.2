class_name PropTest
extends Node
## `-- --prop-selftest`: the player runs into every loose prop in the game
## (scripts/world/physics_props.gd), one after another, from whichever side
## has room. Each prop must stay in the world: not sunk through the floor,
## not shoved through a wall to the far side, and at rest again five
## seconds later. The player must not be lifted onto it
## or stopped dead by it. Prints TEST lines and quits.

var props_node: PhysicsProps
var player: CharacterBody3D
var ok := true


static func run(props: PhysicsProps) -> void:
	var t := PropTest.new()
	t.name = "PropTest"
	t.props_node = props
	props.add_child(t)
	t._run.call_deferred()


func _space() -> PhysicsDirectSpaceState3D:
	return props_node.get_world_3d().direct_space_state


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _clear_capsule(at: Vector3, skip: Array[RID]) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), at + Vector3(0, 0.95, 0))
	q.collision_mask = 1 | PhysicsProps.LAYER
	q.exclude = skip
	return _space().intersect_shape(q, 1).is_empty()


## Something solid (mask 1) between two points, or {}.
func _wall_between(a: Vector3, b: Vector3, skip: Array[RID]) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.collision_mask = 1
	q.exclude = skip
	return _space().intersect_ray(q)


## Whether the prop's step this frame (from `last` to where it is now) went
## through a wall: a near-vertical face between the two centres. Picket
## fences have gaps a can rolls through.
func _crossed(last: Vector3, body: RigidBody3D) -> String:
	var now := body.global_position
	if last.distance_to(now) < 0.005:
		return ""
	var hit := _wall_between(last, now, [body.get_rid()])
	if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.4:
		return ""
	var c := hit["collider"] as Node
	var what := String(c.get_parent().name if c and c.get_parent() else "a wall")
	return "" if "picket" in what else "%s at %s" % [what, (hit["position"] as Vector3).snapped(Vector3.ONE * 0.01)]


func _floor_y(x: float, z: float, near_y: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, near_y + 0.8, z), Vector3(x, near_y - 1.2, z))
	q.collision_mask = 1
	var hit := _space().intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.8:
		return NAN
	return (hit["position"] as Vector3).y


func _run() -> void:
	await _frames(240)                  # all dropped and settled
	player = get_tree().current_scene.get("player") as CharacterBody3D
	var bodies: Array[RigidBody3D] = props_node.props.duplicate()
	var tried := 0
	var bad: Array[String] = []
	var skipped := 0
	for body in bodies:
		var at := body.global_position
		var floor_at := _floor_y(at.x, at.z, at.y)
		if is_nan(floor_at):
			skipped += 1
			continue
		# a side with room for a run-up, in sight of the prop
		var start := Vector3.INF
		for k in 8:
			var d := Vector3(sin(k * TAU / 8.0), 0.0, cos(k * TAU / 8.0))
			var p := at + d * 1.6
			var fy := _floor_y(p.x, p.z, floor_at)
			if is_nan(fy) or absf(fy - floor_at) > 0.25:
				continue
			p.y = fy + 0.02
			if not _clear_capsule(p, [player.get_rid()]):
				continue
			if not _wall_between(p + Vector3(0, 0.4, 0), at + Vector3(0, 0.15, 0), [player.get_rid()]).is_empty():
				continue
			start = p
			break
		if start == Vector3.INF:
			skipped += 1
			continue
		tried += 1
		player.global_position = start
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
		var dir := (at - start) * Vector3(1, 0, 1)
		player.face(atan2(-dir.x, -dir.z))
		await _frames(4)
		var from := body.global_position
		Input.action_press("run")
		Input.action_press("move_forward")
		var top := player.global_position.y
		var crossed := ""
		var last := body.global_position
		for i in 50:
			await get_tree().physics_frame
			top = maxf(top, player.global_position.y)
			if crossed == "":
				crossed = _crossed(last, body)
			last = body.global_position
		Input.action_release("move_forward")
		Input.action_release("run")
		var ran := Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
		player.global_position = start + Vector3(0, 0, 0)          # step back out of its way
		player.reset_physics_interpolation()
		for i in 300:
			await get_tree().physics_frame
			if crossed == "":
				crossed = _crossed(last, body)
			last = body.global_position
		var to := body.global_position
		var problems: Array[String] = []
		# sunk: no floor a little below where it ended (a prop kicked off a
		# bench or a machine top is fine; one in the ground is not)
		var under := PhysicsRayQueryParameters3D.create(to + Vector3(0, 0.4, 0), to - Vector3(0, 1.5, 0))
		under.collision_mask = 1
		var floor_hit := _space().intersect_ray(under)
		if floor_hit.is_empty() or to.y < (floor_hit["position"] as Vector3).y - 0.3:
			problems.append("sank to y %.2f" % to.y)
		if crossed != "":
			problems.append("went through %s" % crossed)
		if not (body.sleeping or body.linear_velocity.length() < 0.15):
			problems.append("still moving %.2f m/s" % body.linear_velocity.length())
		if top > start.y + 0.75:
			problems.append("lifted the player %.2f m" % (top - start.y))
		if ran < 0.4 and body.has_meta("light"):
			problems.append("player stopped dead (%.2f m)" % ran)
		if not problems.is_empty():
			bad.append("%s at (%.1f, %.1f, %.1f): %s" % [body.name, from.x, from.y, from.z, ", ".join(problems)])
	for line in bad.slice(0, 20):
		print("TEST   ", line)
	var good := bad.is_empty() and tried > bodies.size() / 2
	ok = good
	print("TEST props: ran into %d of %d props (%d with no room around them), %d went wrong: %s" % [
		tried, bodies.size(), skipped, bad.size(), "PASS" if good else "FAIL"])
	print("TEST prop-selftest passed: ", ok)
	await get_tree().create_timer(4.0).timeout      # let the last knocks' sounds end
	get_tree().quit()
