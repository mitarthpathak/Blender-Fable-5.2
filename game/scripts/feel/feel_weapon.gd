class_name FeelWeapon
extends Node3D
## The rifle's shot, as the player feels it (player.gd plays the fire clip):
##
## - the report, with its echo off the houses (assets/feel/audio/gunshot.wav);
## - a muzzle flash: a light for two frames and a bright star at the muzzle;
## - recoil: the view kicks up a little and the camera shakes;
## - a brass casing flung out to the right, bouncing, with its tinkle;
## - where the shot lands (along the middle of the view): a bullet hole, a
##   puff of dust or a spray of sparks, and the sound of the hit.
##
## Holes and casings are kept to the last few dozen.

const RANGE := 150.0
const MAX_HOLES := 40
const MAX_CASINGS := 14

var feel: GameFeel
var last_hit := "nothing"
var _flash_light: OmniLight3D
var _flash_star: MeshInstance3D
var _flash_time := 0.0
var _flash_frames := 0              # drawn for at least this many frames, however slow they are
var _flashes := 0
var _holes: Array[Node] = []
var _casings: Array[Node] = []
var _hole_tex: Texture2D
var _star_mat: StandardMaterial3D
var _dust_mat: ParticleProcessMaterial
var _spark_mat: ParticleProcessMaterial
var _rng := RandomNumberGenerator.new()


func setup(game_feel: GameFeel) -> void:
	feel = game_feel
	_rng.randomize()
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.78, 0.45)
	_flash_light.light_energy = 0.0
	_flash_light.omni_range = 9.0
	_flash_light.shadow_enabled = false
	_flash_light.light_volumetric_fog_energy = 2.0
	add_child(_flash_light)
	_star_mat = StandardMaterial3D.new()
	_star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_star_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_star_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_star_mat.albedo_texture = _star_texture()
	_star_mat.albedo_color = Color(1.0, 0.82, 0.55)
	_star_mat.disable_fog = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.55)
	_flash_star = MeshInstance3D.new()
	_flash_star.mesh = quad
	_flash_star.material_override = _star_mat
	_flash_star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_star.visible = false
	add_child(_flash_star)
	_hole_tex = _hole_texture()
	_dust_mat = _burst_material(Color(0.6, 0.57, 0.52), 1.2, 3.0, Vector3(0, -2.0, 0))
	_spark_mat = _burst_material(Color(1.0, 0.75, 0.35), 4.0, 9.0, Vector3(0, -9.8, 0))


func flash_count() -> int:
	return _flashes


## The muzzle: the far end of the rifle along its own +Z (the way it points).
func _muzzle() -> Transform3D:
	var player := feel.player
	var rig = player.get("rig")
	if rig == null or rig.rifle == null:
		var cam: Camera3D = player.get("camera")
		return cam.global_transform
	var rifle: Node3D = rig.rifle
	var t := rifle.global_transform
	var tip := 0.45
	var body := rifle.find_child("rifle", true, false) as MeshInstance3D
	if body:
		var box := (rifle.global_transform.affine_inverse() * body.global_transform) * body.get_aabb()
		tip = box.end.z
		t.origin = rifle.global_transform * Vector3(box.get_center().x, box.get_center().y + box.size.y * 0.12, tip)
	return t


func fired() -> void:
	var player := feel.player
	var cam: Camera3D = player.get("camera")
	if cam == null:
		return
	var muzzle := _muzzle()
	feel.play_at("gunshot", muzzle.origin, 2.0, _rng.randf_range(0.96, 1.04))
	# the flash
	_flashes += 1
	_flash_time = 0.055
	_flash_frames = 2
	_flash_light.global_position = muzzle.origin
	_flash_light.light_energy = 11.0
	_flash_star.global_position = muzzle.origin + muzzle.basis.z.normalized() * 0.16
	_flash_star.scale = Vector3.ONE * _rng.randf_range(0.7, 1.2)
	_flash_star.rotation.z = _rng.randf() * TAU
	_flash_star.visible = true
	# recoil: the view kicks up, the camera shakes
	var pivot: Node3D = player.get("_pivot")
	if pivot:
		pivot.rotation.x = clampf(pivot.rotation.x + _rng.randf_range(0.012, 0.022), -1.2, 0.9)
		pivot.rotation.y += _rng.randf_range(-0.006, 0.006)
	feel.add_trauma(0.32)
	_eject(muzzle)
	# where it lands: along the middle of the view
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * RANGE)
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		last_hit = "nothing"
		return
	var node := hit["collider"] as Node
	last_hit = String(node.name)
	if node is RigidBody3D:
		# a rifle round hands a light thing a real kick: about 4 N s
		var rb := node as RigidBody3D
		rb.apply_impulse(dir * 4.0, (hit["position"] as Vector3) - rb.global_position)
	var kind := _material_kind(node)
	_impact(hit["position"], hit["normal"], kind)


