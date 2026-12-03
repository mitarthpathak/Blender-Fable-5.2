class_name CameraTest
extends StabilityTest
## `-- --world=town --camera-selftest`: the over-the-shoulder camera must never
## end up inside a wall or on the far side of one, the commonest glitch a
## third-person game shows. The player is set down all over the house (both
## floors), the mill's halls and both floors of its wing, walks up against
## the walls in four directions (where the shoulder offset is most likely to
## poke through), and looks round in eight directions, level and down. Each
## time nothing solid may lie across the camera's way out from the head (to
## the shoulder, then back along the arm), and the camera may not sit inside
## anything. A post or a beam merely seen between head and camera is allowed.
## Prints TEST lines and quits.

const YAWS := 8
const PITCHES := [0.0, -0.6]


static func run_camera(town_node: Node3D) -> void:
	var t := CameraTest.new()
	t.name = "CameraTest"
	t.town = town_node
	town_node.add_child(t)
	t._camera_run.call_deferred()


func _camera_run() -> void:
	for i in 120:
		await get_tree().physics_frame
	player = town.get_parent().get("player") as CharacterBody3D
	player.set_first_person(false)
	var F := MillBuild.F
	var W := MillWing
	var house := [Rect2(-1.0, -11.0, 12.0, 11.5)]
	await _cam_sweep("the house, ground floor", house, 2.2, 0.6, 1.5)
	await _cam_sweep("the house, first floor", house, 5.2, 3.6, 1.5, 2.7)
	var halls := [Rect2(MillBuild.A_X.x, MillBuild.A_Z.x, MillBuild.A_X.y - MillBuild.A_X.x, MillBuild.A_Z.y - MillBuild.A_Z.x),
		Rect2(MillBuild.B_X.x, MillBuild.B_Z.x, MillBuild.B_X.y - MillBuild.B_X.x, MillBuild.B_Z.y - MillBuild.B_Z.x),
		Rect2(MillBuild.C_X.x, MillBuild.C_Z.x, MillBuild.C_X.y - MillBuild.C_X.x, MillBuild.C_Z.y - MillBuild.C_Z.x)]
	await _cam_sweep("the mill's halls", halls, F + 2.2, F + 1.2, 4.0)
	var wing := [Rect2(W.X0, W.Z0, W.X1 - W.X0, W.Z1 - W.Z0)]
	await _cam_sweep("the mill's east wing, ground floor", wing, F + 2.2, F + 1.2, 3.0)
	await _cam_sweep("the mill's east wing, upper floor", wing, W.U + 2.0, W.U + 1.0, 3.0, W.U - 0.5)
	print("TEST camera-selftest passed: ", ok)
	get_tree().quit()


func _cam_sweep(label: String, rects: Array, from_y: float, top: float, step: float, bottom := -INF) -> void:
	var looks := 0
	var bad: Array[String] = []
	var where := {}
	for r: Rect2 in rects:
		var x := r.position.x + step * 0.5
		while x < r.end.x:
			var z := r.position.y + step * 0.5
			while z < r.end.y:
				var hit := _floor(x, z, from_y, top)
				var at := Vector3(x, 0, z)
				z += step
				if hit.is_empty() or (hit["position"] as Vector3).y < bottom:
					continue
				at.y = (hit["position"] as Vector3).y + 0.05
				if _inside(at):
					continue
				for wall_dir in 4:
					_put(at)
					player.face(wall_dir * PI / 2.0)
					Input.action_press("move_forward")
					for i in 40:
						await get_tree().physics_frame
					Input.action_release("move_forward")
					for i in 4:
						await get_tree().physics_frame
					var body_yaw := player.rotation.y
					for k in YAWS:
						for pitch: float in PITCHES:
							player.call("look_at_angles", k * TAU / YAWS - body_yaw, pitch)
							for i in 3:
								await get_tree().physics_frame
							await get_tree().process_frame
							looks += 1
							var problem := _camera_problem()
							if problem != "":
								var key := "(%.1f, %.1f) %s" % [player.global_position.x, player.global_position.z, problem]
								if not where.has(problem.get_slice(" ", 0) + str(Vector2i(player.global_position.x, player.global_position.z))):
									where[problem.get_slice(" ", 0) + str(Vector2i(player.global_position.x, player.global_position.z))] = true
									bad.append(key)
			x += step
	for s in bad.slice(0, 12):
		print("TEST   ", s)
	var good := looks > 0 and bad.is_empty()
	ok = ok and good
	print("TEST camera: %s: %d views, %d places the camera went into or past a wall: %s" % [
		label, looks, bad.size(), "PASS" if good else "FAIL"])


## "" if the camera is fine, else what is wrong.
func _camera_problem() -> String:
	var cam: Camera3D = player.get("camera")
	var eye := cam.global_position
	var arm := cam.get_parent() as Node3D          # the spring arm: where it starts, over the shoulder
	var head := (arm.get_parent() as Node3D).global_position
	# the camera's way out from the head: to the shoulder, then back along the
	# arm. Something thin seen between the head and the camera (a newel post,
	# a beam) is only in the view; something across this path means the
	# camera has gone through it.
	for leg in [[head, arm.global_position], [arm.global_position, eye]]:
		var q := PhysicsRayQueryParameters3D.create(leg[0], leg[1])
		q.collision_mask = 1
		q.exclude = [player.get_rid()]
		var hit := _space().intersect_ray(q)
		if not hit.is_empty():
			var c := hit["collider"] as Node
			return "behind %s (%.2f m past it)" % [c.get_parent().name if c and c.get_parent() else "?",
				(hit["position"] as Vector3).distance_to(eye)]
	var s := SphereShape3D.new()
	s.radius = 0.06
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = s
	sq.transform = Transform3D(Basis(), eye)
	sq.collision_mask = 1
	sq.exclude = [player.get_rid()]
	var inside := _space().intersect_shape(sq, 1)
	if not inside.is_empty():
		var c := inside[0]["collider"] as Node
		return "inside %s" % (c.get_parent().name if c and c.get_parent() else "?")
	return ""
