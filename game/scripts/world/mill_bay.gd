class_name MillBay
extends RefCounted
## The mill's receiving facade (projects/03-town/tk/mill_road.py
## receiving_yard(): three docks in the north wall, its face at z 136.95), so
## the entrance reads from the approach and a loading bay's purpose reads up
## close (WorldPass.build calls attach() after mill_outside):
##
## - dock 05, the east one, the delivery pickup still backed against it:
##   steel guide channels either side of its roller shutter, the barrel hood
##   over it, the bottom bar with its handle and hasp; moulded rubber dock
##   bumpers on steel plates where the generator hung old tyres, scuffed where
##   tailboards struck; a steel nosing angle along the dock edge, the concrete
##   spalled under it, aggregate and rebar showing, the chips below; hazard
##   stripes worn off where loads were dragged; the dock plate leaning by it;
## - in the yard: the tyre marks of trucks that came through the gate,
##   pulled forward and backed in to the dock, darkest where they turned
##   and braked;
## - the entrance, dock 04 in the middle, where the player goes in: yellow
##   nosing on its steps, two yellow bollards guarding them, a trodden path
##   from the gate, and an enamel RECEIVING plate. Stencilled dock numbers.
## The stack and the water tank (tk/store.py) are left as they are: the
## landmarks seen from the road.

const FACE_Z := 136.95
const Y_YARD := -3.185
const APRON_Z := 135.35              # the docks' front edge (barrier_concrete, 0.73 tall)
const APRON_TOP := Y_YARD + 0.73
const BAY_X := 11.0                  # dock 05
const DOOR_W := 4.0
const DOOR_LO := Y_YARD + 0.68
const DOOR_HI := Y_YARD + 4.2
## The tyre-mark decal's square of the yard (x, z).
## The photos made for the town (game/assets/town/textures/user/): used where
## they are present, the drawn versions otherwise.
const USER := "res://assets/town/textures/user/"
const MARKS := Rect2(-6.0, 121.6, 23.0, 15.3)

var wp: WorldPass
var rng := RandomNumberGenerator.new()
var stats := {}
var root: Node3D
var _acc: PackedFloat32Array           # the tyre marks' rubber, while they are drawn
var _mark_size: Vector2


static func attach(world_pass: WorldPass) -> Dictionary:
	if world_pass.town == null or world_pass.town.get_node_or_null("barrier_mill_receiving") == null:
		return {}
	var b := MillBay.new()
	b.wp = world_pass
	return b.build()


func build() -> Dictionary:
	var t0 := Time.get_ticks_msec()
	rng.seed = 505
	root = Node3D.new()
	root.name = "MillBay"
	wp.add_child(root)
	_cut_tyres()
	_shutter()
	_bumpers()
	_dock_edge()
	_tyre_marks()
	_entrance()
	_signs()
	_photos()
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


# --- Dock 05 -------------------------------------------------------------------------------------

