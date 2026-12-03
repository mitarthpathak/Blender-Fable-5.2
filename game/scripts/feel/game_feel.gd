class_name GameFeel
extends Node
## What makes the walk feel like a game rather than a test: a title screen and
## a pause menu with settings (feel_menu.gd), a quiet HUD with place names,
## an objective and a stamina bar (feel_hud.gd), the rifle's flash, recoil,
## casings and bullet holes (feel_weapon.gd), and here:
##
## - sound: footsteps on each kind of ground, landing, breathing after a run,
##   the house doors, the street at night or by day, the house's room tone;
## - the camera: a step's bob, a dip on landing, a slow breathing sway when
##   standing, a little shake on a shot or a hard landing, a wider view when
##   running (third person);
## - stamina: a run lasts about eight seconds, then the player walks, out of
##   breath, until it comes back;
## - mouse sensitivity and invert-Y from the settings, and the gamepad: left
##   stick moves, right stick looks, A jumps, left stick click runs, X uses, Y
##   flashlight, Back changes view, LT aims, RT fires, Start pauses.
##
## main.gd creates it with GameFeel.attach(self). Settings are kept in the
## build's settings file under [feel].

const SECTION := "feel"
const AUDIO := "res://assets/feel/audio/"
## Things that run without a person at the keyboard: no title screen for them.
const TEST_ARGS := ["--selftest", "--town-selftest", "--shots", "--preset-shots", "--look-selftest", "--town-perf",
	"--preset-check", "--mill-selftest", "--wing-selftest", "--mill-shots", "--feel-selftest", "--feel-shots", "--no-title",
	"--gfx-selftest", "--gfx-shots", "--physics-selftest", "--stability-selftest", "--switch-selftest", "--door-selftest", "--prop-selftest", "--camera-selftest", "--jump-selftest"]
const BASE_SENSITIVITY := 0.0025
const STAMINA_SECONDS := 8.0       # a full run
const STAMINA_BACK := 5.5          # seconds to recover fully, walking or standing
## The player's house and the mill, where the street's sound fades out.
const HOUSE := Rect2(-0.5, -8.5, 8.8, 9.0)
const MILL := Rect2(-44.0, 138.3, 82.0, 45.0)

var main: Node
var player: CharacterBody3D
var hud: FeelHud
var menu: FeelMenu
var weapon: FeelWeapon

var settings := {"sensitivity": 1.0, "invert_y": false, "fov": 72.0, "head_bob": true, "volume": 0.9,
	"music": 0.7, "gamepad_look": 2.6}
var stamina := 1.0
var trauma := 0.0                   # camera shake, 0..1, decays

var _bus_sfx := -1
var _steps := {}                    # kind -> [AudioStream]
var _step_player: AudioStreamPlayer3D
var _step_distance := 0.0
var _last_pos := Vector3.ZERO
var _was_on_floor := true
var _fall_speed := 0.0
var _breath: AudioStreamPlayer
var _ambience: Dictionary = {}       # name -> AudioStreamPlayer
var _bob_phase := 0.0
var _bob := Vector2.ZERO
var _land_dip := 0.0
var _fov_kick := 0.0
var _time := 0.0
var _exhausted := false
var _noise := FastNoiseLite.new()
var _door_rot := {}                  # door -> rotation last frame
var _door_moving := {}
var _joy_fire_down := false
var _streams := {}
var steps_taken := 0


static func attach(main_node: Node) -> GameFeel:
	var feel := GameFeel.new()
	feel.name = "GameFeel"
	feel.main = main_node
	main_node.add_child(feel)
	return feel


static func is_test_run() -> bool:
	for a in OS.get_cmdline_user_args():
		if a in TEST_ARGS:
			return true
	return false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS          # the pause menu runs while the game is paused
	player = main.get("player")
	_noise.frequency = 1.0
	_load_settings()
	_setup_input()
	_setup_audio()
	get_window().title = "Halden Ridge"
	hud = FeelHud.new()
	hud.name = "FeelHud"
	add_child(hud)
	hud.setup(self)
	weapon = FeelWeapon.new()
	weapon.name = "FeelWeapon"
	add_child(weapon)
	weapon.setup(self)
	menu = FeelMenu.new()
	menu.name = "FeelMenu"
	add_child(menu)
	menu.setup(self)
	apply_settings()
	if player:
		_last_pos = player.global_position
	if "--feel-selftest" in OS.get_cmdline_user_args():
		_self_test.call_deferred()
	elif "--feel-shots" in OS.get_cmdline_user_args():
		_shots.call_deferred()
	elif not is_test_run():
		menu.show_title.call_deferred()


