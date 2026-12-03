class_name PhysicsProps
extends Node3D
## Loose things that obey physics: cones, buckets, crates, cardboard boxes,
## bottles, cans, tyres, planks and empty drums, in the town, the mill yard and
## inside the mill. Each is a RigidBody3D with a real mass and its own
## friction and bounce; they are dropped onto whatever is below them when the
## town loads and settle there.
##
## The player pushes them out of the way, harder at a run (player.gd); a shot
## knocks them about (feel_weapon.gd); they knock into each other and make a
## sound when they hit something hard enough.
##
## They live on collision layer 3 (LAYER): the player and the shot collide with
## them, the camera's spring arm does not, so a can on the floor never jerks
## the view.

const LAYER := 4                       # bit 3
## Below this mass (kg) the player does not stand or climb on a prop: they
## walk through it and kick it aside (player.gd), so a bottle underfoot can
## never lift them up or stop them dead.
const LIGHT := 1.5
## Rolling resistance, which Godot's physics leaves out: without it a can or a
## cone knocked over on the road rolled on for ever. kind: angular damp.
const ROLL_DAMP := {"can": 2.2, "bottle": 2.2, "cone": 2.6, "bucket": 1.8, "drum": 1.4, "tyre": 0.9}
## name: [mass kg, friction, bounce, sound]
const KINDS := {
	"cone": [2.5, 0.7, 0.15, "impact_wood"], "bucket": [1.2, 0.5, 0.25, "impact_metal"],
	"crate": [4.0, 0.8, 0.05, "impact_wood"], "box": [0.8, 0.9, 0.05, "impact_wood"],
	"bottle": [0.45, 0.35, 0.3, "casing"], "can": [0.08, 0.4, 0.35, "casing"],
	"tyre": [9.0, 0.9, 0.35, "impact_wood"], "plank": [3.5, 0.75, 0.1, "impact_wood"],
	"drum": [17.0, 0.6, 0.12, "impact_metal"],
}
## Where they go: kind, x, z, how many, spread (metres). Town ground is about
## -0.5; the mill yard -3.2; inside the mill -2.46 (dropped from below the roofs).
const TOWN := [
	["cone", 3.6, 44.0, 4, 3.0], ["cone", 7.0, 30.0, 2, 1.5], ["can", 2.0, 12.0, 6, 3.0], ["bottle", 12.0, 10.5, 4, 2.5],
	["box", 14.0, 44.0, 5, 2.5], ["crate", 17.0, 50.0, 3, 2.0], ["tyre", 13.0, 36.0, 3, 2.0], ["bucket", 11.0, 38.0, 2, 1.5],
	["plank", 15.0, 34.0, 3, 2.0], ["can", -8.0, 9.5, 4, 3.0], ["bottle", -14.0, 15.5, 3, 2.0], ["box", 20.0, 12.0, 2, 1.0],
	["can", 4.5, 26.0, 5, 2.0], ["bucket", -20.0, 8.0, 1, 0.5], ["cone", -24.0, 14.0, 3, 2.0],
]
const MILL := [
	["crate", 14.0, 127.0, 4, 2.0], ["tyre", -3.0, 129.0, 3, 1.8], ["drum", 17.0, 124.0, 2, 1.5], ["plank", -1.0, 127.0, 3, 1.5],
	["can", 3.0, 133.0, 5, 2.5], ["cone", 6.0, 125.0, 2, 2.0], ["bucket", -6.0, 133.0, 2, 1.0],
]
const MILL_INSIDE := [
	["box", -4.0, 140.5, 4, 2.0], ["can", 9.0, 141.0, 5, 2.0], ["bucket", 12.0, 150.0, 2, 1.5], ["bottle", 4.0, 165.0, 4, 2.0],
	["can", 4.5, 170.0, 6, 3.0], ["box", 33.0, 175.0, 3, 1.5], ["crate", -2.0, 152.0, 2, 1.5], ["bucket", -25.0, 168.0, 2, 1.0],
]

var props: Array[RigidBody3D] = []
var _meshes := {}
var _shapes := {}
var _rng := RandomNumberGenerator.new()
var _feel: Node


static func attach(parent: Node3D) -> PhysicsProps:
	var p := PhysicsProps.new()
	p.name = "PhysicsProps"
	parent.add_child(p)
	return p


func _ready() -> void:
	_rng.seed = 77
	_spawn.call_deferred()


func _spawn() -> void:
	# the town's collision must be in the physics space before props are dropped on it
	for i in 3:
		await get_tree().physics_frame
	var main := get_tree().current_scene
	_feel = main.get_node_or_null("GameFeel") if main else null
	for group in [[TOWN, 2.5], [MILL, 0.5], [MILL_INSIDE, -0.6]]:
		for spec in group[0]:
			for i in spec[3]:
				var x: float = spec[1] + _rng.randf_range(-spec[4], spec[4])
				var z: float = spec[2] + _rng.randf_range(-spec[4], spec[4])
				_drop(spec[0], Vector3(x, group[1], z))
				# one physics step apart: the next ray sees this prop and lands on it, rather
				# than both appearing inside each other and one being pushed through the ground
				await get_tree().physics_frame
	print("physics props: %d" % props.size())
	if "--physics-selftest" in OS.get_cmdline_user_args():
		_self_test()
	elif "--prop-selftest" in OS.get_cmdline_user_args():
		PropTest.run(self)      # the player runs into every prop (scripts/prop_test.gd)


