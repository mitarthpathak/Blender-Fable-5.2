class_name FeelHud
extends CanvasLayer
## A quiet HUD, out of the way until it has something to say:
##
## - the name of a place, the first time the player walks into it, in large
##   spaced capitals with a rule under it, fading in and out;
## - the objective, top left, at the start and on Tab (or D-pad up);
## - a thin stamina bar under the middle of the screen while running or
##   getting breath back;
## - a small ring in the middle while aiming over the shoulder (first person
##   has its own dot);
## - the controls, on H, instead of main.gd's line of keys across the top;
## - main.gd's "E open door" prompt, restyled and centred;
## - a black fade for the title screen and the pause menu.

const FONT := "res://assets/feel/fonts/DejaVuSerif.ttf"
## Places, in Godot x and z: name, rect. The first that holds the player wins.
const PLACES := [
	["14 ASHGROVE STREET", Rect2(-0.5, -8.5, 8.8, 17.0)],
	["HALDEN MILLS", Rect2(-44.0, 138.3, 82.0, 45.0)],
	["NORTH RECEIVING", Rect2(-9.5, 120.5, 29.0, 18.0)],
	["THE COUNTY ROAD", Rect2(-3.0, 57.0, 13.0, 63.5)],
	["MILL ROAD", Rect2(-2.0, 20.0, 12.0, 37.0)],
	["ASHGROVE STREET", Rect2(-32.0, 8.0, 72.0, 12.5)],
]
const SUBTITLES := {
	"14 ASHGROVE STREET": "Halden Ridge",
	"ASHGROVE STREET": "Halden Ridge  ·  late October",
	"MILL ROAD": "Towards the mill",
	"THE COUNTY ROAD": "Closed by order of the county",
	"NORTH RECEIVING": "Halden Mills",
	"HALDEN MILLS": "Closed 31 October 1995",
}
const OBJECTIVE := "Find out what happened at the Halden mill."

var feel: GameFeel
var fade: ColorRect
var _place := ""
var _seen := {}
var _card: Control
var _card_title: Label
var _card_sub: Label
var _card_rule: ColorRect
var _card_time := -1.0
var _objective: Control
var _objective_time := -1.0
var _stamina_bar: ProgressBar
var _stamina_alpha := 0.0
var _ring: Control
var _controls: PanelContainer
var _serif: Font


func setup(game_feel: GameFeel) -> void:
	feel = game_feel
	layer = 3
	process_mode = Node.PROCESS_MODE_ALWAYS
	_serif = load(FONT) if ResourceLoader.exists(FONT) else null
	_build()
	# main.gd's line of keys gives way to the H overlay; its prompt is restyled
	var main_hud: Label = feel.main.get("_hud")
	if main_hud:
		main_hud.visible = false
	var prompt: Label = feel.main.get("_prompt")
	if prompt:
		prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		prompt.offset_left = -300
		prompt.offset_right = 300
		prompt.offset_top = -126
		prompt.offset_bottom = -96
		prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prompt.add_theme_font_size_override("font_size", 21)
		prompt.add_theme_color_override("font_color", Color(0.92, 0.9, 0.84))
		prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		prompt.add_theme_constant_override("outline_size", 6)