# --- Settings -----------------------------------------------------------------------------

func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(BuildFlavor.settings_file()) == OK:
		for key in settings:
			settings[key] = config.get_value(SECTION, key, settings[key])


func save_settings() -> void:
	if is_test_run():                                   # a test never changes the player's settings
		return
	var config := ConfigFile.new()
	config.load(BuildFlavor.settings_file())          # keep [graphics] and [lighting]
	for key in settings:
		config.set_value(SECTION, key, settings[key])
	config.save(BuildFlavor.settings_file())


func apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(settings["volume"]), 0.0001)))
	if menu:
		menu.set_music_volume(float(settings["music"]))


# --- Input ---------------------------------------------------------------------------------

func _setup_input() -> void:
	if not InputMap.has_action("pause"):
		InputMap.add_action("pause")
		var esc := InputEventKey.new()
		esc.physical_keycode = KEY_ESCAPE
		InputMap.action_add_event("pause", esc)
	for pair in [["objective", KEY_TAB], ["help", KEY_H], ["dev_mode", KEY_F10], ["dev_player_to_cam", KEY_F7]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
			var e := InputEventKey.new()
			e.physical_keycode = pair[1]
			InputMap.action_add_event(pair[0], e)
	# the gamepad, beside the keys main.gd set up
	var axes := {"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_forward": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0]}
	for action in axes:
		if InputMap.has_action(action):
			var m := InputEventJoypadMotion.new()
			m.axis = axes[action][0]
			m.axis_value = axes[action][1]
			InputMap.action_add_event(action, m)
			InputMap.action_set_deadzone(action, 0.2)
	var buttons := {"jump": JOY_BUTTON_A, "run": JOY_BUTTON_LEFT_STICK, "interact": JOY_BUTTON_X,
		"flashlight": JOY_BUTTON_Y, "toggle_view": JOY_BUTTON_BACK, "pause": JOY_BUTTON_START, "objective": JOY_BUTTON_DPAD_UP}
	for action in buttons:
		if InputMap.has_action(action):
			var b := InputEventJoypadButton.new()
			b.button_index = buttons[action]
			InputMap.action_add_event(action, b)


func player_has_control() -> bool:
	if player == null or get_tree().paused:
		return false
	if not player.is_physics_processing() or not player.is_processing_unhandled_input():
		return false
	if player.get("input_locked"):
		return false
	return get_viewport().get_camera_3d() == player.get("camera")


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not event.is_echo():
		if menu.handle_pause():
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("dev_mode") and not event.is_echo():
		if menu.is_open() and menu.get("_state") == "dev":
			menu.resume()
		else:
			menu.open_dev()
		get_viewport().set_input_as_handled()
		return
	if menu.is_open():
		# behind the title screen or a menu, the game's own keys do nothing: F6
		# used to start the free camera under the title and wake the player up
		for action in ["cycle_preset", "settings_panel", "free_camera", "toggle_view", "flashlight", "interact", "jump"]:
			if InputMap.has_action(action) and event.is_action(action):
				get_viewport().set_input_as_handled()
				return
		return
	if event.is_action_pressed("dev_player_to_cam") and not event.is_echo():
		menu.dev.player_to_free_camera()
		get_viewport().set_input_as_handled()
		return
	# mouse look with the player's sensitivity and invert-Y; the free camera keeps its own
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and player_has_control():
		var pivot: Node3D = player.get("_pivot")
		var s: float = BASE_SENSITIVITY * float(settings["sensitivity"])
		var dy: float = event.relative.y * (-1.0 if settings["invert_y"] else 1.0)
		pivot.rotation.y -= event.relative.x * s
		pivot.rotation.x = clampf(pivot.rotation.x - dy * s, -1.2, 0.9)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and player_has_control() and player.get("rig"):
		weapon.fired()                       # player.gd plays the shot clip itself
	if event.is_action_pressed("flashlight") and player_has_control():
		play_flat("click", -12.0)
	if event.is_action_pressed("objective"):
		hud.show_objective()
	if event.is_action_pressed("help"):
		hud.toggle_controls()


