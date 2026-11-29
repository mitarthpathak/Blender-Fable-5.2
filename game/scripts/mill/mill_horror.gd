class_name MillHorror
extends Node
## What happens in the mill (scripts/mill/mill_interior.gd builds it).
##
## Nothing here can hurt the player. It is all about being watched:
##
## - **The watcher**, a tall thin figure, stands where the player will look up
##   and see it: on the old second floor of the spinning hall at first, later
##   at the end of an aisle or between the looms. It never moves while it is
##   seen. Put the flashlight on it, stare at it, or walk up to it, and it is
##   gone with a sting of sound and the lamps stuttering. Then, somewhere the
##   player is not looking, it is back. A heartbeat rises while it is close.
## - **The second tone.** Walking into the weaving shed sounds the shift horn;
##   the lamps down the aisle come on one after another, hold, and burst; then
##   a loom somewhere starts working by itself. It stops dead when the player
##   comes near.
## - **The dress forms** in the aisle stand with their backs turned. Look away
##   for long enough and they all face you.
## - **The boiler door** is chained. Something on the other side knows the
##   player is there.
## - Reading the foreman's log: the radio dies, and when the player turns
##   round, the watcher is in the office doorway.
## - Between all that: far bangs, steps on the floors above, whispers.

const SEEN_LIT := 0.35          # seconds in the flashlight before it goes
const SEEN_STARE := 1.6         # seconds stared at without a light
const TOO_CLOSE := 6.5

var mi: MillInterior
var watcher: Node3D
var _eyes: StandardMaterial3D
var _state := "standing"        # standing, gone
var _spot := "ledge"
var _seen := 0.0
var _unseen := 0.0
var _gone_timer := 0.0
var _heart: AudioStreamPlayer
var _ambient_timer := 14.0
var _entered_c := false
var _sequence_done := false
var _loom_running := false
var _loom_stopped := false
var _forms_turned := false
var _lineup_unseen := 0.0
var _passed_lineup := false
var _boiler_cool := 0.0
var _stir := 0.0
var _rng := RandomNumberGenerator.new()


func setup(interior: MillInterior) -> void:
	mi = interior
	_rng.seed = 31
	watcher = Node3D.new()
	watcher.name = "Watcher"
	mi.deep_root.add_child(watcher)
	var body := MeshInstance3D.new()
	body.mesh = MillProps.watcher().to_mesh()
	watcher.add_child(body)
	_eyes = StandardMaterial3D.new()
	_eyes.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_eyes.albedo_color = Color(0.95, 0.9, 0.78)
	_eyes.disable_fog = true
	for sx: float in [-0.035, 0.035]:
		var eye := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.007
		s.height = 0.014
		s.radial_segments = 6
		s.rings = 3
		s.material = _eyes
		eye.mesh = s
		eye.position = Vector3(sx + 0.03, 1.95, -0.29)
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		watcher.add_child(eye)
	_place("ledge")
	_heart = AudioStreamPlayer.new()
	_heart.stream = mi._stream("heartbeat", true)
	_heart.bus = "Mill"
	_heart.volume_db = -60.0
	add_child(_heart)


func zone_changed(was: String, now: String) -> void:
	if now == "a" and was == "out" and mi.inside_since < 0.1:
		_after(1.2, func() -> void:
			mi.play_at("rattle", Vector3(3.0, -0.5, 136.9), -6.0)
			var lamp: SpotLight3D = mi.player.get("flashlight") if mi.player else null
			if lamp and not lamp.visible:
				mi.show_hint("It is very dark in here.      F  flashlight", 5.0))
	if now == "deep" and was == "a" and _spot == "ledge" and _state == "standing":
		_after(2.0, func() -> void: mi.play_at("steps_above", Vector3(-8.0, 7.5, 148.0), -2.0))


func note_read(title: String) -> void:
	if title.begins_with("Foreman") and _spot != "office":
		# when the log is put down: the radio dies, the horn, and it is in the doorway
		_pending_office = true


var _pending_office := false


func _process(delta: float) -> void:
	if mi == null or mi.zone == "out":
		_heart.volume_db = move_toward(_heart.volume_db, -60.0, delta * 30.0)
		return
	var cam := mi.get_viewport().get_camera_3d()
	if cam == null or mi.player == null:
		return
	var player_pos := mi.player.global_position
	_ambience(delta, cam)
	_watcher(delta, cam, player_pos)
	if mi.zone == "deep" and cam.global_position.z > 158.5 and not _entered_c:
		_entered_c = true
		_lamp_sequence()
	_loom(player_pos)
	_lineup(delta, cam, player_pos)
	_boiler(delta, player_pos)
	if _pending_office and not mi._reading:
		_pending_office = false
		_office_scare()
	_stir = move_toward(_stir, 0.0, delta * 0.5)
	if mi._sheet_mat:
		mi._sheet_mat.set_shader_parameter("stir", _stir)


