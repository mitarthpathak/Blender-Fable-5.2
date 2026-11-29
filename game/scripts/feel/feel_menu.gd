class_name FeelMenu
extends CanvasLayer
## The title screen and the pause menu.
##
## **Title.** The game opens on the town (or the house) seen from a slowly
## drifting camera, the name in large serif capitals, a low drone, and three
## choices: Begin, Settings, Quit. Begin fades to black and into the player.
##
## **Pause** (Esc, or Start on a gamepad): the game stops behind a darkened,
## blurred screen. Resume, Settings, Controls, Quit. Settings: mouse
## sensitivity, invert Y, field of view, head bob, volume, music, brightness
## and graphics quality; kept in the settings file.

const TITLE := "HALDEN RIDGE"
const TAGLINE := "The mill bus never came back."
## Where the title camera drifts: from, to, look at (town; the house world uses its hallway).
const TITLE_TOWN := [Vector3(13.0, 3.2, 19.0), Vector3(8.0, 2.6, 22.0), Vector3(3.0, 1.0, 40.0)]
const TITLE_HOUSE := [Vector3(1.2, 1.7, -0.6), Vector3(1.2, 1.6, -1.6), Vector3(1.2, 1.3, -7.5)]

var feel: GameFeel
var _root: Control
var _dim: ColorRect
var _title_box: Control
var _pause_box: Control
var _settings_box: Control
var _controls_box: Control
var dev: DevMode
var _quality_row: HBoxContainer
var _state := "none"                 # none, title, pause, settings, controls
var _back_to := "pause"
var _title_cam: Camera3D
var _title_t := 0.0
var _music: AudioStreamPlayer
var _music_db := -60.0
var _music_target := -60.0
var _mouse_before := Input.MOUSE_MODE_CAPTURED
var _serif: Font


func setup(game_feel: GameFeel) -> void:
	feel = game_feel
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS
	_serif = load(FeelHud.FONT) if ResourceLoader.exists(FeelHud.FONT) else null
	_music = AudioStreamPlayer.new()
	_music.stream = feel.stream("title", true)
	_music.volume_db = -60.0
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music)
	_build()


func is_open() -> bool:
	return _state != "none"


func set_music_volume(v: float) -> void:
	_music_target = -60.0 if _state != "title" and _state != "settings" or v <= 0.01 else linear_to_db(v) - 6.0


## Esc or Start: open the pause menu, step back from a sub-menu, or resume.
## Returns true if the menu used the key.
func handle_pause() -> bool:
	match _state:
		"none":
			# the World menu (F4) is closed first if it is open
			var presets := feel.main.get_node_or_null("LightingPresets")
			if presets and presets.get("_panel") and (presets.get("_panel") as Control).visible:
				presets.call("toggle_panel")
				return true
			open_pause()
			return true
		"pause":
			resume()
			return true
		"settings", "controls":
			_show(_back_to)
			return true
		"dev":
			dev_back()
			return true
		"title":
			return true
	return false


# --- Title ---------------------------------------------------------------------------------

func show_title() -> void:
	var town := not get_tree().get_nodes_in_group("outdoor_world").is_empty()
	var path: Array = TITLE_TOWN if town else TITLE_HOUSE
	_title_cam = Camera3D.new()
	_title_cam.fov = 60.0
	_title_cam.near = 0.05
	feel.main.add_child(_title_cam)
	_title_cam.look_at_from_position(path[0], path[2], Vector3.UP)
	_title_cam.make_current()
	_title_t = 0.0
	_title_cam.set_meta("path", path)
	_freeze_player(true)
	_show("title")
	feel.hud.fade.modulate.a = 1.0
	feel.hud.fade_to(0.0, 2.5)
	_music.play()
	_music_target = linear_to_db(maxf(float(feel.settings["music"]), 0.001)) - 6.0