func _gamepad(delta: float) -> void:
	if Input.get_connected_joypads().is_empty() or not player_has_control():
		return
	var look := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if look.length() > 0.15:
		look = look * (look.length() - 0.15) / 0.85 / look.length()
		var pivot: Node3D = player.get("_pivot")
		var rate: float = float(settings["gamepad_look"]) * delta
		pivot.rotation.y -= look.x * rate
		pivot.rotation.x = clampf(pivot.rotation.x - look.y * rate * (-1.0 if settings["invert_y"] else 1.0), -1.2, 0.9)
	var lt := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	player.force_aim = lt > 0.4
	var rt := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.5
	if rt and not _joy_fire_down and player.get("rig"):
		player.rig.fire()
		weapon.fired()
	_joy_fire_down = rt


# --- Sound -----------------------------------------------------------------------------------

func _setup_audio() -> void:
	_bus_sfx = AudioServer.get_bus_index("FeelSFX")
	if _bus_sfx == -1:
		AudioServer.add_bus()
		_bus_sfx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bus_sfx, "FeelSFX")
		AudioServer.set_bus_send(_bus_sfx, "Master")
		var verb := AudioEffectReverb.new()
		verb.room_size = 0.45
		verb.damping = 0.6
		verb.wet = 0.12
		verb.dry = 1.0
		AudioServer.add_bus_effect(_bus_sfx, verb)
	for kind in ["concrete", "wood", "grass", "metal"]:
		var list: Array = []
		for i in 4:
			list.append(stream("step_%s_%d" % [kind, i]))
		_steps[kind] = list
	_step_player = AudioStreamPlayer3D.new()
	_step_player.bus = "FeelSFX"
	_step_player.unit_size = 3.0
	_step_player.max_polyphony = 3
	add_child(_step_player)
	_breath = AudioStreamPlayer.new()
	_breath.stream = stream("breath_hard")
	_breath.bus = "FeelSFX"
	_breath.volume_db = -60.0
	add_child(_breath)
	for name in ["ambience_night", "ambience_day", "house_tone"]:
		var p := AudioStreamPlayer.new()
		p.stream = stream(name, true)
		p.volume_db = -60.0
		p.bus = "Master"
		add_child(p)
		_ambience[name] = p


func stream(sound: String, loop := false) -> AudioStream:
	var key := sound + ("_loop" if loop else "")
	if _streams.has(key):
		return _streams[key]
	var s := load(AUDIO + sound + ".wav") as AudioStreamWAV
	if loop and s:
		s = s.duplicate() as AudioStreamWAV
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	_streams[key] = s
	return s