func _drop(kind: String, from: Vector3) -> void:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 8.0)
	q.collision_mask = 1 | LAYER
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var k: Array = KINDS[kind]
	var body := RigidBody3D.new()
	body.name = "%s_%d" % [kind, props.size()]
	body.mass = k[0]
	var pm := PhysicsMaterial.new()
	pm.friction = k[1]
	pm.bounce = k[2]
	body.physics_material_override = pm
	body.collision_layer = LAYER
	body.collision_mask = 1 | LAYER
	body.can_sleep = true
	body.continuous_cd = kind in ["can", "bottle", "plank", "box"]   # thin and light things tunnel through flat ground otherwise
	body.contact_monitor = true
	body.max_contacts_reported = 1
	body.linear_damp = 0.25
	body.angular_damp = ROLL_DAMP.get(kind, 0.6)
	if body.mass < LIGHT:
		body.set_meta("light", true)
		var main := get_tree().current_scene
		var player := main.get("player") as PhysicsBody3D if main else null
		if player:
			player.add_collision_exception_with(body)
	var shape := CollisionShape3D.new()
	shape.shape = _shape(kind)
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(kind)
	mi.visibility_range_end = 60.0
	body.add_child(mi)
	add_child(body)
	var up := Basis(Vector3.UP, _rng.randf() * TAU)
	if kind in ["can", "bottle", "plank"] and _rng.randf() < 0.6:
		up = up * Basis(Vector3.FORWARD, PI / 2.0)          # lying down
	body.global_transform = Transform3D(up, (hit["position"] as Vector3) + Vector3(0, 0.35, 0))
	body.body_entered.connect(_on_hit.bind(body, k[3]))
	body.set_meta("from", hit["position"])
	props.append(body)


var _last_sound := {}


func _on_hit(_other: Node, body: RigidBody3D, sound: String) -> void:
	if _feel == null or not _feel.has_method("play_at"):
		return
	var speed := body.linear_velocity.length()
	var now := Time.get_ticks_msec()
	if speed < 1.0 or now - int(_last_sound.get(body, 0)) < 180:
		return
	_last_sound[body] = now
	_feel.call("play_at", sound, body.global_position, clampf(-28.0 + speed * 5.0, -28.0, -4.0),
		_rng.randf_range(0.85, 1.2) * (1.6 if body.mass < 0.5 else 1.0))


# --- Shapes and meshes ----------------------------------------------------------------------

func _shape(kind: String) -> Shape3D:
	if _shapes.has(kind):
		return _shapes[kind]
	var s: Shape3D
	match kind:
		"cone":
			var c := CylinderShape3D.new(); c.radius = 0.16; c.height = 0.7; s = c
		"bucket":
			var c := CylinderShape3D.new(); c.radius = 0.15; c.height = 0.3; s = c
		"crate":
			var b := BoxShape3D.new(); b.size = Vector3(0.6, 0.4, 0.4); s = b
		"box":
			var b := BoxShape3D.new(); b.size = Vector3(0.45, 0.35, 0.35); s = b
		"bottle":
			var c := CylinderShape3D.new(); c.radius = 0.04; c.height = 0.3; s = c
		"can":
			var c := CylinderShape3D.new(); c.radius = 0.033; c.height = 0.12; s = c
		"tyre":
			var c := CylinderShape3D.new(); c.radius = 0.33; c.height = 0.2; s = c
		"plank":
			var b := BoxShape3D.new(); b.size = Vector3(1.8, 0.07, 0.2); s = b
		"drum":
			var c := CylinderShape3D.new(); c.radius = 0.29; c.height = 0.88; s = c
	_shapes[kind] = s
	return s