func _after(seconds: float, what: Callable) -> void:
	get_tree().create_timer(seconds).timeout.connect(what)


# --- The watcher ------------------------------------------------------------------

func _place(spot: String) -> void:
	_spot = spot
	watcher.transform = mi.watcher_spots.get(spot, Transform3D.IDENTITY)
	watcher.visible = true
	_state = "standing"
	_seen = 0.0
	_unseen = 0.0


## Is `pos` on screen and not behind a wall?
func in_view(cam: Camera3D, pos: Vector3, margin := 0.0) -> bool:
	if cam.is_position_behind(pos):
		return false
	var size := mi.get_viewport().get_visible_rect().size
	var p := cam.unproject_position(pos)
	if p.x < -margin or p.y < -margin or p.x > size.x + margin or p.y > size.y + margin:
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, pos)
	q.collision_mask = 1
	if mi.player:
		q.exclude = [mi.player.get_rid()]
	return mi.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _watcher(delta: float, cam: Camera3D, player_pos: Vector3) -> void:
	var head := watcher.global_position + Vector3(0, 1.85, 0)
	var dist := player_pos.distance_to(watcher.global_position)
	if _state == "standing":
		var seen := in_view(cam, head)
		if seen:
			_unseen = 0.0
			var lamp: SpotLight3D = mi.player.get("flashlight")
			var to := (head - cam.global_position).normalized()
			var ahead := -cam.global_transform.basis.z
			var lit := lamp != null and lamp.visible and to.angle_to(ahead) < deg_to_rad(lamp.spot_angle * 0.8) \
				and cam.global_position.distance_to(head) < lamp.spot_range
			var stared := to.angle_to(ahead) < deg_to_rad(7.0)
			if lit:
				_seen += delta / SEEN_LIT
			elif stared:
				_seen += delta / SEEN_STARE
			if dist < TOO_CLOSE:
				_seen = 1.0
			if _seen >= 1.0:
				_vanish(head, dist)
		else:
			_unseen += delta
			# not looked at for a long while: it moves on, ahead of the player
			if _unseen > 45.0 and mi.zone == "deep" and cam.global_position.z > 157.5:
				_relocate(cam, player_pos)
		var beat := clampf(1.0 - dist / 22.0, 0.0, 1.0) if watcher.visible else 0.0
		_heart.volume_db = move_toward(_heart.volume_db, lerpf(-40.0, -4.0, beat) if beat > 0.0 else -60.0, delta * 20.0)
		if beat > 0.0 and not _heart.playing:
			_heart.play()
	else:
		_heart.volume_db = move_toward(_heart.volume_db, -60.0, delta * 12.0)
		_gone_timer -= delta
		if _gone_timer <= 0.0 and mi.zone == "deep" and cam.global_position.z > 157.5:
			_relocate(cam, player_pos)


func _vanish(head: Vector3, dist: float) -> void:
	watcher.visible = false
	_state = "gone"
	_gone_timer = _rng.randf_range(18.0, 38.0)
	mi.play_flat("stinger", lerpf(-2.0, -12.0, clampf(dist / 30.0, 0.0, 1.0)))
	mi.play_at("whisper_a", head, -6.0)
	_stir = 1.0
	_blink_lamps(1.2)


## Back again, somewhere it is not being looked at, a fair way off.
func _relocate(cam: Camera3D, player_pos: Vector3) -> void:
	var choices: Array = []
	for spot in mi.watcher_spots:
		if spot == "ledge" or spot == _spot and _state == "standing":
			continue
		var t: Transform3D = mi.watcher_spots[spot]
		var d := player_pos.distance_to(t.origin)
		if d < 12.0 or d > 40.0:
			continue
		if in_view(cam, t.origin + Vector3(0, 1.85, 0), 80.0):
			continue
		choices.append(spot)
	if choices.is_empty():
		_gone_timer = 4.0
		return
	var spot: String = choices[_rng.randi_range(0, choices.size() - 1)]
	_place(spot)
	# it faces the player
	var t := watcher.global_transform
	var look := Vector3(player_pos.x, t.origin.y, player_pos.z)
	if look.distance_to(t.origin) > 0.5:
		watcher.look_at(look, Vector3.UP)
		watcher.rotate_object_local(Vector3.UP, PI)


func _blink_lamps(seconds: float) -> void:
	for f in mi.flickers:
		f["scale"] = 0.05
	_after(seconds * 0.3, func() -> void:
		for f in mi.flickers:
			f["scale"] = 1.0)
	_after(seconds * 0.55, func() -> void:
		for f in mi.flickers:
			f["scale"] = 0.1)
	_after(seconds, func() -> void:
		for f in mi.flickers:
			f["scale"] = 1.0)


# --- The second tone ----------------------------------------------------------------

