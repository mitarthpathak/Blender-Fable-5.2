extends Node3D
## Loads the house exported from Blender and makes it walkable: collision,
## lighting, a night environment, doors, a player and a quality setting.
##
## Everything is set up in code from the imported scene, so re-exporting
## house.glb from Blender needs no hand edits here.

## The house model plus its LightmapGI node and reflection probes.
const WORLD_SCENE := "res://world.tscn"
## The house in its town (scripts/town.gd). Chosen with `-- --world=town`, or
## by the "town" feature tag that the Halden Ridge export presets set
## (scripts/build_flavor.gd).
const TOWN_SCENE := "res://world_town.tscn"

## Meshes that should not block the player: flat decals, soft furnishings,
## wires and small loose things. The stair steps are left out because the
## ramp collider stands in for them.
const NO_COLLISION_PREFIXES := [
	"decals_", "electrics_", "curtain_", "coat_", "mail_", "clutter_", "fog_", "plant_",
	"rug_", "runner_", "doormat_", "lamp_broken", "stairs_balustrade", "shade_", "gutters",
]
const NO_COLLISION_NAMES := ["stairs"]

## How far each door swings, in degrees about its hinge, if the model does
## not say. Blender's Z rotation is Godot's Y.
const DOOR_SWING_DEFAULT := {"door_front": -95.0}
## The way out of the house: the glazed front door and the screen door before it
## stand open for good, and are not doors the player can shut (degrees).
const ALWAYS_OPEN := {"door_front": -95.0, "door_screen": -105.0}

const TV_COLOR := Color(0.55, 0.70, 1.0)
## Night fog: a dark, slightly blue grey. Used for the sky, the distance fog and the haze.
const FOG_COLOR := Color(0.035, 0.045, 0.060)
## The television's glow, where the Blender scene had an area light.
const TV_POSITION := Vector3(6.75, 0.78, -0.92)

var house: Node3D
var player: CharacterBody3D
var world_env: WorldEnvironment
var moon: DirectionalLight3D
var quality := "high"
## Edge smoothing: "taa" (temporal; also calms twigs, wires and glints) or "smaa" (cheaper,
## edges only). High always uses TAA. Settings [graphics] edges, or -- --aa=smaa.
var edges := "taa"

var _doors: Array[Node3D] = []
var _door_open := {}
var _door_tweens := {}
var _fps: Label
var _flicker_lights: Array[Light3D] = []
var _flicker_base := {}
var _lamp_lights: Array[OmniLight3D] = []
var _noise := FastNoiseLite.new()
var _time := 0.0
var _hud: Label
var _prompt: Label


## Under any self-test every engine and script error is counted from the
## first frame, and the count is printed as a TEST line when the game quits.
var _catcher: ErrorCatcher


func _enter_tree() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.ends_with("selftest"):
			_catcher = ErrorCatcher.new()
			OS.add_logger(_catcher)
			break


func _exit_tree() -> void:
	if _catcher == null:
		return
	var errs := _catcher.taken()
	OS.remove_logger(_catcher)
	_catcher = null
	for e in errs.slice(0, 10):
		print("TEST   error: ", e)
	print("TEST no engine or script errors from start to quit (%d): %s" % [errs.size(), "PASS" if errs.is_empty() else "FAIL"])


func _ready() -> void:
	_setup_input()
	var started := Time.get_ticks_msec()
	var world: Node3D = (load(_world_scene()) as PackedScene).instantiate()
	add_child(world)
	house = world.get_node("House")
	PhotoTextures.apply_house(house)        # wallpapers, floors, tiles, roof (scripts/world/photo_textures.gd)
	HouseDetail.build(house)                # the small things left about the rooms (scripts/world/house_detail.gd)
	var stats := _setup_collision()
	_setup_lights()
	_setup_environment()
	_setup_hud()
	_spawn_player()
	_load_quality()
	LightingPresets.attach(self)    # time-of-day presets and brightness (F2, F4)
	GameFeel.attach(self)           # title, pause menu, sound, camera feel, HUD (scripts/feel/)
	print("house ready in %d ms: %d collision bodies, %d doors, %d lights" % [
		Time.get_ticks_msec() - started, stats, _doors.size(), _lamp_lights.size() + 2])

	var args := OS.get_cmdline_user_args()
	if "--shots" in args:
		await _take_screenshots(args)
	elif "--door-selftest" in args:
		DoorTest.run(self)          # swing every door through the player (scripts/door_test.gd)
	elif "--selftest" in args:
		await _self_test()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _world_scene() -> String:
	var world_name := BuildFlavor.world()      # the export preset's feature tags
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--world="):
			world_name = arg.get_slice("=", 1)
	return TOWN_SCENE if world_name == "town" else WORLD_SCENE


