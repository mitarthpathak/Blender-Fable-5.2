class_name PoleFlyers
extends RefCounted
## Old notices stapled to the utility poles (WorldPass.build calls attach()).
## Years of them: a few still whole, most rained to pulp, torn, or gone but
## for a corner under a staple.
##
## - whole sheets with a heading in faded marker (a yard sale, a room to let,
##   firewood, lawn care) and a fringe of tear-off tabs, some of them taken;
## - torn ones: the top half left, a strip, a corner;
## - staples all over each pole at hand height, rusted, many with a scrap
##   of paper still under them.
##
## Sheets sit on the pole's real surface: its radius is measured from the
## ring at the foot of the mesh. Nothing has collision.

const HEADINGS := ["YARD SALE", "ROOM TO LET", "FIREWOOD", "LAWN CARE", "FOR SALE", "PIANO LESSONS",
	"GARAGE SALE", "HANDYMAN", "BAKE SALE", "CAR FOR SALE", "BABYSITTER", "FOUND: KEYS"]
const FADE := 35.0

var rng := RandomNumberGenerator.new()
var k := MillKit.new()
var stats := {"poles": 0, "sheets": 0, "torn": 0, "staples": 0}
var _parent: Node3D


static func attach(wp: WorldPass) -> Dictionary:
	if wp.town == null:
		return {}
	var p := PoleFlyers.new()
	p._parent = wp
	return p.build(wp.town)


func build(town: Node3D) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	rng.seed = 2718
	for n in town.get_children():
		var nm := String(n.name)
		if not (n is MeshInstance3D) or nm.ends_with("transformer"):
			continue
		if nm.begins_with("pole_P") or nm.begins_with("millpole"):
			_pole(n as MeshInstance3D)
	if stats["poles"] > 0:
		SmallProps.finish(k, _parent, "pole_flyers", false, FADE)
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


func _pole(mi: MeshInstance3D) -> void:
	var xf := mi.global_transform
	var box := xf * mi.get_aabb()
	var base := box.position.y
	# the shaft's foot: its centre and radius (a tapered cylinder has
	# vertices only at its ends, so measure the bottom ring)
	var pts: Array[Vector3] = []
	for v: Vector3 in mi.mesh.get_faces():
		var w := xf * v
		if w.y < base + 0.4:
			pts.append(w)
	if pts.size() < 6:
		return
	var c := Vector3.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	var r := 0.0
	for p in pts:
		r = maxf(r, Vector2(p.x - c.x, p.z - c.z).length())
	if r > 0.3:
		return
	r *= 0.95                 # it tapers a little by hand height
	stats["poles"] += 1
	var axis := Vector3(c.x, 0, c.z)
	# staples: the record of every notice that was ever here
	for i in rng.randi_range(25, 45):
		var a := rng.randf() * TAU
		var y := base + rng.randf_range(1.1, 2.2)
		var out := Vector3(cos(a), 0, sin(a))
		var at := axis + Vector3(0, y, 0) + out * (r + 0.002)
		var b := _facing(out) * Basis(Vector3.FORWARD, rng.randf_range(-0.5, 0.5))
		k.obox("sp_rust", Transform3D(b, at), Vector3(0.012, 0.0015, 0.002), Color(0.45, 0.3, 0.2))
		if rng.randf() < 0.45:
			# a scrap of paper still under it
			var scrap := Vector3(rng.randf_range(0.015, 0.05), rng.randf_range(0.015, 0.06), 0.0008)
			k.obox("sp_paper", Transform3D(b * Basis(Vector3.FORWARD, rng.randf_range(-0.6, 0.6)), at - out * 0.0012),
				scrap, _paper())
		stats["staples"] += 1
	# notices
	var used: Array[float] = []
	for i in rng.randi_range(2, 5):
		var a := rng.randf() * TAU
		var clash := false
		for u in used:
			if absf(angle_difference(a, u)) < 0.9:
				clash = true
		if clash:
			continue
		used.append(a)
		var y := base + rng.randf_range(1.35, 1.9)
		var roll := rng.randf()
		if roll < 0.4:
			_sheet(axis, r, a, y)
		else:
			_torn(axis, r, a, y)


## A basis whose +z looks along `out`.
func _facing(out: Vector3) -> Basis:
	return Basis.looking_at(out, Vector3.UP, true)


func _paper() -> Color:
	return [Color(0.86, 0.84, 0.76), Color(0.9, 0.82, 0.55), Color(0.72, 0.8, 0.86), Color(0.88, 0.7, 0.72),
		Color(0.8, 0.86, 0.7)][rng.randi_range(0, 4)] * rng.randf_range(0.7, 0.95)


