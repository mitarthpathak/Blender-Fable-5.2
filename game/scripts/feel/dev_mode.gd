class_name DevMode
extends VBoxContainer
## Dev Mode: the pause menu's tool page (Esc > Dev Mode, or F10 at any time).
##
## Time of day (slider and the six set times), weather, freeze the clock,
## brightness, graphics Low / High, game speed, free camera, put the player
## where the free camera is, teleport to fixed places, infinite stamina, FPS
## counter, hide the HUD, and debug views (unshaded, lighting, overdraw).
## Changes to time and weather apply at once, even while paused.

const PLACES_HOUSE := [["House hall", Vector3(1.78, 0.05, -0.95), 0.0]]
const PLACES_TOWN := [
	["House hall", Vector3(1.78, 0.05, -0.95), 0.0],
	["Front porch", Vector3(1.78, 0.05, 1.6), PI],
	["Junction", Vector3(3.5, -0.5, 16.0), PI],
	["Mill Road end", Vector3(5.0, -0.5, 48.0), PI],
	["County road", Vector3(4.0, -1.8, 90.0), PI],
	["Mill yard", Vector3(3.0, -3.1, 128.0), PI],
	["Inside the mill", Vector3(4.5, -2.4, 160.0), PI],
]
const VIEWS := [["Normal", Viewport.DEBUG_DRAW_DISABLED], ["Unshaded", Viewport.DEBUG_DRAW_UNSHADED],
	["Lighting", Viewport.DEBUG_DRAW_LIGHTING], ["Overdraw", Viewport.DEBUG_DRAW_OVERDRAW]]

var menu: FeelMenu
var feel: GameFeel
var infinite_stamina := false
var _time_slider: HSlider
var _time_label: Label
var _weather_buttons: Array[Button] = []
var _quality_buttons: Array[Button] = []
var _freeze: CheckBox
var _syncing := false


func setup(feel_menu: FeelMenu) -> void:
	menu = feel_menu
	feel = menu.feel
	add_theme_constant_override("separation", 12)
	position = Vector2(110, 110)
	var head := Label.new()
	head.text = "Dev Mode"
	head.add_theme_font_size_override("font_size", 40)
	add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)
	var presets := _presets()

	# time
	var row := _row(grid, "Time of day")
	_time_slider = HSlider.new()
	_time_slider.min_value = 0.0
	_time_slider.max_value = 24.0
	_time_slider.step = 0.25
	_time_slider.custom_minimum_size.x = 260
	_time_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_time_slider.value_changed.connect(func(v: float) -> void:
		if not _syncing:
			set_time(v))
	row.add_child(_time_slider)
	_time_label = Label.new()
	_time_label.custom_minimum_size.x = 56
	row.add_child(_time_label)
	row = _row(grid, "Set time")
	for h: float in LightingPresets.TIMES:
		row.add_child(_small("%02d:00" % int(h), func() -> void: set_time(h)))
	# weather and clock
	row = _row(grid, "Weather")
	for w: String in LightingPresets.WEATHER_CHOICES:
		var b := _small(LightingPresets.WEATHER_LABELS[w], func() -> void: set_weather(w))
		b.toggle_mode = true
		b.set_meta("weather", w)
		_weather_buttons.append(b)
		row.add_child(b)
	row = _row(grid, "Clock")
	_freeze = CheckBox.new()
	_freeze.text = "Freeze time"
	_freeze.toggled.connect(func(on: bool) -> void:
		if not _syncing and presets:
			presets.call("set_frozen", on))
	row.add_child(_freeze)
	if presets:
		row = _row(grid, "Brightness")
		row.add_child(_slider(0.5, 2.0, 0.05, presets.get("brightness"), func(v: float) -> void: presets.call("set_brightness", v)))
	row = _row(grid, "Graphics")
	for level in ["low", "high"]:
		var b := _small(level.capitalize(), func() -> void:
			feel.main.call("set_quality", level)
			feel.main.call("_save_quality")
			sync())
		b.toggle_mode = true
		_quality_buttons.append(b)
		row.add_child(b)
	row = _row(grid, "Game speed")
	var speed_label := Label.new()
	row.add_child(_slider(0.1, 3.0, 0.1, 1.0, func(v: float) -> void:
		Engine.time_scale = v
		speed_label.text = "x%.1f" % v))
	speed_label.text = "x1.0"
	row.add_child(speed_label)
	# toggles
	row = _row(grid, "Player")
	row.add_child(_check("Infinite stamina", false, func(on: bool) -> void: infinite_stamina = on))
	row = _row(grid, "Screen")
	row.add_child(_check("FPS counter", false, func(on: bool) -> void:
		var fps: Control = feel.main.get("_fps")
		if fps:
			fps.visible = on))
	row.add_child(_check("Hide HUD", false, func(on: bool) -> void:
		feel.hud.visible = not on))
	var gfx := feel.main.get_node_or_null("GraphicsExtras")
	if gfx and gfx.get("post"):
		row.add_child(_check("Post-processing", (gfx.post as Control).visible, func(on: bool) -> void:
			(gfx.post as Control).visible = on))
	row = _row(grid, "View")
	for v in VIEWS:
		row.add_child(_small(v[0], func() -> void: get_viewport().debug_draw = v[1]))
	# cameras and places
	row = _row(grid, "Camera")
	row.add_child(_small("Free camera (F6)", func() -> void:
		menu.resume()
		toggle_free_camera()))
	row.add_child(_small("Player to free cam (F7)", func() -> void:
		menu.resume()
		player_to_free_camera()))
	var town := not get_tree().get_nodes_in_group("outdoor_world").is_empty()
	var places: Array = PLACES_TOWN if town else PLACES_HOUSE
	var tele := _row(grid, "Teleport")
	var flow := HFlowContainer.new()
	flow.custom_minimum_size.x = 560
	tele.add_child(flow)
	for p in places:
		flow.add_child(_small(p[0], func() -> void:
			menu.resume()
			teleport(p[1], p[2])))
	var back := Button.new()
	back.text = "Back"
	back.set_meta("menu", true)
	back.add_theme_font_size_override("font_size", 24)
	back.pressed.connect(func() -> void: menu.dev_back())
	add_child(back)