# --- Input ------------------------------------------------------------------

func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "run": [KEY_SHIFT], "interact": [KEY_E], "toggle_quality": [KEY_F1], "toggle_fps": [KEY_F3], "flashlight": [KEY_F],
		"toggle_view": [KEY_V],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in keys[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		# E is also "up" for the free camera (F6): it must not swing a door
		# by the player standing somewhere else. Nor with the World menu open.
		if not _player_in_control():
			return
		var door := _nearest_door()
		if door:
			toggle_door(door)
	elif event.is_action_pressed("toggle_fps"):
		_fps.visible = not _fps.visible
	elif event.is_action_pressed("toggle_quality"):
		set_quality("low" if quality == "high" else "high")
		_save_quality()


# --- Collision ---------------------------------------------------------------

func _all_nodes(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		out.append(node)
		for child in node.get_children():
			stack.append(child)
	return out


func _wants_collision(node_name: String) -> bool:
	if node_name in NO_COLLISION_NAMES:
		return false
	for prefix in NO_COLLISION_PREFIXES:
		if node_name.begins_with(prefix):
			return false
	return true


func _is_door(node_name: String) -> bool:
	return (node_name.begins_with("door_") or node_name.ends_with("_door")) and not node_name.begins_with("frame_")


## Trimesh collision for the shell and the furniture. The stair ramp arrives
## from the importer already a StaticBody3D, made from the "-convcolonly" name.
func _setup_collision() -> int:
	var made := 0
	for node in _all_nodes(house):
		if node is MeshInstance3D:
			var mesh_node := node as MeshInstance3D
			if ALWAYS_OPEN.has(String(mesh_node.name)):
				mesh_node.rotation.y = deg_to_rad(ALWAYS_OPEN[String(mesh_node.name)])
			elif _is_door(mesh_node.name):
				_doors.append(mesh_node)
				# Every door is modelled shut at zero turn; some are left ajar.
				mesh_node.set_meta("closed_y", 0.0)
				_door_open[mesh_node] = absf(mesh_node.rotation.y) > 0.05
			var n := String(mesh_node.name)
			# Godot shadows a blended surface as if it were solid, so glass, decals and
			# the translucent lampshades cast none. Everything else shadows normally:
			# the shell is closed, and each lamp's base is separate from its shade.
			if n.begins_with("glass_") or n.begins_with("decals_") or n.begins_with("shade_"):
				mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if _wants_collision(mesh_node.name) and mesh_node.mesh:
				mesh_node.create_trimesh_collision()
				made += 1
		elif node is StaticBody3D:
			made += 1
	return made


# --- Doors -------------------------------------------------------------------

func _door_swing(door: Node3D) -> float:
	var extras: Variant = door.get_meta("extras", {})
	if extras is Dictionary and extras.has("opens_degrees"):
		return float(extras["opens_degrees"])
	return DOOR_SWING_DEFAULT.get(String(door.name), 90.0)


func _nearest_door() -> Node3D:
	if not player:
		return null
	var best: Node3D = null
	var best_distance := 1.9
	for door in _doors:
		# Measure to the middle of the leaf, not the hinge.
		var centre := door.global_transform * (door as MeshInstance3D).get_aabb().get_center()
		var distance := Vector2(centre.x - player.global_position.x, centre.z - player.global_position.z).length()
		if distance < best_distance and absf(centre.y - (player.global_position.y + 1.0)) < 1.6:
			best_distance = distance
			best = door
	return best


func toggle_door(door: Node3D) -> void:
	# One press always changes the state the player can see. A door counts as
	# open if it stands away from its frame at all, so an ajar door closes.
	var closed: float = door.get_meta("closed_y")
	var is_open := absf(angle_difference(door.rotation.y, closed)) > 0.05
	var target := closed if is_open else closed + deg_to_rad(_door_swing(door))
	_door_open[door] = not is_open
	if _door_tweens.has(door) and is_instance_valid(_door_tweens[door]):
		(_door_tweens[door] as Tween).kill()
	# in physics steps, so the door is drawn smoothly in between (physics interpolation)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT) \
		.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(_swing_door.bind(door), door.rotation.y, target, 0.9)
	_door_tweens[door] = tween


## One step of a door's swing. A door is a static body turned by hand, so it
## would sweep straight through the player and the physics would shove them
## out wherever there was room, into a wall as easily as back into the room.
## Instead the door eases the player along in front of it, as a real door
## does, and stops against them only if they have nowhere to go (a wall
## behind them).
func _swing_door(angle: float, door: Node3D) -> void:
	var before := door.rotation.y
	var touching := _door_touches_player(door)
	_turn_door(door, angle)
	if touching or not _door_touches_player(door):
		return
	# away from the nearest point of the leaf a step further on than it will
	# stand, by as much as the leaf would reach into the player
	var hinge := Vector2(door.global_position.x, door.global_position.z)
	var mid3 := door.global_transform * (door as MeshInstance3D).get_aabb().get_center()
	var arm := (Vector2(mid3.x, mid3.z) - hinge).rotated(before - angle) * 2.0
	var p := Vector2(player.global_position.x, player.global_position.z)
	var nearest := hinge + arm * clampf((p - hinge).dot(arm) / arm.length_squared(), 0.0, 1.0)
	var away := p - nearest
	if away.length() < 0.001:
		away = Vector2(-arm.y, arm.x)
	var reach := 0.28 + 0.06 - away.length() + 0.02
	_turn_door(door, before)
	var push := Vector3(away.x, 0.0, away.y).normalized() * maxf(reach, 0.02)
	var hit := player.move_and_collide(push)
	if hit:                                      # slide along whatever it met
		player.move_and_collide(hit.get_remainder().slide(hit.get_normal()))
	_turn_door(door, angle)
	if _door_touches_player(door):
		_turn_door(door, before)
		if _door_tweens.has(door) and is_instance_valid(_door_tweens[door]):
			(_door_tweens[door] as Tween).kill()


## Turns a door and moves its collision with it at once (the engine would
## only pass the new place to the physics later in the frame).
func _turn_door(door: Node3D, angle: float) -> void:
	door.rotation.y = angle
	for c in door.get_children():
		if c is CollisionObject3D:
			(c as Node3D).force_update_transform()


func _door_touches_player(door: Node3D) -> bool:
	if not player:
		return false
	if not door.has_meta("bodies"):
		var rids: Array[RID] = []
		for c in door.find_children("*", "CollisionObject3D", true, false):
			rids.append((c as CollisionObject3D).get_rid())
		door.set_meta("bodies", rids)
	var bodies: Array = door.get_meta("bodies")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.75
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsule
	q.transform = Transform3D(Basis(), player.global_position + Vector3(0, 0.875, 0))
	q.collision_mask = 1
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 16):
		if hit["rid"] in bodies:
			return true
	return false


# --- Lighting ----------------------------------------------------------------

func _setup_lights() -> void:
	# The world scene has already configured its lights (scripts/house_lights.gd).
	var found := HouseLights.apply(house)
	moon = found["moon"]
	for lamp in found["lamps"]:
		_lamp_lights.append(lamp)
		if String(lamp.name).contains("flicker"):
			_add_flicker(lamp)

	var tv := OmniLight3D.new()
	tv.name = "light_tv_flicker"
	tv.position = TV_POSITION
	tv.light_color = TV_COLOR
	tv.light_energy = 1.6
	tv.omni_range = 4.0
	tv.omni_attenuation = 1.4
	tv.shadow_enabled = true
	tv.light_volumetric_fog_energy = 0.4
	add_child(tv)
	_add_flicker(tv)
	_noise.frequency = 1.0


func _add_flicker(light: Light3D) -> void:
	_flicker_lights.append(light)
	_flicker_base[light] = light.light_energy


func _process(delta: float) -> void:
	_time += delta
	for i in _flicker_lights.size():
		var light := _flicker_lights[i]
		var base: float = _flicker_base[light]
		if String(light.name).begins_with("light_tv"):
			# A television: restless, never dark.
			var n := _noise.get_noise_2d(_time * 7.0, 40.0 + i * 13.0)
			light.light_energy = base * (0.75 + 0.45 * n)
		else:
			# A failing bulb: mostly steady, with dips and the odd near blackout.
			var slow := _noise.get_noise_2d(_time * 1.3, i * 17.0)
			var fast := _noise.get_noise_2d(_time * 22.0, 90.0 + i * 31.0)
			var level := 1.0 - 0.18 * absf(fast)
			if slow > 0.22:
				level *= 0.25 + 0.75 * absf(fast)
			if fast > 0.42 and slow > 0.05:
				level = 0.04
			light.light_energy = base * level
	_update_prompt()
	if _fps and _fps.visible:
		_fps.text = "%d FPS  %.1f ms" % [Engine.get_frames_per_second(), 1000.0 / maxf(Engine.get_frames_per_second(), 1.0)]


# --- Environment ---------------------------------------------------------------

func _setup_environment() -> void:
	var env := Environment.new()
	# No sky image: in thick fog at night the sky is just the fog's own colour.
	env.background_mode = Environment.BG_COLOR
	env.background_color = FOG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.20, 0.25, 0.34)
	env.ambient_light_energy = 0.35
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.92
	env.adjustment_contrast = 1.06
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	GraphicsExtras.attach(self)     # post-processing, mist, dust, cobwebs, flashlight beam (scripts/graphics/)