## A sheet bends round the pole: three panels, the middle one flat on the face.
func _wrap(axis: Vector3, r: float, a: float, y: float, w: float, h: float, col: Color, tilt := 0.0) -> void:
	var span := w / r                      # radians it covers
	var n := 3
	for i in n:
		var aa := a + (float(i) - (n - 1) * 0.5) * span / n
		var out := Vector3(cos(aa), 0, sin(aa))
		var b := _facing(out) * Basis(Vector3.FORWARD, tilt)
		k.obox("sp_paper", Transform3D(b, axis + Vector3(0, y, 0) + out * (r + 0.003)), Vector3(w / n * 1.04, h, 0.0012), col)


func _sheet(axis: Vector3, r: float, a: float, y: float) -> void:
	var w := minf(rng.randf_range(0.2, 0.28), r * 2.4)
	var h := rng.randf_range(0.28, 0.36)
	var col := _paper()
	var tilt := rng.randf_range(-0.08, 0.08)
	_wrap(axis, r, a, y, w, h, col, tilt)
	# tear-off tabs along the bottom, some taken
	var tabs := 6
	for t in tabs:
		if rng.randf() < 0.4:
			continue
		var aa := a + (float(t) - (tabs - 1) * 0.5) * (w / r) / tabs
		var out := Vector3(cos(aa), 0, sin(aa))
		var b := _facing(out) * Basis(Vector3.FORWARD, rng.randf_range(-0.12, 0.12))
		k.obox("sp_paper", Transform3D(b, axis + Vector3(0, y - h * 0.5 - 0.035, 0) + out * (r + 0.0035)),
			Vector3(w / tabs * 0.8, 0.07, 0.0012), col)
	# the heading, in marker gone grey with rain
	var out := Vector3(cos(a), 0, sin(a))
	var label := Label3D.new()
	label.text = HEADINGS[rng.randi_range(0, HEADINGS.size() - 1)]
	label.font_size = 28
	label.pixel_size = 0.0011
	label.outline_size = 0
	label.width = w / 0.0011 * 0.95
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.modulate = Color(0.12, 0.12, 0.16, rng.randf_range(0.45, 0.8))
	label.shaded = true
	label.double_sided = false
	label.transform = Transform3D(_facing(out) * Basis(Vector3.FORWARD, tilt), axis + Vector3(0, y + h * 0.28, 0) + out * (r + 0.006))
	label.visibility_range_end = 14.0
	_parent.add_child(label)
	# the lines under it: smudged bars, not words
	for l in rng.randi_range(3, 6):
		var lw := w * rng.randf_range(0.4, 0.8)
		var ly := y + h * 0.1 - l * 0.035
		k.obox("sp_paper", Transform3D(_facing(out) * Basis(Vector3.FORWARD, tilt), axis + Vector3(0, ly, 0) + out * (r + 0.0045)),
			Vector3(lw, 0.008, 0.0005), Color(0.3, 0.3, 0.35, 1.0).lerp(col, 0.5))
	stats["sheets"] += 1


func _torn(axis: Vector3, r: float, a: float, y: float) -> void:
	var col := _paper() * 0.92
	match rng.randi_range(0, 2):
		0:      # the top half, its lower edge ragged
			var w := minf(rng.randf_range(0.2, 0.26), r * 2.4)
			_wrap(axis, r, a, y + 0.08, w, rng.randf_range(0.08, 0.16), col, rng.randf_range(-0.1, 0.1))
			for i in 4:
				var aa := a + rng.randf_range(-0.4, 0.4) * w / r
				var out := Vector3(cos(aa), 0, sin(aa))
				k.obox("sp_paper", Transform3D(_facing(out) * Basis(Vector3.FORWARD, rng.randf_range(-0.8, 0.8)),
					axis + Vector3(0, y + rng.randf_range(-0.02, 0.02), 0) + out * (r + 0.0028)), Vector3(0.04, 0.03, 0.0012), col)
		1:      # a strip down one side
			_wrap(axis, r, a, y, 0.05, rng.randf_range(0.15, 0.3), col, rng.randf_range(-0.15, 0.15))
		2:      # pulp: a grey wad pasted flat by rain
			_wrap(axis, r, a, y, rng.randf_range(0.08, 0.14), rng.randf_range(0.06, 0.12), col.darkened(0.35), rng.randf_range(-0.5, 0.5))
	stats["torn"] += 1