func _begin() -> void:
	_click()
	_show("none")
	_music_target = -60.0
	var t := feel.hud.fade_to(1.0, 1.0)
	await t.finished
	if _title_cam:
		_title_cam.queue_free()
		_title_cam = null
	var cam: Camera3D = feel.player.get("camera")
	if cam:
		cam.make_current()
	_freeze_player(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	feel.hud.fade_to(0.0, 1.6)
	await get_tree().create_timer(1.2).timeout
	feel.hud.show_objective()


func _freeze_player(on: bool) -> void:
	var p := feel.player
	if p == null:
		return
	p.set_physics_process(not on)
	p.set_process_unhandled_input(not on)
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Pause ------------------------------------------------------------------------------------

func open_pause() -> void:
	_mouse_before = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show("pause")
	_click()


## F10, or Esc > Dev Mode: the dev tools (dev_mode.gd), over the paused game.
func open_dev() -> void:
	if _state == "title":
		return
	if _state == "none":
		open_pause()
	dev.sync()
	_show("dev")


func dev_back() -> void:
	_click()
	_show("pause")


func resume() -> void:
	_show("none")
	get_tree().paused = false
	Input.mouse_mode = _mouse_before if _mouse_before != Input.MOUSE_MODE_VISIBLE else Input.MOUSE_MODE_CAPTURED
	feel.save_settings()


func _show(state: String) -> void:
	_state = state
	_root.visible = state != "none"
	_title_box.visible = state == "title"
	_pause_box.visible = state == "pause"
	_settings_box.visible = state == "settings"
	_controls_box.visible = state == "controls"
	dev.visible = state == "dev"
	_dim.visible = state in ["pause", "settings", "controls", "dev"]
	if state == "settings" and _back_to == "title":
		_dim.visible = false
	var prompt: Control = feel.main.get("_prompt")
	if prompt:
		prompt.visible = state == "none"           # no "E open door" over a menu
	if state == "settings" and _quality_row:
		# F1 may have changed the quality since the page was made
		for b in _quality_row.get_children():
			(b as Button).set_pressed_no_signal((b as Button).text.to_lower() == feel.main.get("quality"))
	var first := _first_button(_root)
	if first and state != "none":
		first.grab_focus.call_deferred()
	set_music_volume(float(feel.settings["music"]))


func _first_button(node: Node) -> Button:
	for c in node.get_children():
		if c is Button and c.has_meta("menu") and (c as Control).is_visible_in_tree():
			return c
		var found := _first_button(c)
		if found:
			return found
	return null


func _process(delta: float) -> void:
	_music_db = move_toward(_music_db, _music_target, delta * 24.0)
	_music.volume_db = _music_db
	if _music_db <= -59.0 and _music.playing and _music_target <= -59.0:
		_music.stop()
	elif _music_target > -59.0 and not _music.playing:
		_music.play()
	if _title_cam and is_instance_valid(_title_cam):
		_title_t += delta
		var path: Array = _title_cam.get_meta("path")
		var f := 0.5 - 0.5 * cos(_title_t / 40.0 * PI)
		var pos: Vector3 = (path[0] as Vector3).lerp(path[1], f)
		_title_cam.look_at_from_position(pos, path[2] + Vector3(sin(_title_t * 0.1) * 0.6, 0, 0), Vector3.UP)


# --- Building the screens -------------------------------------------------------------------

func _click() -> void:
	feel.play_flat("ui_select", -10.0)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 26)
	if _serif:
		b.add_theme_font_override("font", _serif)
	b.add_theme_color_override("font_color", Color(0.78, 0.75, 0.68))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.85))
	b.add_theme_color_override("font_focus_color", Color(1.0, 0.95, 0.85))
	b.add_theme_color_override("font_pressed_color", Color(0.95, 0.8, 0.55))
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, empty)
	b.set_meta("menu", true)
	b.pressed.connect(action)
	b.mouse_entered.connect(func() -> void:
		b.grab_focus()
		feel.play_flat("ui_move", -18.0))
	b.focus_entered.connect(func() -> void: b.text = "—  " + text)
	b.focus_exited.connect(func() -> void: b.text = text)
	parent.add_child(b)
	return b


func _heading(parent: Control, text: String, size := 30) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if _serif:
		l.add_theme_font_override("font", _serif)
	l.add_theme_color_override("font_color", Color(0.9, 0.87, 0.8))
	parent.add_child(l)
	return l


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	# the pause backdrop: the frozen game, darkened and blurred
	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var blur := ShaderMaterial.new()
	blur.shader = load("res://scripts/feel/blur.gdshader")
	_dim.material = blur
	_root.add_child(_dim)
	# a dark band down the left, under the words
	var band := TextureRect.new()
	band.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	band.offset_right = 720
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.82))
	grad.set_color(1, Color(0, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_to = Vector2(1, 0)
	band.texture = gt
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(band)
	# title
	_title_box = VBoxContainer.new()
	_title_box.position = Vector2(110, 250)
	_title_box.add_theme_constant_override("separation", 12)
	_root.add_child(_title_box)
	var t := _heading(_title_box, TITLE, 78)
	t.add_theme_color_override("font_color", Color(0.92, 0.89, 0.82))
	t.add_theme_constant_override("outline_size", 0)
	var tag := _heading(_title_box, TAGLINE, 22)
	tag.add_theme_color_override("font_color", Color(0.7, 0.66, 0.58))
	var gap := Control.new()
	gap.custom_minimum_size.y = 40
	_title_box.add_child(gap)
	_button(_title_box, "Begin", _begin)
	_button(_title_box, "Settings", func() -> void:
		_click()
		_back_to = "title"
		_show("settings"))
	_button(_title_box, "Quit", func() -> void: get_tree().quit())
	# pause
	_pause_box = VBoxContainer.new()
	_pause_box.position = Vector2(110, 260)
	_pause_box.add_theme_constant_override("separation", 10)
	_root.add_child(_pause_box)
	_heading(_pause_box, "Paused", 40)
	var gap2 := Control.new()
	gap2.custom_minimum_size.y = 24
	_pause_box.add_child(gap2)
	_button(_pause_box, "Resume", resume)
	_button(_pause_box, "Settings", func() -> void:
		_click()
		_back_to = "pause"
		_show("settings"))
	_button(_pause_box, "Controls", func() -> void:
		_click()
		_back_to = "pause"
		_show("controls"))
	_button(_pause_box, "Dev Mode", func() -> void:
		_click()
		open_dev())
	_button(_pause_box, "Quit", func() -> void: get_tree().quit())
	_build_settings()
	dev = DevMode.new()
	dev.visible = false
	_root.add_child(dev)
	dev.setup(self)
	_build_controls()


func _slider_row(grid: GridContainer, label: String, lo: float, hi: float, step: float, value: float,
		fmt: String, changed: Callable) -> void:
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75))
	grid.add_child(l)
	var row := HBoxContainer.new()
	row.custom_minimum_size.x = 340
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := Label.new()
	v.custom_minimum_size.x = 60
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.text = fmt % value
	s.value_changed.connect(func(x: float) -> void:
		v.text = fmt % x
		changed.call(x))
	row.add_child(s)
	row.add_child(v)
	grid.add_child(row)