func _lamp_sequence() -> void:
	mi.play_flat("horn", -10.0)
	var lamps := mi.aisle_lamps
	for i in lamps.size():
		_after(2.2 + i * 0.55, func() -> void:
			mi.set_lamp(lamps[i], true)
			mi.play_at("pop", (lamps[i]["light"] as Light3D).global_position, -26.0, 0.5))
	var burst := 2.2 + lamps.size() * 0.55 + 2.6
	for i in lamps.size() - 1:
		_after(burst + i * 0.22, func() -> void:
			mi.set_lamp(lamps[i], false)
			mi.play_at("pop", (lamps[i]["light"] as Light3D).global_position, -4.0, _rng.randf_range(0.9, 1.15)))
	_after(burst + lamps.size() * 0.22 + 0.2, func() -> void:
		mi.play_flat("breaker", -6.0)
		_stir = 0.8
		# the far lamp stays, failing
		var last: Dictionary = lamps[-1]
		mi.flickers.append({"light": last["light"], "mat": last["mat"], "base": last["base"], "emit": last["emit"],
			"seed": 41.0, "kind": "bulb"}))
	_after(burst + 6.0, func() -> void:
		_sequence_done = true
		_loom_running = true
		var loom: AudioStreamPlayer3D = mi.sounds.get("loom")
		if loom:
			loom.play())


func _loom(player_pos: Vector3) -> void:
	var loom: AudioStreamPlayer3D = mi.sounds.get("loom")
	if loom == null:
		return
	if not _loom_running and loom.playing:
		loom.stop()                    # it only starts after the second tone
	if _loom_running and not _loom_stopped and player_pos.distance_to(mi.loom_spot) < 6.0:
		_loom_stopped = true
		_loom_running = false
		loom.stop()
		_after(1.4, func() -> void: mi.play_flat("whisper_b", -14.0))


# --- The dress forms ------------------------------------------------------------------

func _lineup(delta: float, cam: Camera3D, player_pos: Vector3) -> void:
	if _forms_turned or mi.lineup.is_empty():
		return
	if player_pos.z > 172.0 and player_pos.z < 182.5:
		_passed_lineup = true
	if not _passed_lineup:
		return
	var any_seen := false
	for f in mi.lineup:
		if in_view(cam, f.global_position + Vector3(0, 1.4, 0), 40.0):
			any_seen = true
			break
	_lineup_unseen = 0.0 if any_seen else _lineup_unseen + delta
	if _lineup_unseen > 2.5:
		_forms_turned = true
		for f in mi.lineup:
			var look := Vector3(player_pos.x, f.global_position.y, player_pos.z)
			f.look_at(look, Vector3.UP)
			f.rotate_object_local(Vector3.UP, PI)     # their fronts are -z
		mi.play_flat("whisper_a", -10.0)


# --- The boiler door ------------------------------------------------------------------

func _boiler(delta: float, player_pos: Vector3) -> void:
	_boiler_cool -= delta
	if _boiler_cool > 0.0:
		return
	if player_pos.distance_to(mi.boiler_door) < 8.0:
		_boiler_cool = 40.0
		mi.play_at("banging", mi.boiler_door, 2.0)
		for f in mi.flickers:
			if f["kind"] == "pulse":
				f["scale"] = 2.5
		_after(3.0, func() -> void:
			for f in mi.flickers:
				if f["kind"] == "pulse":
					f["scale"] = 1.0)


# --- After the log ----------------------------------------------------------------------

func _office_scare() -> void:
	var radio: AudioStreamPlayer3D = mi.sounds.get("radio")
	if radio and radio.playing:
		radio.stop()
		mi.play_at("pop", mi.radio_pos, -12.0, 0.6)
	_after(0.9, func() -> void:
		mi.play_flat("horn", -16.0)
		_place("office")
		var player_pos := mi.player.global_position
		var look := Vector3(player_pos.x, watcher.global_position.y, player_pos.z)
		watcher.look_at(look, Vector3.UP)
		watcher.rotate_object_local(Vector3.UP, PI))


# --- Ambience ---------------------------------------------------------------------------

func _ambience(delta: float, cam: Camera3D) -> void:
	_ambient_timer -= delta
	if _ambient_timer > 0.0:
		return
	_ambient_timer = _rng.randf_range(11.0, 28.0)
	var at := cam.global_position
	var away := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(14.0, 30.0)
	match _rng.randi_range(0, 5):
		0, 1:
			mi.play_at(["bang_a", "bang_b"][_rng.randi_range(0, 1)], at + away + Vector3(0, 3, 0), -8.0, _rng.randf_range(0.7, 1.0))
		2:
			mi.play_at("steps_above", at + Vector3(away.x * 0.4, 6.0, away.z * 0.4), -6.0)
		3:
			mi.play_flat(["whisper_a", "whisper_b"][_rng.randi_range(0, 1)], -24.0)
		4:
			mi.play_at("chain", at + away * 0.5 + Vector3(0, 4, 0), -10.0)
		5:
			mi.play_at("creak", at + away, -10.0, _rng.randf_range(0.6, 0.9))
