class_name HuntingStands
extends RefCounted
## What hunters left in the wood (WorldSurround calls build()):
##
## - two wooden stands at the wood's edge, looking out over the road and the
##   town: four posts, a platform at 3.4 m, rails, a ladder with a rung gone,
##   a tin roof half off, a rusted folding chair up top;
## - old boards nailed to the trees nearest the walls, the paint flaking:
##   PRIVATE LAND, NO HUNTING, KEEP OUT.
##
## The stands are MillKit parts (planks, rusted tin); the boards are plywood
## with the words painted on in Label3D. Nothing has collision.

const STANDS := [Vector2(-16.0, 84.0), Vector2(-14.0, -30.0)]
const WORDS := ["PRIVATE LAND", "NO HUNTING", "KEEP OUT", "NO TRESPASSING", "POSTED"]

var s: WorldSurround
var rng := RandomNumberGenerator.new()
var k := MillKit.new()
var stats := {"stands": 0, "boards": 0}


func _init(surround: WorldSurround) -> void:
	s = surround
	rng.seed = 4545


func build() -> Dictionary:
	for p: Vector2 in STANDS:
		var at := s.spot(p)
		if at != Vector3.INF and s.play_distance(p) > 6.0:
			_stand(at, _facing(p))
			stats["stands"] += 1
	_boards()
	var nodes := k.build(s, "hunting", true)
	for n in nodes:
		n.visibility_range_end = 90.0
	return stats


## The direction from p towards the nearest walkable place.
func _facing(p: Vector2) -> Vector3:
	var best := Vector2.ZERO
	var far := INF
	for a in 16:
		var d := Vector2.from_angle(a * TAU / 16.0)
		var dist := s.play_distance(p + d * 3.0)
		if dist < far:
			far = dist
			best = d
	return Vector3(best.x, 0, best.y)


func _stand(at: Vector3, face: Vector3) -> void:
	var yaw := atan2(face.x, face.z)
	var b := Basis(Vector3.UP, yaw)
	var wood := Color(0.48, 0.42, 0.36)
	var h := 3.4
	var half := 0.7
	# four posts, splayed a little
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var top := at + b * Vector3(sx * half, h + 1.1, sz * half)
			var foot := at + b * Vector3(sx * (half + 0.35), -0.2, sz * (half + 0.35))
			_beam(foot, top, 0.11, wood)
	# cross braces
	for sx: float in [-1.0, 1.0]:
		_beam(at + b * Vector3(sx * (half + 0.3), 0.3, -half - 0.3), at + b * Vector3(sx * half, h - 0.2, half), 0.06, wood * 0.9)
	# the platform and its rails
	k.obox("plywood", Transform3D(b, at + b * Vector3(0, h, 0)), Vector3(half * 2 + 0.3, 0.08, half * 2 + 0.3), wood)
	for rail_y: float in [h + 0.5, h + 0.95]:
		for side in 3:
			var a: Vector3 = [Vector3(-half, rail_y, half), Vector3(half, rail_y, half), Vector3(-half, rail_y, -half)][side]
			var c: Vector3 = [Vector3(half, rail_y, half), Vector3(half, rail_y, -half), Vector3(-half, rail_y, half)][side]
			_beam(at + b * a, at + b * c, 0.04, wood * 1.05)
	# the ladder up the back, a rung missing
	var lx := [-0.25, 0.25]
	var lb := at + b * Vector3(0, 0, -half - 1.2)
	var lt := at + b * Vector3(0, h, -half)
	for x: float in lx:
		_beam(lb + b * Vector3(x, 0, 0), lt + b * Vector3(x, 0, 0), 0.04, wood)
	var gone := rng.randi_range(2, 6)
	for i in 10:
		if i == gone:
			continue
		var t := (i + 0.5) / 10.0
		var c := lb.lerp(lt, t)
		_beam(c + b * Vector3(-0.27, 0, 0), c + b * Vector3(0.27, 0, 0), 0.025, wood * 0.95)
	# a tin roof, one sheet slid half off
	var roof := Transform3D(b * Basis(Vector3.RIGHT, 0.25), at + b * Vector3(0, h + 1.15, 0))
	k.obox("tin", roof, Vector3(half * 2 + 0.4, 0.02, half * 2 + 0.3), Color(0.7, 0.62, 0.55))
	k.obox("tin", Transform3D(b * Basis(Vector3.FORWARD, 0.5) * Basis(Vector3.RIGHT, 0.25), at + b * Vector3(half + 0.4, h + 0.75, 0.1)),
		Vector3(0.9, 0.02, half * 2 + 0.2), Color(0.66, 0.55, 0.48))
	# a folding chair left up top, rusted
	var chair := at + b * Vector3(0.1, h + 0.04, -0.1)
	var cb := b * Basis(Vector3.UP, rng.randf_range(-0.4, 0.4))
	k.obox("iron", Transform3D(cb, chair + cb * Vector3(0, 0.44, 0)), Vector3(0.42, 0.03, 0.4), Color(0.55, 0.4, 0.3))
	k.obox("iron", Transform3D(cb * Basis(Vector3.RIGHT, -0.15), chair + cb * Vector3(0, 0.7, -0.2)), Vector3(0.42, 0.4, 0.03), Color(0.55, 0.4, 0.3))
	for sx: float in [-0.19, 0.19]:
		_beam(chair + cb * Vector3(sx, 0, 0.18), chair + cb * Vector3(sx, 0.9, -0.22), 0.012, Color(0.4, 0.3, 0.25))
		_beam(chair + cb * Vector3(sx, 0, -0.18), chair + cb * Vector3(sx, 0.44, 0.15), 0.012, Color(0.4, 0.3, 0.25))


func _beam(a: Vector3, b: Vector3, r: float, c: Color) -> void:
	var d := b - a
	var len := d.length()
	var y := d / len
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	k.obox("plywood", Transform3D(Basis(x, y, z), (a + b) * 0.5), Vector3(r * 2.0, len, r * 2.0), c)


## Boards nailed to the trees nearest the walls, facing the walls.
func _boards() -> void:
	var font_col := [Color(0.55, 0.12, 0.08), Color(0.1, 0.1, 0.1), Color(0.75, 0.55, 0.1)]
	for xf: Transform3D in s.tree_xforms:
		var o := xf.origin
		var d := s.play_distance(Vector2(o.x, o.z))
		if d > 14.0 or rng.randf() > 0.16:
			continue
		var face := _facing(Vector2(o.x, o.z))
		var yaw := atan2(face.x, face.z) + rng.randf_range(-0.2, 0.2)
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, rng.randf_range(-0.12, 0.12))
		var at := o + Vector3(0, rng.randf_range(1.5, 1.9), 0) + Vector3(face.x, 0, face.z) * 0.26
		var white := Color(0.85, 0.82, 0.74) * rng.randf_range(0.7, 1.0)
		k.obox("plywood", Transform3D(b, at), Vector3(0.62, 0.36, 0.02), white)
		var label := Label3D.new()
		label.text = WORDS[rng.randi_range(0, WORDS.size() - 1)]
		label.font_size = 40
		label.pixel_size = 0.0028
		label.outline_size = 0
		label.modulate = font_col[rng.randi_range(0, font_col.size() - 1)] * Color(1, 1, 1, 0.85)
		label.shaded = true
		label.double_sided = false
		label.width = 200.0
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
		label.transform = Transform3D(b, at + b * Vector3(0, 0, 0.012))
		label.visibility_range_end = 40.0
		s.add_child(label)
		stats["boards"] += 1