func _check_row(grid: GridContainer, label: String, value: bool, changed: Callable) -> void:
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75))
	grid.add_child(l)
	var c := CheckBox.new()
	c.button_pressed = value
	c.toggled.connect(changed)
	grid.add_child(c)


func _build_settings() -> void:
	_settings_box = VBoxContainer.new()
	_settings_box.position = Vector2(110, 200)
	_settings_box.add_theme_constant_override("separation", 16)
	_root.add_child(_settings_box)
	_heading(_settings_box, "Settings", 40)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 12)
	_settings_box.add_child(grid)
	var s: Dictionary = feel.settings
	_slider_row(grid, "Mouse sensitivity", 0.3, 2.5, 0.05, s["sensitivity"], "%.2f", func(x: float) -> void: s["sensitivity"] = x)
	_check_row(grid, "Invert look up and down", s["invert_y"], func(on: bool) -> void: s["invert_y"] = on)
	_slider_row(grid, "Field of view", 60.0, 90.0, 1.0, s["fov"], "%d°", func(x: float) -> void: s["fov"] = x)
	_check_row(grid, "Head bob", s["head_bob"], func(on: bool) -> void: s["head_bob"] = on)
	_slider_row(grid, "Volume", 0.0, 1.0, 0.05, s["volume"], "%.2f", func(x: float) -> void:
		s["volume"] = x
		feel.apply_settings())
	_slider_row(grid, "Music", 0.0, 1.0, 0.05, s["music"], "%.2f", func(x: float) -> void:
		s["music"] = x
		feel.apply_settings())
	var presets := feel.main.get_node_or_null("LightingPresets")
	if presets:
		_slider_row(grid, "Brightness", 0.5, 2.0, 0.05, presets.get("brightness"), "%.2f", func(x: float) -> void:
			presets.call("set_brightness", x))
	var gl := Label.new()
	gl.text = "Graphics"
	gl.add_theme_font_size_override("font_size", 18)
	gl.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75))
	grid.add_child(gl)
	var q := HBoxContainer.new()
	_quality_row = q
	for level in ["low", "high"]:
		var b := Button.new()
		b.text = level.capitalize()
		b.toggle_mode = true
		b.button_pressed = feel.main.get("quality") == level
		b.pressed.connect(func() -> void:
			feel.main.call("set_quality", level)
			feel.main.call("_save_quality")
			for other in q.get_children():
				(other as Button).set_pressed_no_signal((other as Button).text.to_lower() == level))
		q.add_child(b)
	grid.add_child(q)
	_button(_settings_box, "Back", func() -> void:
		_click()
		feel.save_settings()
		_show(_back_to))


func _build_controls() -> void:
	_controls_box = VBoxContainer.new()
	_controls_box.position = Vector2(110, 200)
	_controls_box.add_theme_constant_override("separation", 16)
	_root.add_child(_controls_box)
	_heading(_controls_box, "Controls", 40)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 6)
	_controls_box.add_child(grid)
	for row in [["", "Keyboard and mouse", "Gamepad"], ["Move", "W A S D", "Left stick"], ["Look", "Mouse", "Right stick"],
			["Run", "Shift", "Left stick click"], ["Jump", "Space", "A"], ["Use, open, read", "E", "X"], ["Flashlight", "F", "Y"],
			["First person", "V", "Back"], ["Aim / fire", "Right / left mouse", "LT / RT"], ["Objective", "Tab", "D-pad up"],
			["Pause", "Esc", "Start"], ["Dev Mode", "F10", ""], ["Player to free camera", "F7", ""]]:
		for i in 3:
			var l := Label.new()
			l.text = row[i]
			l.add_theme_font_size_override("font_size", 17)
			l.add_theme_color_override("font_color", Color(0.95, 0.82, 0.55) if i > 0 and row[0] != "" else Color(0.85, 0.82, 0.75))
			grid.add_child(l)
	_button(_controls_box, "Back", func() -> void:
		_click()
		_show(_back_to))