## High: volumetric fog, SDFGI, screen-space reflections and occlusion.
## Low: none of those, cheaper shadows and a reduced render scale, aimed at
## integrated graphics such as Intel UHD 620.
func set_quality(level: String) -> void:
	quality = level
	var env := world_env.environment
	var high := level == "high"
	env.volumetric_fog_enabled = high
	env.volumetric_fog_density = 0.045
	env.volumetric_fog_albedo = Color(0.80, 0.84, 0.90)
	env.volumetric_fog_emission = FOG_COLOR * 0.6
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_gi_inject = 0.6
	env.sdfgi_enabled = high
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.1
	env.sdfgi_energy = 1.0
	env.ssr_enabled = high
	env.ssao_enabled = true            # kept on Low: it is what seats objects on surfaces
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.ssil_enabled = high
	env.glow_enabled = true
	# Low keeps a little distance fog so the rooms do not go flat.
	env.fog_enabled = not high
	env.fog_light_color = FOG_COLOR * 3.2
	env.fog_sky_affect = 1.0
	env.fog_density = 0.055
	env.ambient_light_energy = 0.55
	env.tonemap_exposure = 1.5 if high else 1.25      # the haze eats light, so High is exposed up

	var viewport := get_viewport()
	viewport.scaling_3d_scale = 1.0 if high else 0.77
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if high else Viewport.SCALING_3D_MODE_FSR
	viewport.msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED
	# Smooth edges. Temporal AA calms what MSAA and edge filters cannot: twig
	# cards, power lines and picket tops thinner than a pixel, glints on wet
	# ground. Low uses it too unless `edges` asks for SMAA, a cheaper filter
	# that only softens edges.
	var taa := high or edges != "smaa"
	viewport.use_taa = taa
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if taa else Viewport.SCREEN_SPACE_AA_SMAA
	viewport.positional_shadow_atlas_size = 4096 if high else 2048
	RenderingServer.directional_shadow_atlas_set_size(4096 if high else 2048, true)
	if moon:
		moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if high \
			else DirectionalLight3D.SHADOW_ORTHOGONAL
	for lamp in _lamp_lights:
		# On Low only the lamps the player walks past keep shadows.
		lamp.shadow_enabled = high or String(lamp.name).contains("hall_table")
	if _hud:
		_hud.text = "WASD move   Shift run   Space jump   Mouse look   V view   E door   F flashlight   F1 quality: %s   F3 FPS   Esc free mouse" \
			% level.capitalize()
	if has_node("LightingPresets"):
		(get_node("LightingPresets") as LightingPresets).apply()