## The generator hung two old tyres on each dock face; dock 05's come off
## for proper bumpers.
func _cut_tyres() -> void:
	var mi := wp.town.get_node("barrier_mill_receiving") as MeshInstance3D
	var boxes := [AABB(Vector3(BAY_X - 2.05, Y_YARD, APRON_Z - 0.1), Vector3(0.35, 0.8, 0.22)),
		AABB(Vector3(BAY_X + 1.7, Y_YARD, APRON_Z - 0.1), Vector3(0.35, 0.8, 0.22))]
	var mesh := ArrayMesh.new()
	var cut := 0
	for si in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			idx = arrays[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			idx = PackedInt32Array(range(verts.size()))
		var kept := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var inside := false
			for box: AABB in boxes:
				if box.has_point(mi.transform * verts[idx[t]]) and box.has_point(mi.transform * verts[idx[t + 1]]) \
						and box.has_point(mi.transform * verts[idx[t + 2]]):
					inside = true
			if inside:
				cut += 1
			else:
				kept.append_array([idx[t], idx[t + 1], idx[t + 2]])
		arrays[Mesh.ARRAY_INDEX] = kept
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(si, mi.mesh.surface_get_material(si))
	mi.mesh = mesh
	stats["tyre_triangles_cut"] = cut


func _shutter() -> void:
	var k := MillKit.new()
	var steel := Color(0.25, 0.28, 0.26)
	var x0 := BAY_X - DOOR_W * 0.5
	var x1 := BAY_X + DOOR_W * 0.5
	# the guide channels: a C section either side, bolted to the brick
	for side: float in [-1.0, 1.0]:
		var xc := (x0 - 0.06) if side < 0 else (x1 + 0.06)
		var xa := xc - 0.07
		var xb := xc + 0.07
		var top := DOOR_HI + 0.05
		k.box("painted", Vector3(xa, DOOR_LO - 0.05, FACE_Z - 0.2), Vector3(xb, top, FACE_Z - 0.17), steel)          # its face
		var inner := xb if side < 0 else xa
		var web := Vector3(inner - 0.012, DOOR_LO - 0.05, FACE_Z - 0.2) if side < 0 else Vector3(inner, DOOR_LO - 0.05, FACE_Z - 0.2)
		k.box("painted", web, web + Vector3(0.012, top - DOOR_LO + 0.05, 0.2), _dim(steel, 0.85))
		var outer := xa if side < 0 else xb - 0.012
		k.box("painted", Vector3(outer, DOOR_LO - 0.05, FACE_Z - 0.2), Vector3(outer + 0.012, top, FACE_Z), _dim(steel, 0.8))
		var y := DOOR_LO + 0.25
		while y < top:
			k.cylinder("iron", Vector3(xc, y, FACE_Z - 0.2), Vector3(0, 0, -0.018), 0.016, 6, MillProps.RUST)
			y += 0.62
	# the barrel hood over the shutter, below the lamp
	var hood_lo := DOOR_HI - 0.32
	k.box("painted", Vector3(x0 - 0.2, hood_lo, FACE_Z - 0.38), Vector3(x1 + 0.2, DOOR_HI + 0.02, FACE_Z - 0.34), _dim(steel, 0.95))
	k.box("painted", Vector3(x0 - 0.2, DOOR_HI - 0.02, FACE_Z - 0.38), Vector3(x1 + 0.2, DOOR_HI + 0.02, FACE_Z), _dim(steel, 0.9))
	for side: float in [x0 - 0.21, x1 + 0.19]:
		k.box("painted", Vector3(side, hood_lo, FACE_Z - 0.38), Vector3(side + 0.02, DOOR_HI + 0.02, FACE_Z), _dim(steel, 0.75))
	# the bottom bar, its handle and the hasp padlocked to an eye in the dock
	var bar_y := DOOR_LO + 0.06
	k.box("painted", Vector3(x0 + 0.1, bar_y, FACE_Z - 0.19), Vector3(x1 - 0.1, bar_y + 0.07, FACE_Z - 0.13), _dim(steel, 0.7))
	for hx: float in [BAY_X - 1.2, BAY_X + 1.2]:
		k.rod("iron", Vector3(hx - 0.09, bar_y + 0.05, FACE_Z - 0.19), Vector3(hx - 0.09, bar_y + 0.05, FACE_Z - 0.27), 0.01, 5, MillProps.RUST)
		k.rod("iron", Vector3(hx - 0.09, bar_y + 0.05, FACE_Z - 0.27), Vector3(hx + 0.09, bar_y + 0.05, FACE_Z - 0.27), 0.01, 5, MillProps.RUST)
		k.rod("iron", Vector3(hx + 0.09, bar_y + 0.05, FACE_Z - 0.27), Vector3(hx + 0.09, bar_y + 0.05, FACE_Z - 0.19), 0.01, 5, MillProps.RUST)
	k.box("iron", Vector3(BAY_X - 0.03, bar_y - 0.1, FACE_Z - 0.21), Vector3(BAY_X + 0.03, bar_y + 0.04, FACE_Z - 0.18), MillProps.RUST)
	k.box("iron", Vector3(BAY_X - 0.035, APRON_TOP, FACE_Z - 0.26), Vector3(BAY_X + 0.035, APRON_TOP + 0.05, FACE_Z - 0.2), MillProps.RUST)
	k.box("painted", Vector3(BAY_X - 0.025, bar_y - 0.17, FACE_Z - 0.24), Vector3(BAY_X + 0.025, bar_y - 0.1, FACE_Z - 0.21), Color(0.55, 0.45, 0.2))
	_build(k, "dock05_shutter")
	stats["shutter"] = 1


## Moulded rubber bumpers, laminated, on steel plates: where the tyres were.
func _bumpers() -> void:
	var k := MillKit.new()
	var rubber := MillKit.new()
	for bx: float in [BAY_X - 1.9, BAY_X + 1.9]:
		var y0 := Y_YARD + 0.18
		var y1 := Y_YARD + 0.66
		k.box("iron", Vector3(bx - 0.17, y0 - 0.03, APRON_Z - 0.012), Vector3(bx + 0.17, y1 + 0.03, APRON_Z), MillProps.RUST)
		for yy: float in [y0 + 0.02, y1 - 0.02]:
			for dx: float in [-0.13, 0.13]:
				k.cylinder("iron", Vector3(bx + dx, yy, APRON_Z - 0.012), Vector3(0, 0, -0.012), 0.012, 6, _dim(MillProps.RUST, 0.8))
		# five laminations, the outer face worn grey where the tailboards hit
		var n := 5
		for i in n:
			var a := y0 + 0.06 + (y1 - y0 - 0.12) * i / n
			var b := y0 + 0.06 + (y1 - y0 - 0.12) * (i + 1) / n - 0.006
			var wear := 1.0 + 0.5 * maxf(0.0, 1.0 - absf(i - 2.5) / 2.5)
			rubber.box("rubber", Vector3(bx - 0.125, a, APRON_Z - 0.125), Vector3(bx + 0.125, b, APRON_Z - 0.012), _dim(Color(0.32, 0.32, 0.32), wear))
		# the steel angles clamping it
		for yy: float in [y0, y1 - 0.04]:
			k.box("painted", Vector3(bx - 0.15, yy, APRON_Z - 0.1), Vector3(bx + 0.15, yy + 0.04, APRON_Z - 0.012), Color(0.3, 0.32, 0.3))
	_build(k, "dock05_bumper_plates")
	_build(rubber, "dock05_bumpers")
	# black rubber scuffed onto the dock face between them, and up the wall
	for i in 6:
		var at := Vector3(BAY_X + rng.randf_range(-1.5, 1.5), Y_YARD + rng.randf_range(0.35, 0.62), APRON_Z)
		_decal(_smudge_texture(i), at, Vector3(0, 0, 1), rng.randf_range(0.3, 0.8), rng.randf_range(0.12, 0.25), 0.8, 0.2)
	stats["bumpers"] = 2


## The dock edge: a steel nosing angle, the concrete spalled under it where
## pallet trucks and tailboards hammered it, hazard stripes mostly worn off.
func _dock_edge() -> void:
	var x0 := BAY_X - 2.5
	var x1 := BAY_X + 2.5
	var k := MillKit.new()
	# the nosing: an angle along the top front edge, one end sprung loose
	k.box("iron", Vector3(x0 + 0.05, APRON_TOP - 0.07, APRON_Z - 0.012), Vector3(x1 - 0.6, APRON_TOP + 0.006, APRON_Z), MillProps.RUST)
	k.box("iron", Vector3(x0 + 0.05, APRON_TOP, APRON_Z - 0.012), Vector3(x1 - 0.6, APRON_TOP + 0.006, APRON_Z + 0.07), MillProps.RUST)
	k.obox("iron", Transform3D(Basis(Vector3.FORWARD, 0.0) * Basis(Vector3.RIGHT, -0.32), Vector3(x1 - 0.32, APRON_TOP - 0.02, APRON_Z - 0.04)),
		Vector3(0.5, 0.07, 0.012), MillProps.RUST)
	# spalls along the edge: the face broken back to aggregate, rebar showing in one
	var spalls := [x0 + 0.6, BAY_X - 0.7, BAY_X + 0.9, x1 - 0.35]
	for i in spalls.size():
		var sx: float = spalls[i]
		var w := rng.randf_range(0.25, 0.55)
		var h := rng.randf_range(0.12, 0.26)
		_decal(_photo_or("concrete_spall.png", _spall_texture(i)), Vector3(sx, APRON_TOP - h * 0.5, APRON_Z), Vector3(0, 0, 1), w, h, 1.0, 0.25)
		_decal(_spall_texture(i + 10, true), Vector3(sx, APRON_TOP, APRON_Z + 0.08), Vector3.DOWN, w * 0.9, 0.16, 0.95, 0.2)
		if i == 2:
			for r in 2:
				k.rod("iron", Vector3(sx - 0.12 + r * 0.2, APRON_TOP - 0.08, APRON_Z + 0.03),
					Vector3(sx - 0.12 + r * 0.2 + rng.randf_range(-0.03, 0.03), APRON_TOP - 0.1, APRON_Z - 0.05), 0.006, 4, MillProps.RUST)
		# the chips, fallen at the foot
		for c in 5:
			var p := Vector3(sx + rng.randf_range(-0.4, 0.4), Y_YARD, APRON_Z - rng.randf_range(0.05, 0.6))
			var s := Vector3(rng.randf_range(0.03, 0.09), rng.randf_range(0.02, 0.05), rng.randf_range(0.03, 0.08))
			k.obox("concrete", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p + Vector3.UP * s.y * 0.45), s, Color(0.74, 0.72, 0.68))
	# the dock plate, a sheet of chequer steel leaning on the wall east of the
	# dock, its lip resting on a timber chock
	k.obox("plate", Transform3D(Basis(Vector3.RIGHT, 0.22), Vector3(x1 + 0.85, Y_YARD + 0.64, FACE_Z - 0.17)),
		Vector3(1.2, 1.25, 0.012), Color(0.7, 0.68, 0.64))
	k.box("plate", Vector3(x1 + 0.25, Y_YARD + 1.24, FACE_Z - 0.06), Vector3(x1 + 1.45, Y_YARD + 1.28, FACE_Z - 0.02), Color(0.6, 0.58, 0.55))
	k.box("wood", Vector3(x1 + 0.3, Y_YARD, FACE_Z - 0.42), Vector3(x1 + 1.4, Y_YARD + 0.06, FACE_Z - 0.28), Color(0.5, 0.44, 0.36))
	_build(k, "dock05_edge")
	# hazard stripes on the dock face, worn away in the middle where loads went over
	_decal(_photo_or("hazard_stripes_worn.png", _hazard_texture()), Vector3(BAY_X, Y_YARD + 0.4, APRON_Z), Vector3(0, 0, 1), x1 - x0 - 0.1, 0.6, 0.85, 0.2)
	stats["spalls"] = spalls.size()


