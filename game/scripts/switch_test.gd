class_name SwitchTest
extends Node
## `-- --switch-selftest`: flips everything the player can flip while the game
## runs, fast and in random order: the time (F2), the weather, the quality
## (F1), the brightness, the clock, the free camera (F6), the World menu (F4)
## and the pause menu (Esc). Many land in the middle of a cross-fade. Then it
## settles on one look and checks the game came back whole: the look reached,
## the player's camera current, the player where they stood, the quality's
## settings in place, no menu left open and no nodes left behind.
## Prints TEST lines and quits; needs no rendering.

const STEPS := 300

var looks: LightingPresets
var main: Node
var ok := true


static func run(presets: LightingPresets) -> void:
	var t := SwitchTest.new()
	t.name = "SwitchTest"
	t.looks = presets
	t.main = presets.main
	t.process_mode = Node.PROCESS_MODE_ALWAYS     # keeps going while the pause menu holds the game
	presets.add_child(t)
	t._run.call_deferred()


func _check(label: String, good: bool, detail := "") -> void:
	ok = ok and good
	print("TEST switch: %s%s: %s" % [label, (" (" + detail + ")") if detail != "" else "", "PASS" if good else "FAIL"])


func _run() -> void:
	looks._no_save = true
	looks.set_frozen(true, false)
	# the physics props drop in one a frame after load: wait until they are all in
	var count := -1
	var still := 0
	while still < 60:
		await get_tree().physics_frame
		var n := get_tree().get_node_count()
		still = still + 1 if n == count else 0
		count = n
	var player := main.get("player") as CharacterBody3D
	var stood := player.global_position
	var nodes_before := get_tree().get_node_count()
	var feel := main.get_node_or_null("GameFeel")
	var menu: Node = feel.get("menu") if feel else null
	var rng := RandomNumberGenerator.new()
	rng.seed = 2611
	var counts := {}
	for step in STEPS:
		var what := rng.randi_range(0, 8)
		match what:
			0, 1:
				looks.set_time(LightingPresets.TIMES[rng.randi_range(0, 5)], false)
				counts["time"] = counts.get("time", 0) + 1
			2, 3:
				looks.set_weather(LightingPresets.WEATHER_CHOICES[rng.randi_range(0, 2)], false)
				counts["weather"] = counts.get("weather", 0) + 1
			4:
				main.call("set_quality", "low" if main.get("quality") == "high" else "high")
				counts["quality"] = counts.get("quality", 0) + 1
			5:
				looks.set_brightness(rng.randf_range(0.5, 1.6), false)
				counts["brightness"] = counts.get("brightness", 0) + 1
			6:
				looks.toggle_free_camera()
				counts["free camera"] = counts.get("free camera", 0) + 1
			7:
				looks.toggle_panel()
				counts["world menu"] = counts.get("world menu", 0) + 1
			8:
				if menu and not get_tree().paused:
					menu.call("open_pause")
				elif menu:
					menu.call("resume")
				counts["pause"] = counts.get("pause", 0) + 1
		for i in rng.randi_range(0, 6):
			await get_tree().process_frame
	print("TEST switch: %d switches: %s" % [STEPS, counts])

	# put everything back the way a player would: menus shut, back to the player
	if menu and get_tree().paused:
		menu.call("resume")
	if looks.free_camera:
		looks.toggle_free_camera()
	if looks._panel.visible:
		looks.toggle_panel()
	main.call("set_quality", "high")
	looks.set_brightness(1.0, false)
	looks.set_time(10.0, false)
	looks.set_weather("clear", false)
	var deadline := Time.get_ticks_msec() + int(LightingPresets.FADE_SECONDS * 1000.0) + 4000
	while Time.get_ticks_msec() < deadline and looks._fade < 1.0:
		await get_tree().process_frame
	for i in 30:
		await get_tree().physics_frame

	var want: LightingPreset = looks.presets["1000_clear"]
	var key := main.get("moon") as DirectionalLight3D
	var energy := want.outdoor_key_energy if looks.outdoor else want.key_energy
	_check("the last look (10:00 Sunny) is reached and held", looks._shown == want and looks._fade >= 1.0
		and is_equal_approx(key.light_energy, energy), "key %.2f, want %.2f" % [key.light_energy, energy])
	var cam := get_viewport().get_camera_3d()
	_check("the player's own camera is current", cam != null and cam == player.get("camera"))
	_check("no free camera left behind", looks.free_camera == null and main.get_node_or_null("FreeCamera") == null)
	_check("menus shut, game running", not looks._panel.visible and not get_tree().paused
		and not bool(player.get("input_locked")))
	_check("the player moves again", player.is_physics_processing() and player.is_processing_unhandled_input())
	var env := (main.get("world_env") as WorldEnvironment).environment
	_check("High's settings in place", env.volumetric_fog_enabled and env.ssr_enabled
		and is_equal_approx(get_viewport().scaling_3d_scale, 1.0))
	# the town and the wood follow the quality a frame later, by themselves
	var behind: Array[String] = []
	var followers := 0
	for n in get_tree().root.find_children("*", "Node", true, false):
		if n is WorldSurround or n.get_script() == preload("res://scripts/town.gd"):
			followers += 1
			if String(n.get("_quality")) != "high":
				behind.append("%s on %s" % [n.name, n.get("_quality")])
	_check("the town and the wood follow the quality", behind.is_empty(),
		"%d checked%s" % [followers, (", behind: " + ", ".join(behind)) if behind else ""])
	var moved := player.global_position.distance_to(stood)
	_check("the player stayed where they stood", moved < 0.3, "moved %.2f m" % moved)
	var nodes_after := get_tree().get_node_count()
	_check("no nodes left behind", nodes_after <= nodes_before + 5, "%d before, %d after" % [nodes_before, nodes_after])
	print("TEST switch-selftest passed: ", ok)
	get_tree().quit()