# --- Tools -----------------------------------------------------------------------------------

func _presets() -> Node:
	return feel.main.get_node_or_null("LightingPresets")


## Show the look for `hours` at once, with no fade (works while paused).
func set_time(hours: float) -> void:
	var p := _presets()
	if p == null:
		return
	p.set("time_hours", fposmod(hours, 24.0))
	p.call("_show_target")
	p.call("_sync_ui")
	p.call("_save_settings")
	sync()


func set_weather(w: String) -> void:
	var p := _presets()
	if p == null:
		return
	p.set("weather", w)
	p.call("_show_target")
	p.call("_sync_ui")
	p.call("_save_settings")
	sync()


func toggle_free_camera() -> void:
	var p := _presets()
	if p:
		p.call("toggle_free_camera")


## Put the player where the free camera is looking from, and fly back to them.
func player_to_free_camera() -> void:
	var p := _presets()
	var cam: Camera3D = p.get("free_camera") if p else null
	if cam == null:
		return
	var at := cam.global_position
	# land them on whatever is below the camera
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 60.0)
	q.collision_mask = 1
	var hit := feel.player.get_world_3d().direct_space_state.intersect_ray(q)
	var spot: Vector3 = hit["position"] + Vector3(0, 0.05, 0) if not hit.is_empty() else at - Vector3(0, 1.6, 0)
	var yaw := cam.global_rotation.y
	p.call("toggle_free_camera")
	teleport(spot, yaw)


func teleport(at: Vector3, yaw: float) -> void:
	var p := _presets()
	if p and p.get("free_camera"):
		p.call("toggle_free_camera")
	var player := feel.player
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.face(yaw)
	player.reset_physics_interpolation()


## Bring the buttons in line with the game (called whenever the page opens).
func sync() -> void:
	var p := _presets()
	_syncing = true
	if p:
		var h: float = p.get("time_hours")
		_time_slider.value = h
		_time_label.text = p.call("clock_text")
		for b in _weather_buttons:
			b.set_pressed_no_signal(b.get_meta("weather", "") == p.get("weather"))
		_freeze.set_pressed_no_signal(p.get("frozen"))
	for b in _quality_buttons:
		b.set_pressed_no_signal(b.text.to_lower() == feel.main.get("quality"))
	_syncing = false


# --- Widgets ---------------------------------------------------------------------------------

func _row(grid: GridContainer, label: String) -> HBoxContainer:
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75))
	grid.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	grid.add_child(row)
	return row


func _small(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	return b


func _check(text: String, on: bool, action: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.toggled.connect(action)
	return c


func _slider(lo: float, hi: float, step: float, value: float, action: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size.x = 260
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(action)
	return s