# --- The yard --------------------------------------------------------------------------------------

## Trucks came in at the gate, pulled forward across the yard, and backed in
## a curve to dock 05, the last one still there. The marks cross the open
## yard in front of the entrance, where they are seen from the gate.
func _tyre_marks() -> void:
	var truck := wp.town.find_child("car_mill_delivery", true, false) as Node3D
	var stop := Vector2(BAY_X - 0.1, 134.0)
	if truck:
		var box := _world_aabb(truck)
		stop = Vector2(box.get_center().x, box.end.z - 1.15)
		stats["truck_rear_axle"] = stop
	var w := 1024
	var h := int(w * MARKS.size.y / MARKS.size.x)
	_acc = PackedFloat32Array()             # a member: packed arrays are passed by value
	_acc.resize(w * h)
	_mark_size = Vector2(w, h)
	# Each run: in through the gate, forward and swinging west across the
	# open yard to stop short of dock 03, then back, the rear wheels leading,
	# in a curve east to dock 05. Rubber is darkest where the tyres scrubbed
	# turning on the spot (the change of direction) and braking at the dock.
	for run in 7:
		var strength := 0.75 if run == 0 else rng.randf_range(0.3, 0.55)
		var turn := Vector2(-1.8 + rng.randf_range(-1.2, 1.0), 128.6 + rng.randf_range(-0.8, 0.8))
		var gate := Vector2(3.9 + rng.randf_range(-0.9, 0.9), 121.7)
		var p3 := stop + Vector2(rng.randf_range(-0.22, 0.22), rng.randf_range(-0.5, 0.0) if run > 0 else 0.0)
		# forward: the front wheels lead, the rear ones follow 3.1 m behind
		_track(gate, gate + Vector2(0.4, 3.0), turn + Vector2(3.2, -1.6), turn, strength * 0.45, strength * 0.35)
		# reverse: from the turn, the rear wheels lead east to the dock
		_track(turn, turn + Vector2(4.2, -0.9), Vector2(p3.x - 0.6, 129.2 + rng.randf_range(-0.6, 0.6)), p3,
			strength * 0.7, strength)
		# scrub where it stopped and turned the wheel before backing
		for k in 6:
			var c := turn + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.4, 0.4))
			_stamp(w, h, c, rng.randf_range(0.14, 0.24), strength * 0.6)
	var noise := FastNoiseLite.new()
	noise.seed = 12
	noise.frequency = 0.04
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var a := _acc[y * w + x]
			if a <= 0.0:
				continue
			# black on the yard's dark concrete only reads near opaque: lift the low end
			a = clampf(pow(a, 0.55) * 1.3 * clampf(0.85 + noise.get_noise_2d(x, y) * 0.5, 0.35, 1.0), 0.0, 0.92)
			img.set_pixel(x, y, Color(0.02, 0.019, 0.018, a))
	img.generate_mipmaps()
	var d := Decal.new()
	d.texture_albedo = ImageTexture.create_from_image(img)
	d.size = Vector3(MARKS.size.x, 0.8, MARKS.size.y)
	d.position = Vector3(MARKS.get_center().x, Y_YARD, MARKS.get_center().y)
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 70.0
	d.distance_fade_length = 15.0
	root.add_child(d)
	stats["tyre_runs"] = 7
	var marked := 0
	for v in _acc:
		if v > 0.0:
			marked += 1
	stats["tyre_mark_texels"] = marked
	_acc = PackedFloat32Array()


