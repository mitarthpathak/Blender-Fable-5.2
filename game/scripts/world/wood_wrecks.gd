class_name WoodWrecks
extends RefCounted
## Cars left to rot past the edge of the wood (WorldSurround calls build()):
## copies of the town's own cars, rusted right through (the car paint
## shader's age at full), sunk on flat tyres and tipped on the uneven ground,
## grass grown up round them and a sapling come up through one.
##
## Each wreck shares its car's mesh and materials; only the instance shader
## parameters differ. They have no collision: nobody can reach them.

## [car to copy, where (moved out until WRECK_OUT past the edge walls), yaw]
const WRECKS := [["car_wagon", Vector2(-14.0, 96.0), 1.9], ["car_sedan", Vector2(46.0, 8.0), 0.4],
	["car_west", Vector2(18.0, 115.0), -2.2]]
const WRECK_OUT := 7.0

var s: WorldSurround
var rng := RandomNumberGenerator.new()
var stats := {"wrecks": 0}


func _init(surround: WorldSurround) -> void:
	s = surround
	rng.seed = 6624


func build() -> Dictionary:
	var clump: Mesh
	for mm in s.wp.town.find_children("*", "MultiMeshInstance3D", true, false):
		var mesh := (mm as MultiMeshInstance3D).multimesh.mesh
		if mesh and String(mesh.resource_name).begins_with("town_kit_grass_clump"):
			clump = mesh
			break
	var grass: Array[Transform3D] = []
	for w: Array in WRECKS:
		var car := s.wp.town.get_node_or_null(String(w[0])) as MeshInstance3D
		if car == null:
			continue
		var at := _out(w[1])
		if at == Vector3.INF:
			continue
		var wreck := MeshInstance3D.new()
		wreck.name = "wreck_" + String(w[0])
		wreck.mesh = car.mesh
		for si in car.mesh.get_surface_count():
			var m := car.get_surface_override_material(si)
			if m:
				wreck.set_surface_override_material(si, m)
		# the car's geometry sits where it was parked: bring its footprint's
		# centre to the origin, then down onto the ground here
		var box := car.global_transform * car.get_aabb()
		var foot := Vector3(box.get_center().x, box.position.y, box.get_center().z)
		var tilt := Basis(Vector3.FORWARD, rng.randf_range(-0.08, 0.08)) * Basis(Vector3.RIGHT, rng.randf_range(-0.07, 0.07))
		var turn := tilt * Basis(Vector3.UP, float(w[2]))
		var sink := rng.randf_range(0.12, 0.25)          # flat tyres, settled into the earth
		var cx := car.global_transform
		wreck.transform = Transform3D(turn * cx.basis, turn * (cx.origin - foot) + at - Vector3(0, sink, 0))
		s.add_child(wreck)
		var wb := wreck.global_transform * wreck.get_aabb()
		wreck.set_instance_shader_parameter("ground_y", wb.position.y + sink)
		wreck.set_instance_shader_parameter("seed", rng.randf_range(0.0, 27.0))
		wreck.set_instance_shader_parameter("age", 1.0)
		wreck.visibility_range_end = 120.0
		stats["wrecks"] += 1
		# grass up round the sills and wheels
		for k in 26:
			var a := rng.randf() * TAU
			var r := rng.randf_range(1.0, 3.2)
			var p := s.spot(Vector2(at.x + cos(a) * r, at.z + sin(a) * r))
			if p != Vector3.INF:
				var sc := rng.randf_range(1.2, 2.2)
				grass.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), p - Vector3(0, 0.1 * sc, 0)))
	if clump and not grass.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = clump
		mm.instance_count = grass.size()
		for i in grass.size():
			mm.set_instance_transform(i, grass[i])
		var node := MultiMeshInstance3D.new()
		node.name = "wreck_grass"
		node.multimesh = mm
		node.visibility_range_end = 60.0
		s.add_child(node)
	return stats


## p moved straight out from the play area until it is WRECK_OUT past it.
func _out(p: Vector2) -> Vector3:
	var q := p
	for i in 80:
		if s.play_distance(q) >= WRECK_OUT:
			return s.spot(q)
		var best := q
		var far := s.play_distance(q)
		for a in 8:
			var t := q + Vector2.from_angle(a * TAU / 8.0) * 0.5
			var d := s.play_distance(t)
			if d > far:
				far = d
				best = t
		q = best
	return Vector3.INF