func play_at(sound: String, at: Vector3, db := 0.0, pitch := 1.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(sound)
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = "FeelSFX"
	p.unit_size = 5.0
	p.max_distance = 120.0
	add_child(p)
	p.global_position = at
	p.play()
	p.finished.connect(p.queue_free)
	return p


func play_flat(sound: String, db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream(sound)
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = "FeelSFX"
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


## The kind of ground under the player, from the name of what it stands on.
func ground_kind() -> String:
	var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3(0, 0.3, 0), player.global_position + Vector3(0, -0.6, 0))
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return "concrete"
	var node := hit["collider"] as Node
	var name := String(node.name).to_lower()
	if node.get_parent():
		name += " " + String(node.get_parent().name).to_lower()
	for pair in [["metal", ["plate", "dock_ramp", "grate", "fire_escape"]],
			["wood", ["porch", "deck", "step", "stair", "floor", "wood", "pallet", "board", "landing", "house_"]],
			["grass", ["lawn", "grass", "yard", "leaf", "verge", "bank", "dirt", "mill_road_bank"]]]:
		for word in pair[1]:
			if name.contains(word):
				return pair[0]
	return "concrete"


func _footsteps(delta: float) -> void:
	var on_floor := player.is_on_floor()
	var flat := Vector2(player.velocity.x, player.velocity.z)
	if on_floor and not _was_on_floor and _fall_speed < -3.0:
		_land_dip = clampf(-_fall_speed * 0.02, 0.03, 0.12)
		trauma = maxf(trauma, clampf((-_fall_speed - 3.0) * 0.08, 0.0, 0.35))
		_step_player.stream = stream("land")
		_step_player.volume_db = -6.0
		_step_player.global_position = player.global_position
		_step_player.play()
		_step_distance = 0.0
	_fall_speed = player.velocity.y
	_was_on_floor = on_floor
	if not on_floor or flat.length() < 0.4:
		_step_distance = minf(_step_distance, 0.4)
		return
	var running := flat.length() > CharacterRig.WALK_SPEED + 0.5
	_step_distance += flat.length() * delta
	var stride := 1.05 if running else 0.72
	if _step_distance >= stride:
		_step_distance -= stride
		var kind := ground_kind()
		var list: Array = _steps[kind]
		_step_player.stream = list[randi() % list.size()]
		_step_player.pitch_scale = randf_range(0.92, 1.08) * (1.06 if running else 1.0)
		_step_player.volume_db = (-9.0 if running else -14.0) + (2.0 if kind == "grass" else 0.0)
		_step_player.global_position = player.global_position
		_step_player.play()
		steps_taken += 1


func _stamina(delta: float) -> void:
	if menu.dev.infinite_stamina:
		stamina = 1.0
	var flat := Vector2(player.velocity.x, player.velocity.z).length()
	var running := player.is_on_floor() and flat > CharacterRig.WALK_SPEED + 0.6 and Input.is_action_pressed("run")
	if running:
		stamina = maxf(stamina - delta / STAMINA_SECONDS, 0.0)
	else:
		stamina = minf(stamina + delta / STAMINA_SECONDS * (STAMINA_SECONDS / STAMINA_BACK), 1.0)
	if stamina <= 0.0 and not _exhausted:
		_exhausted = true
		_breath.play()
	elif _exhausted and stamina > 0.4:
		_exhausted = false
	if "can_sprint" in player:
		player.can_sprint = not _exhausted
	var want := -8.0 if _exhausted else (-16.0 if stamina < 0.5 else -60.0)
	_breath.volume_db = move_toward(_breath.volume_db, want, delta * 12.0)
	if not _breath.playing and stamina < 0.5:
		_breath.play()
	elif _breath.playing and stamina > 0.95 and _breath.volume_db < -55.0:
		_breath.stop()


## The street, the house or day birds, by where the camera is.
func _update_ambience(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := Vector2(cam.global_position.x, cam.global_position.z)
	var in_house := HOUSE.has_point(at) and cam.global_position.y < 7.0
	var in_mill := MILL.has_point(at)
	var town := not get_tree().get_nodes_in_group("outdoor_world").is_empty()
	var day := false
	var presets := main.get_node_or_null("LightingPresets")
	if presets:
		day = (presets.call("preset") as LightingPreset).sky_sun_disc > 0.4
	var outdoor := 0.0 if in_mill else (0.2 if in_house else 1.0)
	var targets := {"ambience_night": (-14.0 if not day else -60.0), "ambience_day": (-16.0 if day else -60.0),
		"house_tone": (-12.0 if in_house else -60.0)}
	for name in targets:
		var p: AudioStreamPlayer = _ambience[name]
		var db: float = targets[name]
		if name != "house_tone":
			db = db + linear_to_db(maxf(outdoor, 0.001)) if outdoor > 0.0 else -60.0
			if not town and not in_house:
				db = -60.0 if outdoor < 0.5 else db
		p.volume_db = move_toward(p.volume_db, db, delta * 18.0)
		if p.volume_db > -59.0 and not p.playing:
			p.play()
		elif p.volume_db <= -59.0 and p.playing:
			p.stop()


## The house doors: a creak when one starts to open, a thud when it shuts.
func _doors() -> void:
	var doors: Array = main.get("_doors") if main.get("_doors") != null else []
	for d in doors:
		var door := d as Node3D
		var rot := door.rotation.y
		var last: float = _door_rot.get(door, rot)
		var moving := absf(rot - last) > 0.0005
		if moving and not _door_moving.get(door, false):
			var closing := absf(rot) < absf(last)
			if not closing:
				play_at("door_open", door.global_position + Vector3(0, 1.0, 0), -8.0, randf_range(0.9, 1.1))
		elif not moving and _door_moving.get(door, false) and absf(rot) < 0.02:
			play_at("door_close", door.global_position + Vector3(0, 1.0, 0), -6.0)
		_door_moving[door] = moving
		_door_rot[door] = rot


# --- Camera ---------------------------------------------------------------------------------

func _camera(delta: float) -> void:
	var cam: Camera3D = player.get("camera")
	if cam == null:
		return
	var first: bool = player.get("first_person")
	var flat := Vector2(player.velocity.x, player.velocity.z).length()
	var moving := player.is_on_floor() and flat > 0.3
	var bob_on: bool = settings["head_bob"]
	# a step's bob: down on each footfall, side to side across two
	_bob_phase += delta * flat * (PI / 0.72) * (0.0 if not moving else 1.0)
	var amount := (0.028 if first else 0.012) * clampf(flat / CharacterRig.WALK_SPEED, 0.0, 1.6) if moving and bob_on else 0.0
	var target := Vector2(sin(_bob_phase * 0.5) * amount * 0.6, -absf(sin(_bob_phase)) * amount)
	_bob = _bob.lerp(target, clampf(delta * 12.0, 0.0, 1.0))
	# standing still: breathing, a slow drift
	var breathe := 0.0 if moving or not bob_on else sin(_time * 1.6) * (0.006 if first else 0.003)
	_land_dip = move_toward(_land_dip, 0.0, delta * 0.4)
	# shake: noise scaled by trauma squared
	trauma = maxf(trauma - delta * 1.4, 0.0)
	var shake := trauma * trauma
	var sx := _noise.get_noise_2d(_time * 40.0, 10.0) * shake * 0.08
	var sy := _noise.get_noise_2d(_time * 40.0, 50.0) * shake * 0.08
	cam.h_offset = _bob.x + sx
	cam.v_offset = _bob.y + breathe - _land_dip + sy
	cam.rotation.z = _noise.get_noise_2d(_time * 30.0, 90.0) * shake * 0.05 + (_bob.x * 0.6 if first else 0.0)
	# third person: the view widens a little at a run
	if not first:
		var running := flat > CharacterRig.WALK_SPEED + 0.6 and player.is_on_floor()
		_fov_kick = move_toward(_fov_kick, 7.0 if running else 0.0, delta * 14.0)
		cam.fov = float(settings["fov"]) + _fov_kick


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	if get_tree().paused or player == null:
		return
	_time += delta
	_gamepad(delta)
	_update_ambience(delta)
	_doors()
	_camera(delta)


func _physics_process(delta: float) -> void:
	if get_tree().paused or player == null or not player.is_physics_processing():
		return
	_footsteps(delta)
	_stamina(delta)
	hud.update_world(player.global_position)


# --- Checks -----------------------------------------------------------------------------------

func _snap(out: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/%s.png" % [out, name]
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


## `-- --feel-shots [--out=dir]`: the title screen, a place card, a shot, the
## pause menu and its settings, for checking. Needs a window.
func _shots() -> void:
	var out := "res://screenshots/feel"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	await _wait(20)
	menu.show_title()
	await _wait(60)
	await _snap(out, "title")
	menu._begin()
	await _wait(90)
	# out on the street, a place card and the objective
	player.global_position = Vector3(3.2, -0.5, 12.0)
	player.reset_physics_interpolation()
	player.face(PI)
	(player.get("_pivot") as Node3D).rotation.x = -0.05
	await _wait(10)
	hud.show_place("ASHGROVE STREET")
	hud.show_objective()
	await _wait(6)
	await _snap(out, "place_card")
	# aiming over the shoulder and firing
	player.face(-PI / 2.0)
	player.force_aim = true
	await _wait(40)
	if player.get("rig"):
		player.rig.fire()
	weapon.fired()
	await _snap(out, "shot")
	await _wait(30)
	player.force_aim = false
	menu.open_pause()
	await _wait(20)
	await _snap(out, "pause")
	menu._back_to = "pause"
	menu._show("settings")
	await _wait(10)
	await _snap(out, "settings")
	menu.resume()
	menu.open_dev()
	await _wait(10)
	await _snap(out, "dev_mode")
	menu.resume()
	hud.toggle_controls()
	await _wait(10)
	await _snap(out, "controls")
	get_tree().quit()

## `-- --feel-selftest [--world=town]`: footsteps, stamina, the pause menu, a
## shot's effects. Prints TEST lines and quits; needs no rendering.
func _self_test() -> void:
	for i in 20:
		await get_tree().physics_frame
	var ok := true
	# walking makes footsteps
	var steps := steps_taken
	var start := player.global_position
	player.face(0.0)                       # down the hall, in either world
	Input.action_press("move_forward")
	for i in 150:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	steps = steps_taken - steps
	var walked := player.global_position.distance_to(start)
	var good := steps >= 2 and walked > 1.0
	ok = ok and good
	print("TEST feel: walked %.1f m, %d footsteps heard on %s: %s" % [walked, steps, ground_kind(), "PASS" if good else "FAIL"])
	# running empties the stamina and the player slows to a walk
	if "can_sprint" in player:
		stamina = 0.05
		Input.action_press("run")
		Input.action_press("move_forward")
		for i in 60:
			await get_tree().physics_frame
		var speed := Vector2(player.velocity.x, player.velocity.z).length()
		Input.action_release("move_forward")
		Input.action_release("run")
		good = _exhausted and speed < CharacterRig.WALK_SPEED + 0.2
		ok = ok and good
		print("TEST feel: out of breath after the run: exhausted %s, speed %.2f m/s (walk is %.1f): %s" % [
			_exhausted, speed, CharacterRig.WALK_SPEED, "PASS" if good else "FAIL"])
		stamina = 1.0
		_exhausted = false
	# a shot: shake, the flash and a mark where it hit
	if player.get("rig"):
		weapon.fired()
		await get_tree().physics_frame
		await get_tree().process_frame
		good = trauma > 0.1 and weapon.flash_count() > 0
		ok = ok and good
		var cam: Camera3D = player.get("camera")
		print("TEST feel: a shot shakes the camera (%.2f) and flashes (%d), hit %s (from %s along %s): %s" % [
			trauma, weapon.flash_count(), weapon.last_hit, cam.global_position, -cam.global_transform.basis.z, "PASS" if good else "FAIL"])
	# Dev Mode: time and weather change at once, even paused; teleport works
	var presets := main.get_node_or_null("LightingPresets")
	menu.open_dev()
	await get_tree().process_frame
	menu.dev.set_time(10.0)
	menu.dev.set_weather("clear")
	var look: String = presets.call("look_id") if presets else ""
	var dev_open := menu.is_open() and menu.dev.visible and get_tree().paused
	menu.resume()
	menu.dev.teleport(Vector3(1.78, 0.05, -0.95), 0.0)
	for i in 5:
		await get_tree().physics_frame
	var near := player.global_position.distance_to(Vector3(1.78, 0.05, -0.95)) < 0.3
	menu.dev.set_time(3.0)
	menu.dev.set_weather("foggy")
	good = dev_open and look == "1000_clear" and near
	ok = ok and good
	print("TEST feel: Dev Mode opens paused %s, time/weather -> %s, teleport %s: %s" % [dev_open, look, near, "PASS" if good else "FAIL"])
	# behind a menu the free camera key does nothing
	menu.open_pause()
	var f6 := InputEventAction.new()
	f6.action = "free_camera"
	f6.pressed = true
	Input.parse_input_event(f6)
	await get_tree().process_frame
	# a fresh event for the release: parsing one object twice warns (and is
	# unsafe if the first is still queued)
	var f6_up := InputEventAction.new()
	f6_up.action = "free_camera"
	f6_up.pressed = false
	Input.parse_input_event(f6_up)
	good = presets == null or presets.get("free_camera") == null
	ok = ok and good
	print("TEST feel: F6 behind a menu is ignored: %s" % ("PASS" if good else "FAIL"))
	menu.resume()
	# the pause menu stops the game and starts it again
	menu.open_pause()
	await get_tree().process_frame
	var paused := get_tree().paused and menu.is_open()
	menu.resume()
	await get_tree().process_frame
	good = paused and not get_tree().paused and not menu.is_open()
	ok = ok and good
	print("TEST feel: pause menu pauses %s, resume unpauses %s: %s" % [paused, not get_tree().paused, "PASS" if good else "FAIL"])
	print("TEST feel-selftest passed: ", ok)
	get_tree().quit()