func _label(text: String, size: int, serif := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if serif and _serif:
		l.add_theme_font_override("font", _serif)
	l.add_theme_color_override("font_color", Color(0.9, 0.88, 0.82))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build() -> void:
	# the place card
	_card = Control.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.modulate.a = 0.0
	add_child(_card)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.offset_left = -500
	box.offset_right = 500
	box.offset_top = 150
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(box)
	_card_title = _label("", 44, true)
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_card_title)
	var rule_box := CenterContainer.new()
	rule_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule_box)
	_card_rule = ColorRect.new()
	_card_rule.color = Color(0.85, 0.8, 0.7, 0.7)
	_card_rule.custom_minimum_size = Vector2(320, 1)
	_card_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule_box.add_child(_card_rule)
	_card_sub = _label("", 18, true)
	_card_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_sub.add_theme_color_override("font_color", Color(0.78, 0.75, 0.68))
	box.add_child(_card_sub)
	# the objective
	_objective = VBoxContainer.new()
	_objective.position = Vector2(48, 44)
	_objective.modulate.a = 0.0
	_objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_objective)
	var head := _label("OBJECTIVE", 13)
	head.add_theme_color_override("font_color", Color(0.75, 0.62, 0.42))
	_objective.add_child(head)
	_objective.add_child(_label(OBJECTIVE, 19, true))
	# stamina
	_stamina_bar = ProgressBar.new()
	_stamina_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_stamina_bar.offset_left = -110
	_stamina_bar.offset_right = 110
	_stamina_bar.offset_top = -62
	_stamina_bar.offset_bottom = -58
	_stamina_bar.show_percentage = false
	_stamina_bar.max_value = 1.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.45)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.86, 0.84, 0.78, 0.85)
	_stamina_bar.add_theme_stylebox_override("background", bg)
	_stamina_bar.add_theme_stylebox_override("fill", fill)
	_stamina_bar.modulate.a = 0.0
	_stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stamina_bar)
	# aiming ring
	_ring = Control.new()
	_ring.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(func() -> void:
		_ring.draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 32, Color(0, 0, 0, 0.45), 3.0, true)
		_ring.draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 32, Color(0.95, 0.94, 0.9, 0.85), 1.5, true)
		_ring.draw_circle(Vector2.ZERO, 1.6, Color(0.95, 0.94, 0.9, 0.9)))
	_ring.visible = false
	add_child(_ring)
	# controls overlay
	_controls = PanelContainer.new()
	_controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_controls.offset_left = -360
	_controls.offset_right = -40
	_controls.offset_top = -220
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.06, 0.78)
	sb.set_content_margin_all(18)
	sb.border_color = Color(0.5, 0.46, 0.38, 0.6)
	sb.set_border_width_all(1)
	_controls.add_theme_stylebox_override("panel", sb)
	_controls.visible = false
	add_child(_controls)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 6)
	_controls.add_child(grid)
	for row in [["W A S D", "move"], ["Shift", "run"], ["Space", "jump"], ["Mouse", "look"], ["E", "use, open, read"],
			["F", "flashlight"], ["V", "first person / over the shoulder"], ["Right mouse", "aim"], ["Left mouse", "fire"],
			["Tab", "objective"], ["Esc", "pause, settings"], ["F1", "graphics Low / High"], ["F2 / F4", "time of day / world"],
			["F6", "free camera"], ["F7", "player to free camera"], ["F10", "Dev Mode"], ["H", "hide this"]]:
		var k := _label(row[0], 15)
		k.add_theme_color_override("font_color", Color(0.95, 0.82, 0.55))
		grid.add_child(k)
		grid.add_child(_label(row[1], 15))
	# the fade
	fade = ColorRect.new()
	fade.color = Color.BLACK
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.modulate.a = 0.0
	add_child(fade)


func show_place(name: String) -> void:
	var spaced := ""
	for c in name:
		spaced += c + " "
	_card_title.text = spaced.strip_edges()           # letter-spaced
	_card_sub.text = SUBTITLES.get(name, "")
	_card_time = 0.0


func show_objective() -> void:
	_objective_time = 0.0


func toggle_controls() -> void:
	_controls.visible = not _controls.visible


## Every physics step with the player's position: a place card on entering a new place.
func update_world(at: Vector3) -> void:
	if GameFeel.is_test_run():
		return                     # checks and screenshots move the camera, not the player
	var place := ""
	for p in PLACES:
		if (p[1] as Rect2).has_point(Vector2(at.x, at.z)):
			place = p[0]
			break
	if place != _place:
		_place = place
		if place != "" and not _seen.has(place) and _card_time < 0.0:
			_seen[place] = true
			show_place(place)


func _process(delta: float) -> void:
	if _card_time >= 0.0:
		_card_time += delta
		var a := clampf(_card_time / 1.2, 0.0, 1.0) * clampf((5.5 - _card_time) / 1.5, 0.0, 1.0)
		_card.modulate.a = a
		_card_rule.custom_minimum_size.x = lerpf(80.0, 360.0, clampf(_card_time / 2.0, 0.0, 1.0))
		if _card_time > 5.5:
			_card_time = -1.0
	if _objective_time >= 0.0:
		_objective_time += delta
		_objective.modulate.a = clampf(_objective_time / 0.8, 0.0, 1.0) * clampf((7.0 - _objective_time) / 1.2, 0.0, 1.0)
		if _objective_time > 7.0:
			_objective_time = -1.0
	var player := feel.player
	if player == null:
		return
	var running := feel.stamina < 0.999
	_stamina_alpha = move_toward(_stamina_alpha, 1.0 if running else 0.0, delta * (3.0 if running else 1.2))
	_stamina_bar.modulate.a = _stamina_alpha
	_stamina_bar.value = feel.stamina
	var aiming: bool = (player.get("force_aim") or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)) \
		and not player.get("first_person") and player.get("rig") != null and feel.player_has_control()
	if aiming != _ring.visible:
		_ring.visible = aiming
		_ring.queue_redraw()


## Fade to black (to = 1) or back (to = 0) over `seconds`.
func fade_to(to: float, seconds: float) -> Tween:
	var t := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(fade, "modulate:a", to, seconds)
	return t