func _load_quality() -> void:
	var config := ConfigFile.new()
	var level := BuildFlavor.default_quality()
	if config.load(BuildFlavor.settings_file()) == OK:
		level = config.get_value("graphics", "quality", level)
		edges = config.get_value("graphics", "edges", edges)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			level = arg.get_slice("=", 1)
		elif arg.begins_with("--aa="):
			edges = arg.get_slice("=", 1)
	set_quality(level)


func _save_quality() -> void:
	var config := ConfigFile.new()
	config.load(BuildFlavor.settings_file())      # keep the other sections (lighting presets)
	config.set_value("graphics", "quality", quality)
	config.save(BuildFlavor.settings_file())


# --- Player and HUD ----------------------------------------------------------

func _spawn_player() -> void:
	player = CharacterBody3D.new()
	player.set_script(load("res://scripts/player.gd"))
	player.name = "Player"
	add_child(player)
	# Just inside the front door, looking down the hall. Blender (x, y, z) is Godot (x, z, -y).
	player.position = Vector3(1.78, 0.05, -0.95)
	player.rotation.y = 0.0


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(16, 12)
	_hud.add_theme_font_size_override("font_size", 14)
	_hud.modulate = Color(1, 1, 1, 0.55)
	layer.add_child(_hud)
	_fps = Label.new()
	_fps.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fps.position = Vector2(-150, 12)
	_fps.add_theme_font_size_override("font_size", 16)
	_fps.visible = false
	layer.add_child(_fps)
	_prompt = Label.new()
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.position = Vector2(-90, -90)
	_prompt.add_theme_font_size_override("font_size", 20)
	layer.add_child(_prompt)