func _material_kind(node: Node) -> String:
	var name := String(node.name).to_lower() + " " + (String(node.get_parent().name).to_lower() if node.get_parent() else "")
	for pair in [["metal", ["car", "pole", "can", "hydrant", "sign", "barrier_mill", "plate", "iron", "door_col", "lift", "fence_chain"]],
			["wood", ["porch", "fence", "house_", "door", "floor", "wood", "pallet", "board", "stair", "table", "chair", "tree", "bench"]]]:
		for word in pair[1]:
			if name.contains(word):
				return pair[0]
	return "concrete"


func _impact(at: Vector3, normal: Vector3, kind: String) -> void:
	feel.play_at("impact_" + kind, at, -2.0, _rng.randf_range(0.9, 1.1))
	# a hole: a decal pressed into the surface
	var d := Decal.new()
	d.texture_albedo = _hole_tex
	d.size = Vector3(0.09, 0.12, 0.09) * _rng.randf_range(0.8, 1.3)
	var y := normal.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	d.transform = Transform3D(Basis(x, y, z).rotated(y, _rng.randf() * TAU), at)
	d.cull_mask = 1
	add_child(d)
	_holes.append(d)
	if _holes.size() > MAX_HOLES:
		_holes.pop_front().queue_free()
	# dust, or sparks off metal
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.amount = 18 if kind == "metal" else 26
	p.lifetime = 0.5 if kind == "metal" else 1.4
	p.explosiveness = 0.95
	p.process_material = _spark_mat if kind == "metal" else _dust_mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.02, 0.02) if kind == "metal" else Vector2(0.09, 0.09)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	if kind == "metal":
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1, 1, 1, 0.8)
	quad.material = m
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_transform = Transform3D(Basis(x, y, z), at + y * 0.03)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


func _eject(muzzle: Transform3D) -> void:
	var cam: Camera3D = feel.player.get("camera")
	var right := cam.global_transform.basis.x
	var body := RigidBody3D.new()
	body.mass = 0.01
	body.collision_layer = 0
	body.collision_mask = 1
	body.continuous_cd = true
	body.contact_monitor = true
	body.max_contacts_reported = 1
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.006
	cyl.height = 0.045
	shape.shape = cyl
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0055
	cm.bottom_radius = 0.0055
	cm.height = 0.045
	cm.radial_segments = 8
	cm.rings = 1
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.78, 0.58, 0.28)
	brass.metallic = 1.0
	brass.roughness = 0.35
	cm.material = brass
	mesh.mesh = cm
	body.add_child(mesh)
	add_child(body)
	body.global_position = muzzle.origin - muzzle.basis.z.normalized() * 0.32 + right * 0.05
	body.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0.0)
	body.linear_velocity = right * _rng.randf_range(2.2, 3.2) + Vector3.UP * _rng.randf_range(1.6, 2.4) - cam.global_transform.basis.z * 0.3
	body.angular_velocity = Vector3(_rng.randf_range(-20, 20), _rng.randf_range(-20, 20), _rng.randf_range(-20, 20))
	var tinkled := [false]
	body.body_entered.connect(func(_other: Node) -> void:
		if not tinkled[0]:
			tinkled[0] = true
			feel.play_at("casing", body.global_position, -14.0, _rng.randf_range(0.9, 1.15)))
	_casings.append(body)
	if _casings.size() > MAX_CASINGS:
		_casings.pop_front().queue_free()


func _process(delta: float) -> void:
	if _flash_time > 0.0 or _flash_frames > 0:
		_flash_time -= delta
		_flash_frames -= 1
		if _flash_time <= 0.0 and _flash_frames <= 0:
			_flash_time = 0.0
			_flash_light.light_energy = 0.0
			_flash_star.visible = false
		elif _flash_frames < 1:
			_flash_light.light_energy *= 0.6


# --- Textures made here -------------------------------------------------------------------

func _star_texture() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var p := Vector2(x - 31.5, y - 31.5) / 32.0
			var r := p.length()
			var a := atan2(p.y, p.x)
			var spikes := pow(absf(cos(a * 3.0)), 18.0) * (1.0 - r)
			var core := clampf(1.0 - r * 2.2, 0.0, 1.0)
			var v := clampf(core + spikes * 0.9, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, v))
	return ImageTexture.create_from_image(img)


func _hole_texture() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for y in 64:
		for x in 64:
			var p := Vector2(x - 31.5, y - 31.5) / 32.0
			var r := p.length()
			var jag := 0.04 * sin(atan2(p.y, p.x) * 7.0) + rng.randf_range(-0.03, 0.03)
			var hole := 1.0 - smoothstep(0.16 + jag, 0.22 + jag, r)
			var scorch := (1.0 - smoothstep(0.2, 0.8, r)) * 0.55
			var a := clampf(hole + scorch, 0.0, 1.0)
			var c := 0.03 if hole > 0.5 else 0.12
			img.set_pixel(x, y, Color(c, c * 0.95, c * 0.9, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _burst_material(colour: Color, speed_min: float, speed_max: float, gravity: Vector3) -> ParticleProcessMaterial:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 45.0
	pm.initial_velocity_min = speed_min
	pm.initial_velocity_max = speed_max
	pm.gravity = gravity
	pm.damping_min = 1.0
	pm.damping_max = 3.0
	pm.scale_min = 0.5
	pm.scale_max = 1.5
	pm.color = colour
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	return pm