## Each mesh is centred on its body (the shapes above are centred too).
func _mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var k := MillKit.new()
	match kind:
		"cone":
			k.box("rubber", Vector3(-0.2, -0.35, -0.2), Vector3(0.2, -0.32, 0.2), Color(0.2, 0.2, 0.2))
			k.lathe("plaster", Vector3(0, -0.32, 0), [Vector2(0.15, 0.0), Vector2(0.1, 0.3), Vector2(0.07, 0.42), Vector2(0.03, 0.66), Vector2(0.0, 0.67)],
				14, Color(1.0, 0.42, 0.1))
			k.lathe("plaster", Vector3(0, -0.32, 0), [Vector2(0.092, 0.33), Vector2(0.078, 0.4)], 14, Color(0.95, 0.95, 0.9))
		"bucket":
			k.lathe("painted", Vector3(0, -0.15, 0), [Vector2(0.0, 0.0), Vector2(0.12, 0.0), Vector2(0.15, 0.3), Vector2(0.14, 0.3), Vector2(0.11, 0.01)],
				16, Color(0.55, 0.57, 0.55))
		"crate":
			for y in [-0.2, 0.17]:
				k.box("wood", Vector3(-0.3, y, -0.2), Vector3(0.3, y + 0.03, 0.2), Color(0.62, 0.52, 0.4))
			for x in [-0.3, -0.04, 0.24]:
				k.box("wood", Vector3(x, -0.17, -0.2), Vector3(x + 0.06, 0.17, 0.2), Color(0.58, 0.48, 0.38))
			for z in [-0.2, 0.17]:
				k.box("wood", Vector3(-0.3, -0.12, z), Vector3(0.3, -0.04, z + 0.03), Color(0.6, 0.5, 0.38))
				k.box("wood", Vector3(-0.3, 0.04, z), Vector3(0.3, 0.12, z + 0.03), Color(0.6, 0.5, 0.38))
		"box":
			k.box("plywood", Vector3(-0.225, -0.175, -0.175), Vector3(0.225, 0.175, 0.175), Color(0.62, 0.5, 0.36))
			k.box("plaster", Vector3(-0.226, 0.12, -0.03), Vector3(0.226, 0.176, 0.03), Color(0.75, 0.7, 0.6))
		"bottle":
			k.lathe("glass_clear", Vector3(0, -0.15, 0), [Vector2(0.0, 0.0), Vector2(0.04, 0.0), Vector2(0.04, 0.18), Vector2(0.015, 0.25),
				Vector2(0.013, 0.3), Vector2(0.0, 0.3)], 10, Color(0.4, 0.55, 0.35, 0.6))
		"can":
			k.cylinder("painted", Vector3(0, -0.06, 0), Vector3(0, 0.12, 0), 0.033, 12, Color(0.6, 0.15, 0.12))
		"tyre":
			k.lathe("rubber", Vector3(0, -0.1, 0), [Vector2(0.2, 0.0), Vector2(0.33, 0.0), Vector2(0.34, 0.1), Vector2(0.33, 0.2), Vector2(0.2, 0.2),
				Vector2(0.18, 0.1), Vector2(0.2, 0.0)], 20, Color(0.18, 0.18, 0.18))
		"plank":
			k.box("wood", Vector3(-0.9, -0.02, -0.1), Vector3(0.9, 0.02, 0.1), Color(0.6, 0.52, 0.42))
		"drum":
			k.cylinder("iron", Vector3(0, -0.44, 0), Vector3(0, 0.88, 0), 0.29, 18, MillProps.RUST)
			for h in [-0.2, 0.2]:
				k.cylinder("painted", Vector3(0, h, 0), Vector3(0, 0.03, 0), 0.3, 18, Color(0.25, 0.32, 0.3))
	var mesh := k.to_mesh()
	_meshes[kind] = mesh
	return mesh


# --- Check ---------------------------------------------------------------------------------------

## `-- --world=town --physics-selftest`: props settle and stay in the world, a
## walk into a can sends it off, a shot moves a crate. Prints TEST lines, quits.
func _self_test() -> void:
	for i in 240:
		await get_tree().physics_frame
	var lost := 0
	var resting := 0
	for b in props:
		if b.global_position.y < -10.0:
			lost += 1
			print("TEST   lost %s, dropped at %s" % [b.name, b.get_meta("from")])
		if b.sleeping or b.linear_velocity.length() < 0.05:
			resting += 1
	var ok := lost == 0 and resting > props.size() * 0.9
	print("TEST physics: %d props, %d fell through the world, %d at rest after 4 s: %s" % [props.size(), lost, resting, "PASS" if ok else "FAIL"])
	var main := get_tree().current_scene
	var player := main.get("player") as CharacterBody3D
	# a can on the road, and the player walks into it
	_drop("can", Vector3(-6.0, 2.5, 16.0))
	var can: RigidBody3D = props[-1]
	for i in 40:
		await get_tree().physics_frame
	var can_at := can.global_position
	player.global_position = Vector3(-6.0, -0.5, 13.5)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	player.face(PI)
	Input.action_press("move_forward")
	for i in 120:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	var kicked := can.global_position.distance_to(can_at)
	var good := kicked > 0.3
	ok = ok and good
	print("TEST physics: walked into a can, it went %.2f m (want > 0.3): %s" % [kicked, "PASS" if good else "FAIL"])
	# a crate, and a shot at it
	_drop("box", Vector3(-6.0, 2.5, 20.0))
	var crate: RigidBody3D = props[-1]
	for i in 60:
		await get_tree().physics_frame
	var crate_at := crate.global_position
	crate.apply_impulse(Vector3(0, 0, 1) * 4.0, Vector3(0, 0.1, -0.2))
	for i in 60:
		await get_tree().physics_frame
	var shoved := crate.global_position.distance_to(crate_at)
	good = shoved > 0.1
	ok = ok and good
	print("TEST physics: a shot's impulse moved a cardboard box %.2f m: %s" % [shoved, "PASS" if good else "FAIL"])
	print("TEST physics-selftest passed: ", ok)
	get_tree().quit()