## False while the free camera flies (the player stands still, its processing
## off) or a menu has taken the input (player.input_locked).
func _player_in_control() -> bool:
	return player != null and player.is_physics_processing() and not player.get("input_locked")


func _update_prompt() -> void:
	if not _prompt:
		return
	if not _player_in_control():
		_prompt.text = ""
		return
	var door := _nearest_door()
	_prompt.text = ("E  %s door" % ("close" if _door_open[door] else "open")) if door else ""


# --- Screenshots and self-test -------------------------------------------------

## `-- --shots [--quality=low]`: render the three hero cameras saved in the
## model and quit. Used to check the scene without anyone at the keyboard.
func _take_screenshots(args: PackedStringArray) -> void:
	_hud.visible = false
	_prompt.visible = false
	player.visible = false
	var out := "res://screenshots"
	for arg in args:
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
	var frames := 48
	for arg in args:
		if arg.begins_with("--frames="):
			frames = int(arg.get_slice("=", 1))
	for node in _all_nodes(house):
		if node is Camera3D and String(node.name).begins_with("cam_hero_"):
			var cam := node as Camera3D
			cam.fov = 72.0
			cam.make_current()
			for i in frames:            # let global illumination and fog settle
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			var path := "%s/%s_%s.png" % [out, String(cam.name).trim_prefix("cam_hero_"), quality]
			image.save_png(path)
			print("SHOT ", path, " ", image.get_size())
	get_tree().quit()


## `-- --selftest`: walk the player up the stairs and open the front door,
## with no rendering needed. Prints what happened and quits.
func _self_test() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var front: Node3D = null
	for door in _doors:
		if String(door.name) == "door_front":
			front = door
	var fixed := house.find_child("door_front", true, false) as Node3D
	print("TEST front door stands open for good: ", fixed != null and absf(rad_to_deg(fixed.rotation.y) + 95.0) < 1.0 and front == null)
	if front:
		var before := front.rotation.y
		toggle_door(front)
		await get_tree().create_timer(1.2).timeout
		print("TEST front door turned %.1f degrees" % rad_to_deg(front.rotation.y - before))

	for door in _doors:
		if String(door.name) == "door_living":
			var was := rad_to_deg(door.rotation.y)
			toggle_door(door)
			await get_tree().create_timer(1.2).timeout
			print("TEST ajar door: %.1f -> %.1f degrees in one press" % [was, rad_to_deg(door.rotation.y)])
			toggle_door(door)
			await get_tree().create_timer(1.2).timeout
			print("TEST then opens to %.1f" % rad_to_deg(door.rotation.y))
	# Settle on the hall floor, then walk to the foot of the stairs and up.
	for i in 30:
		await get_tree().physics_frame
	print("TEST standing on floor: ", player.is_on_floor(), " at y=%.2f" % player.global_position.y)
	player.global_position = Vector3(0.52, 0.05, -1.2)
	player.face(0.0)                  # movement follows the camera: reset it with the body
	Input.action_press("move_forward")
	var top := 0.0
	for i in 60 * 9:
		await get_tree().physics_frame
		top = maxf(top, player.global_position.y)
	Input.action_release("move_forward")
	print("TEST after climbing: y=%.2f (first floor is 3.06), position %s, on floor: %s" % [
		player.global_position.y, player.global_position, player.is_on_floor()])
	# The camera's spring arm indoors: in the hall, turned four ways, it pulls in
	# where a wall is closer than the arm.
	player.global_position = Vector3(0.9, 0.05, -2.2)
	var pulled := 0
	for quarter in 4:
		player.face(quarter * PI / 2.0)
		for i in 8:
			await get_tree().physics_frame
		var arm: Vector2 = player.arm_lengths()
		pulled += 1 if arm.x < arm.y - 0.05 else 0
		print("TEST hall camera arm, facing %d deg: %.2f of %.2f m" % [quarter * 90, arm.x, arm.y])
	print("TEST spring arm pulls in indoors: %s" % ("PASS" if pulled > 0 else "FAIL"))
	# Dropped through the world: the player is put back where they last stood.
	player.global_position = Vector3(0.9, -30.0, -2.2)
	for i in 10:
		await get_tree().physics_frame
	print("TEST fell out of the world, put back at y=%.2f: %s" % [
		player.global_position.y, "PASS" if player.global_position.y > -1.0 else "FAIL"])
	get_tree().quit()