static func _bezier(a: Vector2, b: Vector2, c: Vector2, d: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return a * u * u * u + b * 3.0 * u * u * t + c * 3.0 * u * t * t + d * t * t * t


## One pass of a truck along a curve (yard x, z): the leading axle's pair of
## wheels on the curve, the trailing pair 3.1 m back along it. `a0` -> `a1`:
## the rubber laid at the start and at the end.
func _track(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, a0: float, a1: float) -> void:
	var w := int(_mark_size.x)
	var h := int(_mark_size.y)
	var prev := p0
	var steps := 180
	for i in steps + 1:
		var t := float(i) / steps
		var p := _bezier(p0, p1, p2, p3, t)
		var dir := (p - prev).normalized() if i > 0 else (p1 - p0).normalized()
		prev = p
		var side := Vector2(-dir.y, dir.x)
		var other := p - dir * 3.1      # the trailing axle: the rear going forward, the front backing
		var a := lerpf(a0, a1, pow(t, 1.4))
		# a haze of rubber and dust over the whole lane, which still reads far
		# off where the mipmaps have averaged the thin tracks away
		if i % 8 == 0:
			_stamp(w, h, p - dir * 1.5, 1.1, a * 0.3)
		for wheel: float in [-0.82, 0.82]:
			_stamp(w, h, p + side * wheel, 0.15, a)
			_stamp(w, h, other + side * wheel * 0.92, 0.13, a * 0.6)


## A tyre's width of rubber at `p` (yard x, z) into the accumulation buffer.
func _stamp(w: int, h: int, p: Vector2, half: float, a: float) -> void:
	var px := (p.x - MARKS.position.x) / MARKS.size.x * w
	var py := (p.y - MARKS.position.y) / MARKS.size.y * h
	var r := half / MARKS.size.x * w
	for y in range(maxi(0, floori(py - r)), mini(h, ceili(py + r) + 1)):
		for x in range(maxi(0, floori(px - r)), mini(w, ceili(px + r) + 1)):
			var d := Vector2(x + 0.5 - px, y + 0.5 - py).length() / maxf(r, 0.5)
			if d < 1.0:
				_acc[y * w + x] = maxf(_acc[y * w + x], a * (1.0 - d * d * 0.5))


func _world_aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var meshes: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		meshes.append(n)
	for m: MeshInstance3D in meshes:
		if m.mesh == null:
			continue
		var b := m.global_transform * m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


# --- The entrance (dock 04) ------------------------------------------------------------------------

func _entrance() -> void:
	var k := MillKit.new()
	var yellow := Color(0.78, 0.6, 0.12)
	# nosing on the three treads (mill_build: z0 = 134.05 + 0.42 s, rise (F - Y_YARD) / 3)
	var rise := (-2.455 - Y_YARD) / 3.0
	for s in 3:
		var z0 := 134.05 + s * 0.42
		var y := Y_YARD + rise * (s + 1)
		k.box("painted", Vector3(2.02, y - 0.002, z0 - 0.003), Vector3(3.98, y + 0.004, z0 + 0.07), _dim(yellow, rng.randf_range(0.8, 1.0)))
		k.box("painted", Vector3(2.02, y - 0.05, z0 - 0.006), Vector3(3.98, y, z0 - 0.002), _dim(yellow, 0.85))
	# two bollards, filled pipe, keeping trucks off the steps
	for bx: float in [1.55, 4.45]:
		k.cylinder("painted", Vector3(bx, Y_YARD, 133.55), Vector3(0, 0.95, 0), 0.085, 10, yellow, true)
		k.lathe("concrete", Vector3(bx, Y_YARD + 0.95, 133.55), [Vector2(0.085, 0.0), Vector2(0.06, 0.04), Vector2(0.0, 0.055)], 10, Color(0.6, 0.58, 0.55))
		for b in 3:
			k.cylinder("iron", Vector3(bx, Y_YARD + 0.05 + b * 0.31, 133.55), Vector3(0, 0.09, 0), 0.087, 10, MillProps.RUST, false)
		k.collider_box(Transform3D(Basis.IDENTITY, Vector3(bx, Y_YARD + 0.5, 133.55)), Vector3(0.18, 1.0, 0.18))
	_build(k, "entrance_steps")
	# the way people walked from the gate to the steps, and the scuffed treads
	var path := [Vector2(3.9, 122.2), Vector2(3.6, 125.5), Vector2(3.2, 128.8), Vector2(3.0, 132.0), Vector2(3.0, 133.6)]
	for i in path.size() - 1:
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var mid := (a + b) * 0.5
		var dir := Vector3(b.x - a.x, 0, b.y - a.y).normalized()
		var dd := wp.decal(USER + "footpath_wear.png" if ResourceLoader.exists(USER + "footpath_wear.png") else "res://assets/town/textures/gen/dirt_footprints.png", Vector3(mid.x, Y_YARD + 0.1, mid.y), Vector3.DOWN,
			0.8, a.distance_to(b) + 0.3, 0.4, Color(0.8, 0.74, 0.66, 0.75), -dir, 50.0)
		dd.reparent(root)


# --- Signs --------------------------------------------------------------------------------------

## Restrained, period: dock numbers stencilled on the brick, and one
## enamel plate by the way in.
func _signs() -> void:
	if _photo_signs():
		return
	for e: Array in [["03", -7.55], ["04", 0.32], ["05", BAY_X - 2.55]]:
		var l := Label3D.new()
		l.text = e[0]
		l.font_size = 128
		l.pixel_size = 0.0034
		l.outline_size = 0
		l.modulate = Color(0.86, 0.84, 0.78, 0.82)
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(e[1], Y_YARD + 2.85, FACE_Z - 0.012)
		l.rotation.y = PI          # facing the yard (-z)
		l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
		root.add_child(l)
	# the enamel plate by the entrance: green, cream letters, chipped at a corner
	var k := MillKit.new()
	var px := 6.25
	var py := Y_YARD + 3.15
	k.box("painted", Vector3(px - 0.55, py - 0.14, FACE_Z - 0.02), Vector3(px + 0.55, py + 0.14, FACE_Z - 0.005), Color(0.12, 0.26, 0.18))
	k.box("painted", Vector3(px - 0.53, py - 0.12, FACE_Z - 0.021), Vector3(px + 0.53, py + 0.12, FACE_Z - 0.02), Color(0.8, 0.76, 0.62))
	k.box("painted", Vector3(px - 0.51, py - 0.1, FACE_Z - 0.022), Vector3(px + 0.51, py + 0.1, FACE_Z - 0.021), Color(0.12, 0.26, 0.18))
	k.box("iron", Vector3(px + 0.42, py + 0.04, FACE_Z - 0.023), Vector3(px + 0.53, py + 0.12, FACE_Z - 0.0215), Color(0.12, 0.1, 0.09))
	_build(k, "entrance_plate", false)
	var t := Label3D.new()
	t.text = "RECEIVING"
	t.font_size = 64
	t.pixel_size = 0.0019
	t.modulate = Color(0.86, 0.82, 0.68)
	t.shaded = true
	t.double_sided = false
	t.position = Vector3(px, py - 0.005, FACE_Z - 0.024)
	t.rotation.y = PI
	root.add_child(t)
	stats["signs"] = 4


# --- Helpers ---------------------------------------------------------------------------------------------

static var _paint: Material

## MillKit's build, with "painted" given a white base so the vertex colours
## are the paint (the mill's own painted steel is tinted green-grey).
func _build(k: MillKit, label: String, shadows := true) -> Array[MeshInstance3D]:
	var out := k.build(root, label, shadows)
	for mi in out:
		if mi.name.ends_with("_painted"):
			if _paint == null:
				_paint = MillKit.material("painted").duplicate()
				(_paint as BaseMaterial3D).albedo_color = Color.WHITE
				(_paint as BaseMaterial3D).vertex_color_is_srgb = true
			mi.material_override = _paint
	return out


static func _dim(c: Color, f: float) -> Color:
	return Color(c.r * f, c.g * f, c.b * f, c.a)


func _decal(tex: Texture2D, at: Vector3, into: Vector3, w: float, h: float, strength: float, depth: float) -> void:
	var d := Decal.new()
	d.texture_albedo = tex
	d.modulate = Color(1, 1, 1, strength)
	d.size = Vector3(w, depth, h)
	var y := -into.normalized()
	var z := Vector3.DOWN if absf(y.y) < 0.9 else Vector3.FORWARD
	var x := y.cross(z).normalized()
	z = x.cross(y).normalized()
	d.transform = Transform3D(Basis(x, y, z), at)
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.normal_fade = 0.4
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 40.0
	d.distance_fade_length = 10.0
	root.add_child(d)


static func _noise_image(w: int, h: int, seed_: int, painter: Callable) -> Texture2D:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = 0.09
	for y in h:
		for x in w:
			img.set_pixel(x, y, painter.call((x + 0.5) / w, (y + 0.5) / h, n.get_noise_2d(x, y)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _smudge_texture(seed_: int) -> Texture2D:
	return _noise_image(64, 32, 40 + seed_, func(u: float, v: float, n: float) -> Color:
		var r := Vector2((u - 0.5) * 2.0, (v - 0.5) * 2.0).length()
		return Color(0.03, 0.03, 0.03, clampf((1.0 - r) * 1.3 + n * 0.6, 0.0, 0.85)))


## Concrete broken back to its aggregate: a dark ragged hollow, a pale rim.
## `flip`: for the decal on the dock top, whose v runs towards the edge.
static func _spall_texture(seed_: int, flip := false) -> Texture2D:
	return _noise_image(64, 32, 60 + seed_, func(u: float, v: float, n: float) -> Color:
		# v = 0 is the dock's front edge: the break is deepest there
		var r := Vector2((u - 0.5) * 2.0, (1.0 - v if flip else v) * 1.4).length() + n * 0.35
		if r < 0.7:
			var g := 0.3 + 0.12 * absf(n * 3.0 - floorf(n * 3.0))
			return Color(g, g * 0.97, g * 0.92, 1.0)
		if r < 0.85:
			return Color(0.72, 0.7, 0.66, 0.9)
		return Color(0, 0, 0, 0))


## Yellow and black stripes at 45 degrees, worn off where loads were dragged.
static func _hazard_texture() -> Texture2D:
	return _noise_image(256, 32, 77, func(u: float, v: float, n: float) -> Color:
		var stripe := fposmod((u * 8.0 * 4.0 + v * 4.0) * 0.5, 1.0) < 0.5
		var wear := 0.55 + n * 0.8 - 0.55 * exp(-pow((u - 0.5) * 3.0, 2.0))
		var a := clampf(wear * 1.6, 0.0, 0.9)
		return (Color(0.72, 0.56, 0.12, a) if stripe else Color(0.06, 0.06, 0.05, a)))


# --- Photos ---------------------------------------------------------------------------------------

static var _photo_cache := {}


static func photo(file: String) -> Texture2D:
	if not ResourceLoader.exists(USER + file):
		return null
	return load(USER + file)


## A decal texture: the photo cut to its painted part, or `fallback`.
static func _photo_or(file: String, fallback: Texture2D, region := Rect2(0, 0, 1, 1)) -> Texture2D:
	var key := "%s|%s" % [file, region]
	if _photo_cache.has(key):
		return _photo_cache[key]
	var t := photo(file)
	if t == null:
		return fallback
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	var r := Rect2i(Vector2i(region.position * Vector2(img.get_size())), Vector2i(region.size * Vector2(img.get_size())))
	img = img.get_region(r)
	var used := img.get_used_rect() if img.detect_alpha() != Image.ALPHA_NONE else Rect2i(Vector2i.ZERO, img.get_size())
	img = img.get_region(used.grow(4).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	img.generate_mipmaps()
	var out := ImageTexture.create_from_image(img)
	_photo_cache[key] = out
	return out


## A surface in world-space triplanar mapping: one tile of the photo every
## `metres`, so it reads at the same scale whatever the mesh's uvs are.
static func photo_material(file: String, metres: float, roughness := 0.85, bump := 2.0) -> Material:
	var key := "m|%s|%s" % [file, metres]
	if _photo_cache.has(key):
		return _photo_cache[key]
	var t := photo(file)
	if t == null:
		return null
	var m := StandardMaterial3D.new()
	m.resource_name = "photo_" + file.get_basename()
	m.albedo_texture = t
	m.normal_enabled = true
	m.normal_texture = PhotoTextures.bump_normal(t, bump)
	m.roughness = roughness
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / metres
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_photo_cache[key] = m
	return m


func _skin(label: String, key: String, file: String, metres: float, roughness := 0.85) -> void:
	var m := photo_material(file, metres, roughness)
	var mi := root.get_node_or_null("%s_%s" % [label, key]) as MeshInstance3D
	if m and mi:
		mi.material_override = m
		stats["photo_surfaces"] = stats.get("photo_surfaces", 0) + 1


## Dock numbers cut from one stencil sheet, and the enamel plate.
func _photo_signs() -> bool:
	if photo("dock_numbers.png") == null or photo("sign_receiving.png") == null:
		return false
	var docks := [["03", -7.55], ["04", 0.32], ["05", BAY_X - 2.55]]
	for i in docks.size():
		var tex := _photo_or("dock_numbers.png", null, Rect2(i / 3.0, 0, 1.0 / 3.0, 1))
		var a := float(tex.get_width()) / tex.get_height()
		_decal(tex, Vector3(docks[i][1], Y_YARD + 2.85, FACE_Z), Vector3(0, 0, 1), 0.5 * a, 0.5, 0.9, 0.3)
	# the enamel plate: the photo on a thin steel backing, on the brick by the way in
	var px := 6.25
	var py := Y_YARD + 3.15
	var w := 0.84
	var h := w / 1.5
	var back := MillKit.new()
	back.box("iron", Vector3(px - w * 0.5, py - h * 0.5, FACE_Z - 0.012), Vector3(px + w * 0.5, py + h * 0.5, FACE_Z - 0.002), Color(0.2, 0.2, 0.2))
	back.build(root, "entrance_plate", false)
	var q := MeshInstance3D.new()
	q.name = "entrance_plate_face"
	var qm := QuadMesh.new()
	qm.size = Vector2(w, h)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = photo("sign_receiving.png")
	m.roughness = 0.35
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	q.material_override = m
	q.position = Vector3(px, py, FACE_Z - 0.013)
	q.rotation.y = PI                 # facing the yard (-z)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(q)
	stats["signs"] = 4
	stats["photo_signs"] = true
	return true


## The user's photos on dock 05 and the yard: rubber, painted and chequer
## steel, the yard's slabs and the docks' concrete, and the stains the work
## left (oil under the truck, rust under the bolts, the broken downpipe).
func _photos() -> void:
	_skin("dock05_bumpers", "rubber", "dock_bumper_rubber.png", 0.5, 0.8)
	_skin("dock05_shutter", "painted", "steel_painted_green.png", 1.2, 0.7)
	_skin("dock05_edge", "plate", "chequer_plate.png", 0.6, 0.55)
	_skin("entrance_steps", "painted", "bollard_yellow.png", 0.8, 0.6)
	# the yard's slabs and the docks' concrete
	var yard_mat := photo_material("mill_yard_concrete.png", 3.0, 0.9, 1.5)
	var yard := wp.town.get_node_or_null("ground_mill_yard") as MeshInstance3D
	if yard and yard_mat:
		for i in yard.mesh.get_surface_count():
			var m := yard.mesh.surface_get_material(i)
			if m and m.resource_name == "concrete_yard":
				yard.set_surface_override_material(i, yard_mat)
				stats["photo_surfaces"] = stats.get("photo_surfaces", 0) + 1
	var apron_mat := photo_material("dock_apron_concrete.png", 1.4, 0.9)
	var shed := wp.town.get_node_or_null("barrier_mill_receiving") as MeshInstance3D
	if shed and apron_mat:
		for i in shed.mesh.get_surface_count():
			var m := shed.mesh.surface_get_material(i)
			if m and m.resource_name.begins_with("barrier_concrete"):
				shed.set_surface_override_material(i, apron_mat)
				stats["photo_surfaces"] = stats.get("photo_surfaces", 0) + 1
	# oil where the truck has stood, and where the trucks before it stood
	var oil := _photo_or("oil_stain_patch.png", null)
	if oil:
		var stop: Vector2 = stats.get("truck_rear_axle", Vector2(BAY_X, 134.0))
		_decal(oil, Vector3(stop.x + 0.3, Y_YARD, stop.y - 2.0), Vector3.DOWN, 1.6, 1.3, 0.85, 0.4)
		_decal(oil, Vector3(-5.0, Y_YARD, 133.2), Vector3.DOWN, 1.2, 1.0, 0.6, 0.4)
	# rust run down from the bumper plates' bolts
	var rust := _photo_or("rust_streak.png", null)
	if rust:
		for bx: float in [BAY_X - 1.9, BAY_X + 1.9]:
			for dx: float in [-0.13, 0.13]:
				_decal(rust, Vector3(bx + dx, Y_YARD + 0.08, APRON_Z), Vector3(0, 0, 1), 0.07, 0.24, 0.8, 0.1)
	# the broken downpipe (x 7.15, its foot gone at 1.6 m): the wall below it is soaked
	var damp := _photo_or("brick_water_stain.png", null)
	if damp:
		_decal(damp, Vector3(7.15, Y_YARD + 0.85, FACE_Z), Vector3(0, 0, 1), 0.9, 1.7, 0.9, 0.4)
	stats["photos"] = true
