class_name MillWing
extends RefCounted
## The mill's east wing: two floors of the old works infirmary and offices,
## built in the space east of the spinning hall, inside the mill's outer walls
## (x 20..37.4, z 138.6..156.7). MillBuild.build calls build().
##
## Ground floor (y F):
##   lobby      x 20..37.4    z 138.6..146.2   reception counter, waiting rows, windows S and E
##   exam 1/2   x 20..25 / 29.6..33   z 146.4..150.6, a hall between them open to the lobby
##   corridor   x 20..33      z 150.8..153.0   in from the spinning hall (its east wall)
##   vestibule  x 20..24      z 153.2..156.7   out into the weaving shed (its south wall)
##   ward       x 24.2..33    z 153.2..156.7   four beds and their curtains
##   stairwell  x 33.2..37.4  z 146.4..156.7   one flight, rising south, from z 155.6 to 149.2
## Upper floor (y U):
##   training room  x 20..33      z 138.6..146.2  benches of instruments, tables, chairs,
##                                                curtained windows, ceiling fans
##   office         x 33.2..37.4  z 138.6..146.2
##   corridor       x 20..33.2    z 146.4..148.6, on to the landing over the flight
##   records        x 20..26.4    z 148.8..156.7
##   staff room     x 26.6..33    z 148.8..156.7
##
## Lit by ceiling tubes (a few failing, all in the mill's flicker list so the
## horror's dimming takes them too) and by daylight through the windows, which
## follows the time of day (MillInterior.window_lights).

const F := MillBuild.F
const X0 := 20.0
const X1 := 37.4
const Z0 := 138.6
const Z1 := 156.7
const G_TOP := F + 3.5            # the ground floor's ceiling
const U := G_TOP + 0.3            # the upper floor
const U_TOP := U + 3.3            # the upper floor's ceiling
const DADO := 1.15                # teal paint up to here, cream above
const DOOR_H := 2.25
const STAIR := Rect2(35.2, 149.2, 2.0, 6.4)   # the flight: x, z of its top, width, run (to z 155.6)
const TUBE := Color(0.86, 0.96, 0.92)
const DAY := Color(1.0, 0.95, 0.86)
const DAY_COOL := Color(0.74, 0.84, 1.0)  # the cooler light through the lobby's opened windows
## The lobby windows (centre x, south wall) whose curtains stand further open.
const OPENED_WINDOWS := [22.5, 25.7]
## The reception desk behind the counter (MillWing._lobby): its top's centre,
## and the two ceiling tubes nearest it. KEY_TUBE is the desk's light: steady,
## a little brighter, with a soft spot aimed down across the desktop and the
## chair beside it. DIM_TUBE, over the floor between the doorway and the
## counter, is turned down so it does not compete.
const DESK_TOP := Vector3(31.2, F + 0.76, 141.85)
const KEY_TUBE := Vector2(31.2, 143.6)
## The reception desk's top (x and z), its chair, and the patient log on it.
const DESK_LO := Vector2(29.8, 141.5)
const DESK_HI := Vector2(32.55, 142.2)
const DESK_CHAIR := Vector3(31.2, F, 142.62)
const LOG_BOOK := Vector3(31.15, F + 0.76, 141.84)
const DIM_TUBE := Vector2(27.6, 141.2)
const CREAM := Color(0.86, 0.85, 0.8)
const WOOD_TOP := Color(0.62, 0.44, 0.28)
## Material keys for the ward's bedding (MillKit).
const MATTRESS_KEY := "fabric"
const PILLOW_KEY := "cotton"
const BLANKET_KEY := "linen"
## The ward bed nearest the door (its head against the north wall), its
## locker, and the privacy curtain between it and the next bed.
const WARD_HERO := 1

## Windows: [yaw facing in, centre along the wall, floor y, width]. South wall
## (inner face z 138.6, facing +z) and east wall (inner face x 37.4, facing -x).
const WINDOWS := [
	[0.0, 22.5, F, 1.8], [0.0, 25.7, F, 1.8], [0.0, 30.7, F, 1.8],          # lobby
	[-PI / 2.0, 140.5, F, 1.8], [-PI / 2.0, 144.3, F, 1.8],                    # lobby, east
	[0.0, 22.5, U, 2.2], [0.0, 26.5, U, 2.2], [0.0, 30.5, U, 2.2],            # training room
	[0.0, 35.4, U, 2.0], [-PI / 2.0, 141.0, U, 1.8], [-PI / 2.0, 144.5, U, 1.8],   # office
	[-PI / 2.0, 153.0, U, 1.8],                                                # over the stairs
]


static func build(mi: MillInterior, parent: Node3D) -> void:
	var t0 := Time.get_ticks_msec()
	var root := Node3D.new()
	root.name = "EastWing"
	parent.add_child(root)
	var k := MillKit.new()
	_shell(k)
	_walls(k)
	_stairs(k, root)
	var f := MillKit.new()
	for w: Array in WINDOWS:
		_window(mi, k, f, root, w[0], w[1], w[2], w[3])
	_lobby(f)
	_exam_rooms(f)
	_ward(f)
	_corridors(f)
	_training_room(f)
	_office(f)
	_records(f)
	_staff_room(f)
	k.build(root, "wing")
	f.build(root, "wing_things")
	_lights(mi, root)
	_signs(mi, root)
	MillWingDetail.build(mi, root)      # doors, fittings, clutter, stains (mill_wing_detail.gd)
	MillRoomClutter.build(mi, root)     # small things on every desk, bed and floor (mill_room_clutter.gd)
	print("mill east wing built in %d ms" % (Time.get_ticks_msec() - t0))


# --- Structure ------------------------------------------------------------------------

## A wall painted like the infirmary's: teal to dado height, cream above.
static func wall2(k: MillKit, along_x: bool, a0: float, a1: float, t0: float, t1: float, y0: float, y1: float,
		holes: Array = [], matte := false) -> void:
	MillBuild.wall(k, along_x, a0, a1, t0, t1, y0, y0 + DADO, holes, "room_teal" if matte else "wall_teal", Color.WHITE, 0.25)
	MillBuild.wall(k, along_x, a0, a1, t0, t1, y0 + DADO, y1, holes, "room_cream" if matte else "wall_cream", Color.WHITE, 0.0)


## A wall with one face in the reception office or the ward: built as two
## leaves, the one facing the room (its t0 face when `room_at_t0`, else its t1
## face) in the rooms' flat paint, the other in the wing's own, so the corridor
## or stairwell beyond keeps its look. Only the holes that fall within a0..a1
## are cut.
static func room_wall(k: MillKit, along_x: bool, a0: float, a1: float, t0: float, t1: float, y0: float, y1: float,
		holes: Array, room_at_t0: bool) -> void:
	var cut: Array = []
	for h: Rect2 in holes:
		if h.position.x >= a0 and h.end.x <= a1:
			cut.append(h)
	var tm := (t0 + t1) * 0.5
	wall2(k, along_x, a0, a1, t0, tm, y0, y1, cut, room_at_t0)
	wall2(k, along_x, a0, a1, tm, t1, y0, y1, cut, not room_at_t0)


static func _window_holes(floor_y: float, south: bool) -> Array:
	var out: Array = []
	for w: Array in WINDOWS:
		if float(w[2]) != floor_y or (float(w[0]) == 0.0) != south:
			continue
		var width: float = w[3]
		out.append(Rect2(float(w[1]) - width * 0.5, floor_y + 1.0, width, 1.7))
	return out


static func _shell(k: MillKit) -> void:
	k.box("tile", Vector3(X0, F - 0.3, Z0), Vector3(X1, F, Z1), Color.WHITE, true, "-y")
	# the floor between, with the stairwell open over the flight
	for r: Rect2 in [Rect2(X0, Z0, STAIR.position.x - X0, Z1 - Z0), Rect2(STAIR.position.x, Z0, X1 - STAIR.position.x, STAIR.position.y - Z0)]:
		k.box("ceiling", Vector3(r.position.x, G_TOP, r.position.y), Vector3(r.end.x, U - 0.03, r.end.y), Color.WHITE, true, "+y")
		k.box("tile", Vector3(r.position.x, U - 0.03, r.position.y), Vector3(r.end.x, U, r.end.y), Color.WHITE, true, "-y")
	k.box("ceiling", Vector3(X0, U_TOP, Z0), Vector3(X1, U_TOP + 0.25, Z1), Color.WHITE, false, "+y")
	# outer walls: south (the facade side) and east, with their windows
	# the ground floor's south and east walls face the reception office (the lobby)
	room_wall(k, true, X0 - 0.3, X1 + 0.3, Z0 - 0.3, Z0, F, G_TOP, _window_holes(F, true), false)
	room_wall(k, false, Z0, 146.2, X1, X1 + 0.3, F, G_TOP, _window_holes(F, false), true)
	wall2(k, false, 146.2, Z1, X1, X1 + 0.3, F, G_TOP)
	wall2(k, true, X0 - 0.3, X1 + 0.3, Z0 - 0.3, Z0, U, U_TOP, _window_holes(U, true))
	wall2(k, false, Z0, Z1, X1, X1 + 0.3, U, U_TOP, _window_holes(U, false))
	for band: Array in [[G_TOP, U], [U_TOP, U_TOP + 0.25]]:
		MillBuild.wall(k, true, X0 - 0.3, X1 + 0.3, Z0 - 0.3, Z0, band[0], band[1], [], "wall_cream", Color.WHITE, 0.0)
		MillBuild.wall(k, false, Z0, Z1, X1, X1 + 0.3, band[0], band[1], [], "wall_cream", Color.WHITE, 0.0)
	# west: a wall beside the receiving bay, then a lining over the spinning hall's
	# brick with the door through it; north: a lining over the weaving shed's wall
	room_wall(k, false, Z0, 142.7, X0 - 0.3, X0, F, G_TOP, [], false)
	MillBuild.wall(k, false, Z0, 142.7, X0 - 0.3, X0, G_TOP, U, [], "wall_cream", Color.WHITE, 0.0)
	wall2(k, false, Z0, 142.7, X0 - 0.3, X0, U, U_TOP)
	var wb := MillGuide.WING_DOOR_B
	wall2(k, false, 142.7, 146.2, X0, X0 + 0.06, F, G_TOP, [], true)
	wall2(k, false, 146.2, Z1, X0, X0 + 0.06, F, G_TOP, [wb])
	wall2(k, false, 142.7, Z1, X0, X0 + 0.06, U, U_TOP)
	var wc := MillGuide.WING_DOOR_C
	# the north lining: its run along the ward in the ward's paint
	wall2(k, true, X0, 24.2, Z1 - 0.06, Z1, F, G_TOP, [wc])
	wall2(k, true, 24.2, 33.0, Z1 - 0.06, Z1, F, G_TOP, [], true)
	wall2(k, true, 33.0, X1, Z1 - 0.06, Z1, F, G_TOP)
	wall2(k, true, X0, X1, Z1 - 0.06, Z1, U, U_TOP)


static func _walls(k: MillKit) -> void:
	# ground floor
	room_wall(k, true, X0, X1, 146.2, 146.4, F, G_TOP, [Rect2(25.2, F, 4.2, 2.8), Rect2(33.5, F, 1.4, DOOR_H)], true)
	wall2(k, false, 146.4, 150.6, 25.0, 25.2, F, G_TOP)
	wall2(k, false, 146.4, 150.6, 29.4, 29.6, F, G_TOP)
	wall2(k, true, X0, 25.2, 150.6, 150.8, F, G_TOP, [Rect2(22.0, F, 1.2, DOOR_H)])
	wall2(k, true, 29.4, 33.0, 150.6, 150.8, F, G_TOP, [Rect2(31.0, F, 1.2, DOOR_H)])
	wall2(k, false, 146.4, 153.2, 33.0, 33.2, F, G_TOP, [Rect2(151.1, F, 1.6, DOOR_H)])
	# the ward's three inner walls
	room_wall(k, false, 153.2, Z1, 33.0, 33.2, F, G_TOP, [], true)
	room_wall(k, true, 24.2, 33.0, 153.0, 153.2, F, G_TOP, [Rect2(27.0, F, 1.4, DOOR_H)], false)
	room_wall(k, false, 153.0, Z1, 24.0, 24.2, F, G_TOP, [], false)
	# the stairwell: a wall along the flight, so nobody walks in under it
	wall2(k, false, 146.4, STAIR.end.y, STAIR.position.x - 0.2, STAIR.position.x, F, G_TOP)
	# upper floor
	wall2(k, true, X0, X1, 146.2, 146.4, U, U_TOP, [Rect2(30.6, U, 1.2, DOOR_H), Rect2(34.6, U, 1.2, DOOR_H)])
	wall2(k, false, Z0, 146.2, 33.0, 33.2, U, U_TOP)
	wall2(k, true, X0, 33.2, 148.6, 148.8, U, U_TOP, [Rect2(24.6, U, 1.2, DOOR_H), Rect2(28.0, U, 1.2, DOOR_H)])
	wall2(k, false, 148.8, Z1, 26.4, 26.6, U, U_TOP)
	wall2(k, false, 148.8, Z1, 33.0, 33.2, U, U_TOP)


## One straight flight, rising south from the ground to the upper landing,
## with a ramp under it for the player (who cannot climb an 18 cm step).
static func _stairs(k: MillKit, root: Node3D) -> void:
	var steps := 21
	var rise := (U - F) / steps
	var run := STAIR.size.y / steps
	for i in steps:
		var z_back := STAIR.end.y - i * run
		k.box("concrete", Vector3(STAIR.position.x, F, z_back - run), Vector3(STAIR.end.x, F + rise * (i + 1), z_back),
			Color(0.8, 0.78, 0.74), false, "-y")
		k.box("chrome", Vector3(STAIR.position.x, F + rise * (i + 1) - 0.02, z_back - run - 0.01),
			Vector3(STAIR.end.x, F + rise * (i + 1) + 0.005, z_back - run + 0.04), Color(0.7, 0.7, 0.68))
	var ramp := StaticBody3D.new()
	ramp.name = "wing_stair_ramp"
	var shape := CollisionShape3D.new()
	var poly := ConvexPolygonShape3D.new()
	var x0 := STAIR.position.x
	var x1 := STAIR.end.x
	var z_foot := STAIR.end.y + run
	poly.points = PackedVector3Array([
		Vector3(x0, F, z_foot), Vector3(x1, F, z_foot), Vector3(x0, F, STAIR.position.y), Vector3(x1, F, STAIR.position.y),
		Vector3(x0, U, STAIR.position.y), Vector3(x1, U, STAIR.position.y)])
	shape.shape = poly
	ramp.add_child(shape)
	root.add_child(ramp)
	# handrails: on the wall side and over the wall along the flight; a rail round
	# the upper walkway, where the floor stops at the stairwell
	for x: float in [X1 - 0.08, STAIR.position.x - 0.1]:
		k.rod("chrome", Vector3(x, F + 0.95, STAIR.end.y + 0.2), Vector3(x, U + 0.95, STAIR.position.y), 0.025, 6)
	var rx := STAIR.position.x - 0.05
	k.rod("chrome", Vector3(rx, U + 1.0, STAIR.position.y), Vector3(rx, U + 1.0, Z1 - 0.1), 0.03, 6)
	k.rod("chrome", Vector3(rx, U + 0.5, STAIR.position.y), Vector3(rx, U + 0.5, Z1 - 0.1), 0.015, 6)
	var pz := STAIR.position.y
	while pz < Z1:
		k.rod("chrome", Vector3(rx, U, pz), Vector3(rx, U + 1.0, pz), 0.02, 6)
		pz += 1.25
	k.collider_box(Transform3D(Basis.IDENTITY, Vector3(rx, U + 0.55, (STAIR.position.y + Z1) * 0.5)), Vector3(0.08, 1.1, Z1 - STAIR.position.y))


## A window: the glass (the mill's grimy, lit pane), a cream frame and sill,
## curtains half drawn under a brown valance, and the daylight it lets in.
static func _window(mi: MillInterior, k: MillKit, f: MillKit, root: Node3D, yaw: float, along: float, floor_y: float, width: float) -> void:
	# the lobby's west windows, left of the reception desk as you come in from the
	# hall: their curtains drawn back a little further, and the light through
	# them cooler and stronger, so it finds the sill and the radiator below
	var opened: bool = yaw == 0.0 and floor_y == F and along in OPENED_WINDOWS
	var b := Basis(Vector3.UP, yaw)
	var h := 1.7
	var y := floor_y + 1.0 + h * 0.5
	var c := Vector3(along, y, Z0) if yaw == 0.0 else Vector3(X1, y, along)
	k.obox("window_day", Transform3D(b, c + b * Vector3(0, 0, -0.24)), Vector3(width, h, 0.02))
	for side: float in [-1.0, 1.0]:
		k.obox("painted", Transform3D(b, c + b * Vector3(side * (width * 0.5 - 0.03), 0, -0.2)), Vector3(0.06, h, 0.1), CREAM)
	k.obox("painted", Transform3D(b, c + b * Vector3(0, h * 0.5 - 0.03, -0.2)), Vector3(width, 0.06, 0.1), CREAM)
	k.obox("painted", Transform3D(b, c + b * Vector3(0, 0.15, -0.2)), Vector3(width, 0.05, 0.08), CREAM)
	k.obox("painted", Transform3D(b, c + b * Vector3(0, 0, -0.2)), Vector3(0.05, h, 0.08), CREAM)
	k.obox("concrete", Transform3D(b, c + b * Vector3(0, -h * 0.5 - 0.03, -0.1)), Vector3(width + 0.2, 0.06, 0.34), Color(0.85, 0.83, 0.78))
	# curtains: pleated panels from a rod, drawn to either side, under a valance
	var top := h * 0.5 + 0.3
	var bottom := -h * 0.5 - 0.15
	f.rod("chrome", c + b * Vector3(-width * 0.5 - 0.3, top, 0.12), c + b * Vector3(width * 0.5 + 0.3, top, 0.12), 0.012, 5)
	f.obox("fabric", Transform3D(b, c + b * Vector3(0, top - 0.12, 0.17)), Vector3(width + 0.7, 0.3, 0.03), Color(0.42, 0.24, 0.16))
	var seed := int(along * 7.0)
	for side: float in [-1.0, 1.0]:
		var cover := 0.3 + 0.12 * float((seed + int(side)) % 3)
		if opened:
			cover *= 0.55
		var x_out := side * (width * 0.5 + 0.28)
		var x_in := side * (width * 0.5 - width * cover)
		var n := int(absf(x_out - x_in) / 0.09)
		for i in n:
			var x := lerpf(x_out, x_in, (i + 0.5) / n)
			var fold := 0.025 if i % 2 == 0 else -0.025
			f.obox("curtain", Transform3D(b * Basis(Vector3.UP, fold * 6.0), c + b * Vector3(x, (top + bottom) * 0.5, 0.12 + fold)),
				Vector3(0.1, top - bottom, 0.012))
	if opened:
		# low and close to the glass, so the sill and the radiator take it first
		var cool := MillBuild.omni(root, c + b * Vector3(0, -0.75, 0.42), DAY_COOL, 0.3, 3.2)
		cool.light_specular = 0.0          # no hot spot reflected in the glass
		mi.window_lights.append([cool, 0.5, 2.6])
		return
	var light := MillBuild.omni(root, c + b * Vector3(0, 0.2, 1.1), DAY, 0.1, 6.5)
	light.light_specular = 0.3
	mi.window_lights.append([light, 0.08, 2.0])


# --- Furniture ----------------------------------------------------------------------------

## A school chair: black seat and back on chrome legs, facing +z turned by yaw.
static func chair(f: MillKit, at: Vector3, yaw: float, tilt := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, tilt)
	f.obox("plastic", Transform3D(b, at + b * Vector3(0, 0.45, 0)), Vector3(0.42, 0.04, 0.4))
	f.obox("plastic", Transform3D(b * Basis(Vector3.RIGHT, -0.12), at + b * Vector3(0, 0.74, -0.21)), Vector3(0.4, 0.3, 0.03))
	for lx: float in [-0.18, 0.18]:
		for lz: float in [-0.17, 0.17]:
			f.rod("chrome", at + b * Vector3(lx, 0, lz), at + b * Vector3(lx, 0.44, lz), 0.012, 5)
		f.rod("chrome", at + b * Vector3(lx, 0.44, -0.18), at + b * Vector3(lx, 0.88, -0.22), 0.01, 5)
	if tilt == 0.0:
		f.collider_box(Transform3D(b, at + b * Vector3(0, 0.4, 0)), Vector3(0.44, 0.8, 0.44))


## A table: top on four legs.
static func table(f: MillKit, c: Vector3, w: float, d: float, h := 0.76, top := "varnish", top_col := WOOD_TOP) -> void:
	f.box(top, c + Vector3(-w * 0.5, h - 0.04, -d * 0.5), c + Vector3(w * 0.5, h, d * 0.5), top_col, true)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p := c + Vector3(sx * (w * 0.5 - 0.06), 0, sz * (d * 0.5 - 0.06))
			f.box("painted", p - Vector3(0.025, 0, 0.025), p + Vector3(0.025, h - 0.04, 0.025), Color(0.3, 0.3, 0.29))


## A lab bench: a wooden top on a closed plywood body, from lo to hi in x and z.
static func bench(f: MillKit, lo: Vector3, hi: Vector3, h := 0.9) -> void:
	f.box("plywood", Vector3(lo.x + 0.03, lo.y, lo.z + 0.03), Vector3(hi.x - 0.03, lo.y + h - 0.05, hi.z - 0.03), Color(0.62, 0.5, 0.38), true)
	f.box("varnish", Vector3(lo.x, lo.y + h - 0.05, lo.z), Vector3(hi.x, lo.y + h, hi.z), WOOD_TOP)


## An instrument on a bench: a grey case with a dark screen or dial and knobs.
static func instrument(f: MillKit, at: Vector3, yaw: float, seed: int) -> void:
	var b := Basis(Vector3.UP, yaw)
	var size := Vector3(0.42 + (seed % 3) * 0.1, 0.22 + (seed % 2) * 0.12, 0.34)
	var tone := [Color(0.62, 0.62, 0.58), Color(0.56, 0.58, 0.55), Color(0.7, 0.66, 0.58)][seed % 3] as Color
	f.obox("painted", Transform3D(b, at + b * Vector3(0, size.y * 0.5, 0)), size, tone)
	f.obox("dark", Transform3D(b, at + b * Vector3(-size.x * 0.18, size.y * 0.55, size.z * 0.5 + 0.004)), Vector3(size.x * 0.45, size.y * 0.5, 0.01))
	for i in 3:
		f.cylinder("plastic", at + b * Vector3(size.x * 0.12 + i * 0.07, size.y * 0.35, size.z * 0.5), b * Vector3(0, 0, 0.025), 0.016, 8)


## A ceiling fan hanging from `at`, its blades still.
static func fan(f: MillKit, at: Vector3, turn: float) -> void:
	f.rod("chrome", at, at - Vector3(0, 0.42, 0), 0.015, 6)
	f.cylinder("painted", at - Vector3(0, 0.56, 0), Vector3(0, 0.14, 0), 0.1, 12, CREAM)
	for i in 3:
		var b := Basis(Vector3.UP, turn + i * TAU / 3.0)
		f.obox("painted", Transform3D(b * Basis(Vector3.BACK, 0.08), at - Vector3(0, 0.5, 0) + b * Vector3(0.6, 0, 0)), Vector3(0.85, 0.012, 0.13), CREAM)


## A dead pot plant.
static func plant(f: MillKit, at: Vector3, seed: int) -> void:
	f.cylinder("concrete", at, Vector3(0, 0.42, 0), 0.2, 12, Color(0.55, 0.4, 0.3), true, 0.24)
	for i in 6:
		var a := float(seed * 13 + i * 61) * 0.7
		var lean := Vector3(cos(a), 0, sin(a)) * (0.18 + 0.06 * (i % 3))
		f.rod("varnish", at + Vector3(0, 0.4, 0), at + Vector3(0, 1.0 + 0.12 * (i % 3), 0) + lean, 0.008, 3, Color(0.4, 0.33, 0.24))


## A hospital bed, its head against the wall at `head` (facing +z turned by yaw).
## `paint` "" gives the wing's chrome frame; a key (the ward's "room_metal")
## gives a frame in stove-enamelled steel, rubbed back to bare metal where
## hands take hold: the middle of the foot rail, where the bed is pushed and a
## nurse leans, and the corners of the head rail, where it is pulled out.
static func bed(f: MillKit, head: Vector3, yaw: float, made: bool, bedding := true, paint := "") -> void:
	var b := Basis(Vector3.UP, yaw)
	var c := head + b * Vector3(0, 0, 1.0)
	var tube := "chrome" if paint == "" else paint
	f.obox("painted" if paint == "" else paint, Transform3D(b, c + b * Vector3(0, 0.42, 0)), Vector3(0.9, 0.06, 2.0), CREAM, true)
	for sx: float in [-0.42, 0.42]:
		for sz: float in [-0.95, 0.95]:
			f.rod(tube, c + b * Vector3(sx, 0.08, sz), c + b * Vector3(sx, 0.42, sz), 0.018, 6, CREAM if paint != "" else Color.WHITE)
			f.cylinder("rubber", c + b * Vector3(sx, 0.0, sz) - Vector3(0, 0, 0), Vector3(0, 0.08, 0), 0.04, 8)
	var tc := CREAM if paint != "" else Color.WHITE
	for end: float in [-1.0, 1.0]:
		var ez := end * 0.98
		var eh := 1.0 if end < 0 else 0.75
		f.rod(tube, c + b * Vector3(-0.42, 0.42, ez), c + b * Vector3(-0.42, eh, ez), 0.02, 6, tc)
		f.rod(tube, c + b * Vector3(0.42, 0.42, ez), c + b * Vector3(0.42, eh, ez), 0.02, 6, tc)
		f.rod(tube, c + b * Vector3(-0.42, eh, ez), c + b * Vector3(0.42, eh, ez), 0.02, 6, tc)
		f.rod(tube, c + b * Vector3(-0.42, eh - 0.25, ez), c + b * Vector3(0.42, eh - 0.25, ez), 0.012, 6, tc)
		if paint != "":
			# the worn grips: a sleeve of bare steel a hair proud of the paint
			var grips: Array = [[-0.2, 0.2]] if end > 0 else [[-0.42, -0.3], [0.3, 0.42]]
			for g: Array in grips:
				f.rod("bare_steel", c + b * Vector3(g[0], eh, ez), c + b * Vector3(g[1], eh, ez), 0.0212, 6)
	if not bedding:
		return
	f.obox("linen", Transform3D(b, c + b * Vector3(0, 0.53, 0.02)), Vector3(0.84, 0.16, 1.9), Color(0.9, 0.88, 0.82) if made else Color(0.62, 0.6, 0.52))
	if made:
		f.obox("linen", Transform3D(b * Basis(Vector3.RIGHT, 0.1), c + b * Vector3(0, 0.66, -0.72)), Vector3(0.6, 0.12, 0.36), Color(0.95, 0.94, 0.9))
		f.obox("linen", Transform3D(b * Basis(Vector3.FORWARD, 0.03), c + b * Vector3(0.02, 0.63, 0.35)), Vector3(0.88, 0.05, 1.2), Color(0.72, 0.8, 0.78))

# --- The ward's bed and curtain (MillWing._ward) ---------------------------------------------

## A mattress on a bed frame: a ticking-covered block with piped, stitched
## edges, its top at `top` (local y), `size` across x and along z, centred
## at local `c` under basis `b`.
static func mattress(f: MillKit, b: Basis, c: Vector3, size: Vector2, top: float, col: Color, stitched := true) -> void:
	var h := 0.15
	f.obox(MATTRESS_KEY, Transform3D(b, c + b * Vector3(0, top - h * 0.5, 0)), Vector3(size.x - 0.02, h - 0.02, size.y - 0.02), col)
	f.obox(MATTRESS_KEY, Transform3D(b, c + b * Vector3(0, top - 0.005, 0)), Vector3(size.x - 0.04, 0.01, size.y - 0.04), col)
	# piping round the top and the bottom edge, a shade darker than the cover
	var pipe := col.darkened(0.22)
	for y: float in [top - 0.012, top - h + 0.012]:
		var hx := size.x * 0.5 - 0.012
		var hz := size.y * 0.5 - 0.012
		var corners := [Vector3(-hx, y, -hz), Vector3(hx, y, -hz), Vector3(hx, y, hz), Vector3(-hx, y, hz)]
		for i in 4:
			f.rod(MATTRESS_KEY, c + b * (corners[i] as Vector3), c + b * (corners[(i + 1) % 4] as Vector3), 0.0085, 5, pipe)
	# a row of stitches just under the top piping on the long sides and the foot
	# (only on a bed seen close: from across the ward the piping carries the edge)
	var stitch := col.darkened(0.4)
	for sx: float in ([-1.0, 1.0] if stitched else []):
		var n := int(size.y / 0.05)
		for i in n:
			var z := -size.y * 0.5 + (i + 0.5) * size.y / n
			f.obox(MATTRESS_KEY, Transform3D(b, c + b * Vector3(sx * (size.x * 0.5 - 0.0085), top - 0.032, z)), Vector3(0.003, 0.004, 0.022), stitch)
	var nf := int(size.x / 0.05) if stitched else 0
	for i in nf:
		var x := -size.x * 0.5 + (i + 0.5) * size.x / nf
		f.obox(MATTRESS_KEY, Transform3D(b, c + b * Vector3(x, top - 0.032, size.y * 0.5 - 0.0085)), Vector3(0.022, 0.004, 0.003), stitch)
	# tufting buttons in rows across the top, pulled in a little
	for ix in 3:
		for iz in 6:
			var p := Vector3(-0.25 + ix * 0.25, top + 0.001, -size.y * 0.5 + 0.2 + iz * (size.y - 0.4) / 5.0)
			f.cylinder(MATTRESS_KEY, c + b * p, b * Vector3(0, 0.004, 0), 0.012, 6, pipe)


## A pillow: `w` wide (local x), `d` deep, `t` thick, lying at local `c` on
## a top, under basis `b`. Its middle is pressed down where a head lay; its
## four corners stand up as a stuffed pillow's do. `dent` scales the hollow.
static func pillow(f: MillKit, b: Basis, c: Vector3, w: float, d: float, t: float, col: Color, dent := 1.0, seed := 0) -> void:
	var nu := 12
	var nv := 9
	var top_rows := []
	var bottom_rows := []
	for j in nv + 1:
		var v := float(j) / nv
		var top_row := PackedVector3Array()
		var bottom_row := PackedVector3Array()
		for i in nu + 1:
			var u := float(i) / nu
			var x := (u - 0.5) * w
			var z := (v - 0.5) * d
			var eu := 2.0 * u - 1.0
			var ev := 2.0 * v - 1.0
			# a cushion that swells from its seam to the middle
			var swell := (1.0 - pow(absf(eu), 3.0)) * (1.0 - pow(absf(ev), 3.0))
			# the hollow where a head lay, a little off centre
			var hollow := dent * 0.62 * exp(-(pow(u - 0.46 - 0.03 * (seed % 3), 2.0) / 0.03 + pow(v - 0.52, 2.0) / 0.05))
			# the four corners lifted: the stuffing pushed out into them
			var ear := 0.04 * pow(absf(eu * ev), 3.0)
			# the seam pulled in a little between the corners
			var pinch := 0.012 * (pow(absf(eu), 8.0) + pow(absf(ev), 8.0)) * (1.0 - pow(absf(eu * ev), 4.0))
			x -= signf(x) * pinch
			z -= signf(z) * pinch
			var up := t * (0.5 * swell * (1.0 - hollow)) + ear
			top_row.append(c + b * Vector3(x, t * 0.12 + up, z))
			bottom_row.append(c + b * Vector3(x, t * 0.12 - t * 0.12 * swell + ear * 0.9, z))
		top_rows.append(top_row)
		bottom_rows.append(bottom_row)
	f.sheet(PILLOW_KEY, top_rows, Vector2(0.5, 0.5), col)
	f.sheet(PILLOW_KEY, bottom_rows, Vector2(0.5, 0.5), col.darkened(0.1), true)


## A blanket over a mattress whose top is at local `top`, from local z `z0`
## (its turned-down top edge) to `z1` (the foot), centred on the bed's axis
## under basis `b` at `c`. `hang` is how far it falls over each side
## (x -1 and x +1, metres of cloth past the mattress edge); `corner` adds
## cloth at one foot corner (+x, or -x when negative), which then hangs lower in folds, so the bed's
## outline changes there. `half` is half the mattress's width.
static func blanket(f: MillKit, b: Basis, c: Vector3, top: float, half: float, z0: float, z1: float,
		hang: Vector2, corner: float, col: Color, seed := 0, res := 1.0) -> void:
	var nu := int(36 * res)
	var nv := int(26 * res)
	var rows := []
	var r := 0.035                     # the radius it rounds the mattress edge with
	for j in nv + 1:
		var v := float(j) / nv
		var z := lerpf(z0, z1, v)
		var row := PackedVector3Array()
		var foot := smoothstep(0.55, 1.0, v)
		# the corner's extra cloth on its side: -x when `corner` is negative
		var cloth := Vector2(hang.x + maxf(-corner, 0.0) * foot * foot, hang.y + maxf(corner, 0.0) * foot * foot)
		for i in nu + 1:
			var u := float(i) / nu
			# u 0..1 runs from the -x hem over the top to the +x hem
			var left := half + cloth.x
			var right := half + cloth.y
			var s := lerpf(-left, right, u)
			var side := signf(s)
			var over := absf(s) - half
			var p: Vector3
			# gentle rucks on the top: long, low ridges along the bed
			var ruck := 0.006 * sin(s * 11.0 + v * 4.0 + seed) + 0.004 * sin(z * 9.0 - s * 5.0 + seed * 2.0)
			if over <= 0.0:
				p = Vector3(s, top + 0.012 + ruck, z)
			elif over < r * PI * 0.5:
				var a := over / r
				p = Vector3(side * (half + r * sin(a)), top + 0.012 - r * (1.0 - cos(a)), z)
			else:
				var drop := over - r * PI * 0.5
				# folds: the hanging cloth waves in and out, deeper the lower it hangs,
				# and the corner swings out a little as its weight pulls it down
				var depth := clampf(drop / 0.12, 0.0, 1.0)
				var wave := sin(z * 23.0 + seed * 1.3) * 0.022 + sin(z * 41.0 + seed) * 0.008
				var flare := 0.04 * foot * depth if side == signf(corner) else 0.0
				p = Vector3(side * (half + r + depth * absf(wave) * 0.9 + flare), top + 0.012 - r - drop, z + wave * depth * 0.35)
			row.append(c + b * p)
		rows.append(row)
	f.sheet(BLANKET_KEY, rows, Vector2(0.6, 0.6), col)
	# the turned-down top edge: a band folded back over itself, the sheet beneath showing
	var band := []
	for j in 4:
		var row := PackedVector3Array()
		var z := z0 + j * 0.06
		for i in nu + 1:
			var s := lerpf(-half - 0.01, half + 0.01, float(i) / nu)
			var ruck := 0.004 * sin(s * 13.0 + seed)
			row.append(c + b * Vector3(s, top + 0.026 + ruck + (0.01 if j == 0 else 0.0), z))
		band.append(row)
	f.sheet(BLANKET_KEY, band, Vector2(0.6, 0.6), col.lightened(0.08))


## A privacy curtain on a ceiling track from `a` to `b` (floor points), the
## track at `track_y`. The track is a C-section hung on drop rods; the cloth
## hangs from glider rings, drawn along `open` of the track from `a` and
## gathered there: the tighter it is bunched, the deeper its folds, and its
## hem kicks out wider than its head, as heavy cloth does. Rings run on along
## the empty track. `fabric` is the cloth's width laid flat (m).
static func privacy_curtain(f: MillKit, a: Vector3, b: Vector3, track_y: float, ceiling: float, open: float, fabric: float,
		col: Color, seed := 0) -> void:
	var span := Vector3(b.x - a.x, 0, b.z - a.z)
	var length := span.length()
	var dir := span / length
	var side := Vector3(dir.z, 0, -dir.x)
	var yaw := atan2(dir.x, dir.z)
	var tb := Basis(Vector3.UP, yaw)
	var mid := Vector3((a.x + b.x) * 0.5, track_y, (a.z + b.z) * 0.5)
	# the track: a slim aluminium channel, end stops, and rods up to the ceiling
	f.obox("chrome", Transform3D(tb, mid + Vector3(0, 0.012, 0)), Vector3(0.028, 0.024, length + 0.04), Color(0.78, 0.78, 0.76))
	f.obox("dark", Transform3D(tb, mid - Vector3(0, 0.0005, 0)), Vector3(0.009, 0.002, length), Color.BLACK)
	for e: float in [-0.5, 0.5]:
		f.obox("chrome", Transform3D(tb, mid + dir * (length * e) + Vector3(0, 0.005, 0)), Vector3(0.036, 0.03, 0.012), Color(0.7, 0.7, 0.68))
	var drops := maxi(2, int(length / 1.0) + 1)
	for i in drops:
		var p := mid + dir * lerpf(-length * 0.5 + 0.08, length * 0.5 - 0.08, float(i) / (drops - 1))
		f.rod("chrome", p + Vector3(0, 0.024, 0), Vector3(p.x, ceiling, p.z), 0.006, 5)
		f.cylinder("chrome", Vector3(p.x, ceiling - 0.006, p.z), Vector3(0, 0.006, 0), 0.025, 8)
	# the cloth's head: one ring per fold crest
	var used := clampf(length * open, 0.2, length)
	var wl := 0.15 * clampf(used / fabric * 1.6, 0.45, 1.0)           # bunched: tighter folds
	var amp := clampf(0.22 * sqrt(maxf(fabric / used - 1.0, 0.0)) * wl, 0.012, 0.075)
	var start := mid - dir * (length * 0.5 - 0.04)
	var head := track_y - 0.07
	var hem := F + 0.28
	var ring := track_y - 0.02
	var nc := maxi(8, int(used / wl * 6.0))
	var nr := 10
	var rows := []
	for j in nr + 1:
		var t := float(j) / nr                    # 0 at the head, 1 at the hem
		var y := lerpf(head, hem, t)
		var spread := 1.0 + 0.22 * t * t          # the hem wider than the head
		var row := PackedVector3Array()
		for i in nc + 1:
			var u := float(i) / nc
			var along := u * used * spread - (spread - 1.0) * used * 0.25
			var phase := along / wl * TAU + seed
			var depth := amp * (1.0 + 0.35 * t) * (0.75 + 0.25 * sin(u * 7.0 + seed))
			# the free edge sways out into the room a little at the hem
			var sway := 0.05 * t * t * u
			# folds to one side of the track only, away from what stands beside it
			row.append(start + dir * along + side * (sin(phase) * depth - amp * 1.35 + sway) + Vector3(0, y - track_y, 0))
		rows.append(row)
	f.sheet("linen", rows, Vector2(0.5, 0.5), col)
	# a hem band and a reinforced head tape, a shade darker
	for edge: Array in [[head + 0.03, head - 0.03], [hem + 0.035, hem]]:
		var band := []
		for y: float in edge:
			var row := PackedVector3Array()
			var t := (y - head) / (hem - head)
			var spread := 1.0 + 0.22 * t * t
			for i in nc + 1:
				var u := float(i) / nc
				var along := u * used * spread - (spread - 1.0) * used * 0.25
				var phase := along / wl * TAU + seed
				var depth := amp * (1.0 + 0.35 * t) * (0.75 + 0.25 * sin(u * 7.0 + seed)) + 0.002
				row.append(start + dir * along + side * (sin(phase) * depth - amp * 1.35 + 0.05 * t * t * u) + Vector3(0, y - track_y, 0))
			band.append(row)
		f.sheet("linen", band, Vector2(0.5, 0.5), col.darkened(0.12))
	# rings: on the cloth at each crest, then spaced out along the empty track
	var crest := 0.25
	while crest * wl < used:
		var p := start + dir * (crest * wl) - side * (amp * 0.45)
		_ring(f, Vector3(p.x, ring, p.z), dir)
		f.rod("chrome", Vector3(p.x, ring - 0.018, p.z), Vector3(p.x, head + 0.025, p.z), 0.0025, 3)
		crest += 1.0
	var empty := used + 0.12
	while empty < length - 0.1:
		var p := start + dir * empty
		_ring(f, Vector3(p.x, ring, p.z), dir)
		empty += 0.11 + 0.04 * sin(empty * 13.0)


## A glider ring hanging under a track at `at`, its loop across `dir`.
static func _ring(f: MillKit, at: Vector3, dir: Vector3) -> void:
	var side := Vector3(dir.z, 0, -dir.x)
	var n := 8
	for k in n:
		var a0 := float(k) / n * TAU
		var a1 := float(k + 1) / n * TAU
		f.rod("chrome", at + side * (cos(a0) * 0.017) + Vector3(0, sin(a0) * 0.017, 0),
			at + side * (cos(a1) * 0.017) + Vector3(0, sin(a1) * 0.017, 0), 0.0025, 3)

## The ward bed nearest the door, finished first: a piped and stitched
## mattress under a sheet, a pillow pressed in the middle, a blanket turned
## down and slipping off at the foot corner on the aisle side, a chart
## clipped to the foot rail and an enamel tray on the locker.
static func dressed_bed(f: MillKit, head: Vector3, yaw: float, corner: float, seed := 0,
		blanket_col := Color(0.5, 0.62, 0.72), pillow_dent := 1.0, chart := true, fine := true) -> void:
	var b := Basis(Vector3.UP, yaw)
	var c := head + b * Vector3(0, 0, 1.0)
	var top := 0.6
	mattress(f, b, c, Vector2(0.84, 1.9), top, Color(0.66, 0.68, 0.62), fine)
	# the bottom sheet, tucked: a thin layer over the top and a lip down the sides
	f.obox(PILLOW_KEY, Transform3D(b, c + b * Vector3(0, top + 0.004, 0.0)), Vector3(0.855, 0.008, 1.88), Color(0.9, 0.9, 0.86))
	for sx: float in [-1.0, 1.0]:
		f.obox(PILLOW_KEY, Transform3D(b, c + b * Vector3(sx * 0.427, top - 0.025, 0.0)), Vector3(0.004, 0.06, 1.86), Color(0.86, 0.86, 0.82))
	pillow(f, b * Basis(Vector3.RIGHT, 0.16), c + b * Vector3(0.02 * (seed % 3), top + 0.01, -0.68), 0.64, 0.4, 0.2, Color(1.0, 1.0, 0.98), pillow_dent, seed)
	blanket(f, b, c, top + 0.008, 0.42, -0.36, 0.93, Vector2(0.06, 0.06), corner, blanket_col, seed, 1.0 if fine else 0.6)
	if chart:
		# a chart on a clipboard, hung on the foot rail where a nurse reads it
		var cb := b * Basis(Vector3.RIGHT, -0.08)
		var at := c + b * Vector3(0.12, 0.58, 1.005)
		f.obox("plastic", Transform3D(cb, at), Vector3(0.23, 0.31, 0.006), Color(0.42, 0.32, 0.22))
		var pa := at + cb * Vector3(0, -0.01, 0.0045)
		var hx := 0.105
		var hy := 0.14
		# the sheet faces out of the foot end (local +z)
		f.quad("log_pages", pa + cb * Vector3(-hx, -hy, 0), pa + cb * Vector3(hx, -hy, 0), pa + cb * Vector3(hx, hy, 0), pa + cb * Vector3(-hx, hy, 0),
			Vector2(0.56, 0.62), Vector2(0.96, 0.62), Vector2(0.96, 0.08), Vector2(0.56, 0.08))
		f.obox("chrome", Transform3D(cb, at + cb * Vector3(0, 0.145, 0.008)), Vector3(0.09, 0.03, 0.012), Color(0.75, 0.75, 0.72))
		f.rod("chrome", at + cb * Vector3(0, 0.155, 0.0), c + b * Vector3(0.12, 0.75, 0.985), 0.003, 4)


## A bed stripped for the laundry: the mattress, its piped edges bare, and the
## pillow without a case thrown to the head.
static func stripped_bed(f: MillKit, head: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var c := head + b * Vector3(0, 0, 1.0)
	mattress(f, b, c, Vector2(0.84, 1.9), 0.6, Color(0.6, 0.62, 0.55), false)
	pillow(f, b * Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 0.12), c + b * Vector3(-0.06, 0.61, -0.66), 0.62, 0.4, 0.19,
		Color(0.8, 0.79, 0.72), 0.7, 4)


## An enamel instrument tray, `size` across, lying at `at` turned by `yaw`.
static func enamel_tray(f: MillKit, at: Vector3, yaw: float, size := Vector2(0.3, 0.2)) -> void:
	var b := Basis(Vector3.UP, yaw)
	var white := Color(0.93, 0.93, 0.9)
	var rim := Color(0.1, 0.16, 0.3)
	f.obox("enamel", Transform3D(b, at + Vector3(0, 0.004, 0)), Vector3(size.x - 0.02, 0.006, size.y - 0.02), white)
	for sx: float in [-1.0, 1.0]:
		f.obox("enamel", Transform3D(b * Basis(Vector3.FORWARD, sx * 0.35), at + b * Vector3(sx * (size.x * 0.5 - 0.012), 0.018, 0)), Vector3(0.004, 0.03, size.y), white)
		f.obox("enamel", Transform3D(b * Basis(Vector3.RIGHT, -sx * 0.35), at + b * Vector3(0, 0.018, sx * (size.y * 0.5 - 0.012))), Vector3(size.x, 0.03, 0.004), white)
	for sx: float in [-1.0, 1.0]:
		f.rod("enamel", at + b * Vector3(sx * size.x * 0.5, 0.033, -size.y * 0.5), at + b * Vector3(sx * size.x * 0.5, 0.033, size.y * 0.5), 0.0035, 4, rim)
		f.rod("enamel", at + b * Vector3(-size.x * 0.5, 0.033, sx * size.y * 0.5), at + b * Vector3(size.x * 0.5, 0.033, sx * size.y * 0.5), 0.0035, 4, rim)
	# a pair of forceps and a swab left in it
	f.rod("chrome", at + b * Vector3(-0.08, 0.012, -0.03), at + b * Vector3(0.07, 0.012, 0.02), 0.003, 4)
	f.rod("chrome", at + b * Vector3(-0.08, 0.012, -0.02), at + b * Vector3(0.07, 0.012, 0.025), 0.003, 4)
	f.cylinder(PILLOW_KEY, at + b * Vector3(0.05, 0.007, -0.05), Vector3(0, 0.012, 0), 0.02, 7, Color(0.92, 0.9, 0.84))


## A curtain hung from a ceiling rail between (a) and (b), drawn to `drawn` of its length.
static func ward_curtain(f: MillKit, a: Vector3, b: Vector3, ceiling: float, drawn: float) -> void:
	f.rod("chrome", Vector3(a.x, ceiling - 0.3, a.z), Vector3(b.x, ceiling - 0.3, b.z), 0.015, 5)
	f.rod("chrome", Vector3(a.x, ceiling - 0.3, a.z), Vector3(a.x, ceiling, a.z), 0.01, 4)
	var span := b - a
	span.y = 0
	var dir := span.normalized()
	var length := span.length() * drawn
	var yaw := atan2(dir.x, dir.z)
	var n := int(length / 0.12)
	for i in n:
		var p := a + dir * ((i + 0.5) * length / n)
		var fold := 0.03 if i % 2 == 0 else -0.03
		var side := Vector3(dir.z, 0, -dir.x) * fold
		f.obox("linen", Transform3D(Basis(Vector3.UP, yaw + PI / 2.0 + fold * 5.0), Vector3(p.x, (ceiling - 0.35 + F + 0.35) * 0.5, p.z) + side),
			Vector3(0.13, ceiling - 0.35 - (F + 0.35), 0.012), Color(0.62, 0.74, 0.68))


static func cabinet(f: MillKit, lo: Vector3, hi: Vector3, glass_front: int, col := CREAM) -> void:
	f.box("painted", lo, hi, col, true)
	if glass_front != 0:
		# the glass doors on the face looking along glass_front (+1: +z, -1: -z, 2: +x, -2: -x)
		match glass_front:
			1: f.box("glass_clear", Vector3(lo.x + 0.05, lo.y + 0.9, hi.z), Vector3(hi.x - 0.05, hi.y - 0.08, hi.z + 0.01))
			-1: f.box("glass_clear", Vector3(lo.x + 0.05, lo.y + 0.9, lo.z - 0.01), Vector3(hi.x - 0.05, hi.y - 0.08, lo.z))
			2: f.box("glass_clear", Vector3(hi.x, lo.y + 0.9, lo.z + 0.05), Vector3(hi.x + 0.01, hi.y - 0.08, hi.z - 0.05))
			-2: f.box("glass_clear", Vector3(lo.x - 0.01, lo.y + 0.9, lo.z + 0.05), Vector3(lo.x, hi.y - 0.08, hi.z - 0.05))


static func shelf_unit(f: MillKit, lo: Vector3, hi: Vector3, seed: int) -> void:
	var levels := 5
	for i in levels + 1:
		var y := lo.y + 0.08 + i * (hi.y - lo.y - 0.1) / levels
		f.box("painted", Vector3(lo.x, y, lo.z), Vector3(hi.x, y + 0.025, hi.z), Color(0.5, 0.52, 0.5))
	for x: float in [lo.x, hi.x - 0.03]:
		f.box("painted", Vector3(x, lo.y, lo.z), Vector3(x + 0.03, hi.y, hi.z), Color(0.45, 0.47, 0.45))
	var along_z := (hi.z - lo.z) > (hi.x - lo.x)
	for i in levels:
		var y := lo.y + 0.105 + i * (hi.y - lo.y - 0.1) / levels
		var a := lo.z if along_z else lo.x
		var a_end := hi.z if along_z else hi.x
		var j := 0
		a += 0.04
		while a < a_end - 0.12:
			j += 1
			var w := 0.08 + float((seed + j * 7 + i * 3) % 4) * 0.03
			if (seed + j + i) % 9 == 0:
				a += w
				continue
			var hgt := 0.28 + float((seed + j) % 3) * 0.03
			var col := [Color(0.55, 0.45, 0.32), Color(0.4, 0.42, 0.5), Color(0.7, 0.64, 0.5), Color(0.5, 0.36, 0.3)][(seed + j + i) % 4] as Color
			if along_z:
				f.box("plywood", Vector3(lo.x + 0.03, y, a), Vector3(hi.x - 0.03, y + hgt, a + w - 0.01), col)
			else:
				f.box("plywood", Vector3(a, y, lo.z + 0.03), Vector3(a + w - 0.01, y + hgt, hi.z - 0.03), col)
			a += w
	f.collider_box(Transform3D(Basis.IDENTITY, (lo + hi) * 0.5), hi - lo)


# --- Rooms --------------------------------------------------------------------------------


# --- The reception desk (MillWing._lobby) -----------------------------------------------------

## A quad facing `out` (its winding is turned to suit), uvs projected from the world.
static func _face(f: MillKit, key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, col: Color) -> void:
	if (b - a).cross(c - a).dot(out) < 0.0:
		f.wall_quad(key, d, c, b, a, col)
	else:
		f.wall_quad(key, a, b, c, d, col)


## A slab from lo to hi with its top edges chamfered by `bevel`, so a light
## moving past catches a thin bright line along them. `edge` tints the chamfer
## and the sides: a laminate's lighter, worn edge band.
static func bevel_slab(f: MillKit, key: String, lo: Vector3, hi: Vector3, bevel: float, col: Color, edge: Color) -> void:
	var y1 := hi.y
	var ym := hi.y - bevel
	var i0 := Vector3(lo.x + bevel, y1, lo.z + bevel)
	var i1 := Vector3(hi.x - bevel, y1, hi.z - bevel)
	_face(f, key, Vector3(i0.x, y1, i1.z), Vector3(i1.x, y1, i1.z), Vector3(i1.x, y1, i0.z), Vector3(i0.x, y1, i0.z), Vector3.UP, col)
	# chamfers: +z, -z, +x, -x
	_face(f, key, Vector3(lo.x, ym, hi.z), Vector3(hi.x, ym, hi.z), Vector3(i1.x, y1, i1.z), Vector3(i0.x, y1, i1.z), Vector3(0, 1, 1), edge)
	_face(f, key, Vector3(hi.x, ym, lo.z), Vector3(lo.x, ym, lo.z), Vector3(i0.x, y1, i0.z), Vector3(i1.x, y1, i0.z), Vector3(0, 1, -1), edge)
	_face(f, key, Vector3(hi.x, ym, hi.z), Vector3(hi.x, ym, lo.z), Vector3(i1.x, y1, i0.z), Vector3(i1.x, y1, i1.z), Vector3(1, 1, 0), edge)
	_face(f, key, Vector3(lo.x, ym, lo.z), Vector3(lo.x, ym, hi.z), Vector3(i0.x, y1, i1.z), Vector3(i0.x, y1, i0.z), Vector3(-1, 1, 0), edge)
	# sides and the underside
	_face(f, key, Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, ym, hi.z), Vector3(lo.x, ym, hi.z), Vector3.BACK, edge)
	_face(f, key, Vector3(hi.x, lo.y, lo.z), Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, ym, lo.z), Vector3(hi.x, ym, lo.z), Vector3.FORWARD, edge)
	_face(f, key, Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, ym, lo.z), Vector3(hi.x, ym, hi.z), Vector3.RIGHT, edge)
	_face(f, key, Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, lo.y, hi.z), Vector3(lo.x, ym, hi.z), Vector3(lo.x, ym, lo.z), Vector3.LEFT, edge)
	_face(f, key, Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z), Vector3.DOWN, col.darkened(0.3))


## A desk: a 45 mm chamfered top on a drawer pedestal at its +x end and a panel
## leg at its -x end, the drawers facing +z. `open` is how far the top drawer
## stands out. Collision for the top, the pedestal and the open drawer.
## Returns the open drawer's front-centre (for things that fell from it).
static func desk(f: MillKit, lo: Vector2, hi: Vector2, top_y: float, open: float, top_key := "varnish", body_key := "plywood",
		top_col := WOOD_TOP, body_col := Color(0.6, 0.46, 0.34)) -> Vector3:
	var t := 0.045
	bevel_slab(f, top_key, Vector3(lo.x, top_y - t, lo.y), Vector3(hi.x, top_y, hi.y), 0.009, top_col, top_col.lightened(0.18))
	f.collider_box(Transform3D(Basis.IDENTITY, Vector3((lo.x + hi.x) * 0.5, top_y - t * 0.5, (lo.y + hi.y) * 0.5)), Vector3(hi.x - lo.x, t, hi.y - lo.y))
	var base := top_y - 0.76
	var under := top_y - t
	# the panel leg and a modesty panel at the back
	f.box(body_key, Vector3(lo.x + 0.01, base, lo.y + 0.03), Vector3(lo.x + 0.04, under, hi.y - 0.03), body_col, true)
	f.box(body_key, Vector3(lo.x + 0.04, base + 0.18, lo.y + 0.03), Vector3(hi.x - 0.6, under, lo.y + 0.05), body_col.darkened(0.1))
	# the pedestal: carcass, a kick plate, three drawer fronts with dark seams between
	var p0 := Vector3(hi.x - 0.58, base, lo.y + 0.03)
	var p1 := Vector3(hi.x - 0.03, under, hi.y - 0.04)
	f.box(body_key, p0, p1, body_col, true)
	f.box("dark", Vector3(p0.x + 0.02, base, p1.z - 0.03), Vector3(p1.x - 0.02, base + 0.07, p1.z + 0.002))
	var fronts := [[base + 0.08, base + 0.33], [base + 0.34, base + 0.52], [base + 0.53, under - 0.01]]
	var drawer_front := Vector3.ZERO
	for i in 3:
		var y0: float = fronts[i][0]
		var y1: float = fronts[i][1]
		var out := open if i == 2 else 0.0
		var z := p1.z + out
		f.box(body_key, Vector3(p0.x + 0.015, y0, z), Vector3(p1.x - 0.015, y1, z + 0.02), body_col.lightened(0.05))
		# the seam: a dark reveal round each front
		f.box("dark", Vector3(p0.x + 0.008, y0 - 0.006, z - 0.002), Vector3(p1.x - 0.008, y0, z + 0.012))
		var hy := (y0 + y1) * 0.5 if i < 2 else y1 - 0.06
		var hx := (p0.x + p1.x) * 0.5
		# the top drawer is the one in daily use: its pull rubbed through, the front handled
		pull(f, Vector3(hx, hy, z + 0.02), 1.0, out > 0.0, body_col.lightened(0.05), body_key)
		if out > 0.0:
			# the drawer box drawn out of the carcass: sides, a bottom, a dark inside
			for sx: float in [p0.x + 0.03, p1.x - 0.045]:
				f.box(body_key, Vector3(sx, y0 + 0.03, p1.z - 0.02), Vector3(sx + 0.015, y1 - 0.025, z), body_col.darkened(0.15))
			f.box(body_key, Vector3(p0.x + 0.03, y0 + 0.02, p1.z - 0.02), Vector3(p1.x - 0.03, y0 + 0.035, z), body_col.darkened(0.25))
			f.box("dark", Vector3(p0.x + 0.045, y0 + 0.035, p1.z - 0.022), Vector3(p1.x - 0.045, y1 - 0.03, p1.z - 0.018))
			f.collider_box(Transform3D(Basis.IDENTITY, Vector3(hx, (y0 + y1) * 0.5, p1.z + out * 0.5)), Vector3(p1.x - p0.x, y1 - y0, out))
			drawer_front = Vector3(hx, y0, z + 0.02)
	return drawer_front


## A chrome bar pull on a front whose face is at `at` (the bar's centre),
## facing +z (`facing` 1) or -z (-1): two posts and the bar. A `worn` pull is
## one someone opens every day: the plating rubbed through to brass where the
## fingers close, and the front round it greyed by hands (`front` is its colour).
static func pull(f: MillKit, at: Vector3, facing: float, worn := false, front := Color.WHITE, key := "plywood") -> void:
	var out := Vector3(0, 0, facing)
	for sx: float in [-0.055, 0.055]:
		f.rod("chrome", at + Vector3(sx, 0, 0), at + Vector3(sx, 0, 0) + out * 0.025, 0.005, 5)
	f.rod("chrome", at + Vector3(-0.07, 0, 0) + out * 0.025, at + Vector3(0.07, 0, 0) + out * 0.025, 0.0065, 6)
	if worn:
		f.rod("worn_brass", at + Vector3(-0.032, 0, 0) + out * 0.025, at + Vector3(0.032, 0, 0) + out * 0.025, 0.0069, 6)
		# the grey of fingers on the paint or veneer, under and either side of the bar
		# two thin films proud of the front, the darker nearer the bar and in front
		for film: Array in [[Vector2(0.055, 0.0), Vector2(-0.052, 0.022), 0.0012, 0.12], [Vector2(0.085, 0.0), Vector2(-0.04, -0.012), 0.002, 0.2]]:
			var hw: float = (film[0] as Vector2).x
			var ys: Vector2 = film[1]
			var d: float = film[2]
			var za := at.z + facing * (d - 0.0006)
			var zb := at.z + facing * d
			f.box(key, Vector3(at.x - hw, at.y + ys.x, minf(za, zb)), Vector3(at.x + hw, at.y + ys.y, maxf(za, zb)), front.darkened(film[3]))


## A bank of drawer fronts on a carcass face at z `face` (facing +z or -z):
## each front proud of the face with a dark seam under it and a pull. `rows`
## holds [y0, y1] per front, bottom up; the pull of row `worn_row` is worn.
static func drawer_fronts(f: MillKit, key: String, x0: float, x1: float, face: float, facing: float, rows: Array,
		col: Color, worn_row := -1) -> void:
	for i in rows.size():
		var y0: float = rows[i][0]
		var y1: float = rows[i][1]
		var z0 := face
		var z1 := face + facing * 0.02
		f.box(key, Vector3(x0 + 0.015, y0, minf(z0, z1)), Vector3(x1 - 0.015, y1, maxf(z0, z1)), col.lightened(0.05))
		f.box("dark", Vector3(x0 + 0.008, y0 - 0.006, minf(z0, z1) - 0.002), Vector3(x1 - 0.008, y0, maxf(z0, z1) + 0.002))
		pull(f, Vector3((x0 + x1) * 0.5, y1 - minf(0.06, (y1 - y0) * 0.35), z1), facing, i == worn_row, col.lightened(0.05), key)


## A bedside locker, its front facing -z: a drawer over a cupboard door, the
## drawer pull worn when `worn`, a knob on the door.
static func locker(f: MillKit, lo: Vector3, hi: Vector3, worn: bool, col := CREAM) -> void:
	f.box("room_metal", lo, hi, col, true)
	drawer_fronts(f, "room_metal", lo.x, hi.x, lo.z, -1.0, [[hi.y - 0.2, hi.y - 0.03]], col, 0 if worn else -1)
	f.box("room_metal", Vector3(lo.x + 0.015, lo.y + 0.08, lo.z - 0.02), Vector3(hi.x - 0.015, hi.y - 0.22, lo.z), col.lightened(0.05))
	f.box("dark", Vector3(lo.x + 0.008, hi.y - 0.226, lo.z - 0.022), Vector3(hi.x - 0.008, hi.y - 0.22, lo.z + 0.002))
	f.box("dark", Vector3(lo.x + 0.01, lo.y, lo.z - 0.002), Vector3(hi.x - 0.01, lo.y + 0.075, lo.z + 0.03))
	f.cylinder("chrome", Vector3(hi.x - 0.07, hi.y - 0.36, lo.z - 0.02), Vector3(0, 0, -0.025), 0.012, 8)


## A 1990s desk phone at `at` on a top, facing `yaw` (its keypad to +z): a
## sloped base with a keypad, the handset in its cradle, the coiled cord to it,
## and the line cord from its back to `socket`, over the desk's back edge at `edge_z`.
static func desk_phone(f: MillKit, at: Vector3, yaw: float, socket: Vector3, edge_z: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var body := Color(0.78, 0.75, 0.66)          # office beige gone a little yellow
	var dark := Color(0.2, 0.2, 0.2)
	f.obox("phone_plastic", Transform3D(b, at + b * Vector3(0, 0.025, 0)), Vector3(0.19, 0.05, 0.22), body)
	f.obox("phone_plastic", Transform3D(b * Basis(Vector3.RIGHT, -0.32), at + b * Vector3(0, 0.06, 0.03)), Vector3(0.18, 0.012, 0.15), body)
	f.obox("phone_plastic", Transform3D(b, at + b * Vector3(0, 0.068, -0.075)), Vector3(0.19, 0.035, 0.07), body.darkened(0.06))
	for r in 4:
		for c in 3:
			var kp := Vector3(-0.035 + c * 0.035, 0.0, 0.085 - r * 0.026)
			var lift := 0.052 + (0.085 - kp.z) * 0.33 + 0.009
			f.obox("phone_plastic", Transform3D(b * Basis(Vector3.RIGHT, -0.32), at + b * Vector3(kp.x, lift, kp.z)), Vector3(0.024, 0.008, 0.017), Color(0.9, 0.89, 0.84))
	# the handset across the cradle: grip, earpiece and mouthpiece
	var hs := at + b * Vector3(0, 0.1, -0.075)
	f.obox("phone_plastic", Transform3D(b, hs), Vector3(0.2, 0.026, 0.045), dark)
	for sx: float in [-0.085, 0.085]:
		f.cylinder("phone_plastic", hs + b * Vector3(sx, -0.012, 0), Vector3(0, -0.02, 0), 0.03, 10, dark)
	# the coiled cord from the handset's end, sagging to the base's side
	var c0 := hs + b * Vector3(-0.1, -0.01, 0)
	var c1 := at + b * Vector3(-0.1, 0.02, 0.06)
	var turns := 22
	var prev := c0
	for i in range(1, turns * 4 + 1):
		var u := float(i) / (turns * 4)
		var mid := c0.lerp(c1, u) + b * Vector3(-0.07 * sin(u * PI), -0.075 * sin(u * PI), 0)
		var ang := u * turns * TAU
		var p := mid + b * Vector3(0, cos(ang) * 0.007, sin(ang) * 0.007)
		f.rod("phone_plastic", prev, p, 0.0028, 4, dark)
		prev = p
	# the line cord: from the back, over the desk's back edge, down to the socket
	var back := at + b * Vector3(0.05, 0.012, -0.11)
	var over := Vector3(back.x + 0.04, at.y + 0.006, edge_z + 0.02)
	var drop := Vector3(over.x, at.y - 0.05, edge_z - 0.015)
	var pts := [back, back.lerp(over, 0.5) + Vector3(0.02, -0.004, 0), over, drop,
		Vector3(socket.x, (drop.y + socket.y) * 0.5, edge_z - 0.02), socket + Vector3(0, 0, 0.02)]
	for i in pts.size() - 1:
		f.rod("phone_plastic", pts[i], pts[i + 1], 0.0032, 4, Color(0.72, 0.7, 0.64))
	# the wall socket it plugs into
	f.box("phone_plastic", socket + Vector3(-0.04, -0.04, -0.012), socket + Vector3(0.04, 0.04, 0.0), Color(0.86, 0.84, 0.78))
	f.box("phone_plastic", socket + Vector3(-0.012, -0.008, 0.0), socket + Vector3(0.012, 0.008, 0.022), Color(0.7, 0.68, 0.62))


## An open register at `at` on a top, its pages to be read from +z turned by
## `yaw`: cloth boards, two page blocks rising to the gutter, ruled pages with
## writing (drawn by MillKit.log_pages_texture), and a ribbon.
static func register(f: MillKit, at: Vector3, yaw: float, cover := Color(0.18, 0.26, 0.2)) -> void:
	var b := Basis(Vector3.UP, yaw)
	var w := 0.25                 # one page's width
	var d := 0.33                 # the page's height, across the top
	f.obox("fabric", Transform3D(b, at + b * Vector3(0, 0.004, 0)), Vector3(w * 2.0 + 0.03, 0.008, d + 0.02), cover)
	for side: float in [-1.0, 1.0]:
		# a page block, thicker towards the gutter
		f.obox("plaster", Transform3D(b, at + b * Vector3(side * w * 0.5, 0.012, 0)), Vector3(w - 0.01, 0.01, d - 0.01), Color(0.86, 0.83, 0.74))
		# the top page: a curve from the fore-edge up over the block and down into the gutter
		var n := 8
		for i in n:
			var u0 := float(i) / n
			var u1 := float(i + 1) / n
			var x0 := side * (w - u0 * w)
			var x1 := side * (w - u1 * w)
			var y0 := 0.018 + 0.012 * sin(u0 * PI * 0.8) - 0.012 * pow(u0, 6.0)
			var y1 := 0.018 + 0.012 * sin(u1 * PI * 0.8) - 0.012 * pow(u1, 6.0)
			var ua := 0.5 + side * (0.5 - 0.5 * u0)    # left page: u 0..0.5, right: 1..0.5
			var ub := 0.5 + side * (0.5 - 0.5 * u1)
			var a := at + b * Vector3(x0, y0, -d * 0.5)
			var bb := at + b * Vector3(x1, y1, -d * 0.5)
			var c := at + b * Vector3(x1, y1, d * 0.5)
			var dd := at + b * Vector3(x0, y0, d * 0.5)
			if side < 0.0:
				f.quad("log_pages", dd, c, bb, a, Vector2(ua, 1), Vector2(ub, 1), Vector2(ub, 0), Vector2(ua, 0))
			else:
				f.quad("log_pages", a, bb, c, dd, Vector2(ua, 0), Vector2(ub, 0), Vector2(ub, 1), Vector2(ua, 1))
	# a ribbon marker out of the gutter, over the near edge
	f.obox("fabric", Transform3D(b * Basis(Vector3.UP, 0.12), at + b * Vector3(0.012, 0.011, d * 0.5 + 0.02)), Vector3(0.008, 0.002, 0.07), Color(0.55, 0.12, 0.1))


## A ballpoint pen lying at `at`, pointing `yaw`.
static func pen(f: MillKit, at: Vector3, yaw: float) -> void:
	var dir := Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.14)
	var p := at + Vector3(0, 0.0045, 0) - dir * 0.5
	f.cylinder("plastic", p, dir * 0.8, 0.0045, 6, Color(0.12, 0.16, 0.42))
	f.cylinder("chrome", p + dir * 0.8, dir * 0.2, 0.0035, 6, Color(0.8, 0.8, 0.8), true, 0.001)
	f.rod("chrome", p + dir * 0.05 + Vector3(0, 0.005, 0), p + dir * 0.3 + Vector3(0, 0.005, 0), 0.0012, 3)


## The reception desk behind the counter, set up as it was left: the patient
## log open in front of the chair, a pen on it, the phone at the right hand
## (its cord run behind the desk to a socket on the counter's back), the
## monitor and keyboard to the left, the top drawer left open.
static func reception_desk(f: MillKit) -> Vector3:
	var top := F + 0.76
	var front := desk(f, DESK_LO, DESK_HI, top, 0.19, "laminate")
	register(f, LOG_BOOK, 0.08)
	pen(f, LOG_BOOK + Vector3(0.17, 0.028, 0.03), 2.2)
	desk_phone(f, Vector3(32.12, top, 141.78), -0.75, Vector3(32.3, F + 0.32, 141.45), DESK_LO.y)
	# the monitor, turned to the chair, and its keyboard
	var mb := Basis(Vector3.UP, PI - 0.4)
	var mc := Vector3(30.25, top, 141.82)
	f.obox("painted", Transform3D(mb, mc + mb * Vector3(0, 0.03, 0)), Vector3(0.3, 0.06, 0.28), Color(0.7, 0.67, 0.58))
	f.obox("painted", Transform3D(mb, mc + mb * Vector3(0, 0.24, 0.02)), Vector3(0.38, 0.34, 0.36), Color(0.74, 0.7, 0.6))
	f.obox("dark", Transform3D(mb, mc + mb * Vector3(0, 0.25, -0.162)), Vector3(0.3, 0.24, 0.01))
	var kb := Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, -0.06)
	f.obox("plastic", Transform3D(kb, Vector3(30.55, top + 0.014, 142.02)), Vector3(0.44, 0.025, 0.16), Color(0.8, 0.78, 0.7))
	return front

static func _lobby(f: MillKit) -> void:
	# reception: a counter with a return, a lower desk behind it, its things left as they were
	f.box("plywood", Vector3(29.6, F, 141.0), Vector3(33.0, F + 1.02, 141.45), Color(0.6, 0.46, 0.34), true)
	bevel_slab(f, "laminate", Vector3(29.5, F + 1.02, 140.92), Vector3(33.1, F + 1.08, 141.55), 0.008, WOOD_TOP, WOOD_TOP.lightened(0.18))
	f.box("plywood", Vector3(32.55, F, 141.45), Vector3(33.0, F + 1.02, 143.6), Color(0.6, 0.46, 0.34), true)
	bevel_slab(f, "laminate", Vector3(32.48, F + 1.02, 141.55), Vector3(33.08, F + 1.08, 143.68), 0.008, WOOD_TOP, WOOD_TOP.lightened(0.18))
	reception_desk(f)
	for i in 5:
		f.obox("paper", Transform3D(Basis(Vector3.UP, 0.2 * i - 0.4), Vector3(29.9 + i * 0.3, F + 1.083 + i * 0.002, 141.2)), Vector3(0.21, 0.004, 0.29), Color(0.9, 0.88, 0.82))
	chair(f, DESK_CHAIR, PI + 0.22)      # pulled in to the desk, turned a little to the phone
	# a four-drawer filing cabinet in grey enamel, its top drawer the one in use
	var fc := Color(0.46, 0.48, 0.46)
	f.box("room_metal", Vector3(32.1, F, 145.52), Vector3(33.0, F + 1.3, 146.18), fc, true)
	drawer_fronts(f, "room_metal", 32.1, 33.0, 145.52, -1.0, [[F + 0.06, F + 0.36], [F + 0.37, F + 0.67], [F + 0.68, F + 0.98], [F + 0.99, F + 1.28]], fc, 3)
	# the waiting rows, facing the counter; one chair knocked over
	for row: float in [22.2, 23.8, 25.4]:
		f.box("chrome", Vector3(row - 0.03, F + 0.3, 139.6), Vector3(row + 0.03, F + 0.36, 144.0), Color(0.6, 0.6, 0.6))
		for i in 8:
			var z := 139.8 + i * 0.55
			if row == 23.8 and i == 5:
				chair(f, Vector3(row + 0.5, F + 0.02, z), PI / 2.0 + 0.6, 1.45)
				continue
			chair(f, Vector3(row, F, z), PI / 2.0)
	table(f, Vector3(24.6, F, 145.3), 1.0, 0.55, 0.42)
	for i in 3:
		f.obox("plaster", Transform3D(Basis(Vector3.UP, i * 0.7), Vector3(24.4 + i * 0.2, F + 0.425 + i * 0.006, 145.3)), Vector3(0.21, 0.005, 0.28),
			[Color(0.7, 0.3, 0.25), Color(0.3, 0.45, 0.6), Color(0.85, 0.8, 0.6)][i] as Color)
	plant(f, Vector3(20.5, F, 139.1), 1)
	plant(f, Vector3(36.9, F, 139.1), 2)
	plant(f, Vector3(36.9, F, 145.7), 3)
	# the notice board on the wall by the hall, papers curling
	f.box("varnish", Vector3(21.0, F + 1.25, 146.16), Vector3(23.6, F + 2.15, 146.2), Color(0.55, 0.4, 0.26))
	for i in 9:
		var px := 21.15 + (i % 5) * 0.48
		var py := F + 1.35 + (i / 5) * 0.4 + (i % 2) * 0.05
		f.box("plaster", Vector3(px, py, 146.14), Vector3(px + 0.21 + (i % 3) * 0.04, py + 0.29, 146.16), Color(0.9, 0.88, 0.8) if i % 4 else Color(0.85, 0.78, 0.55))
	# a clock on the east wall, stopped
	f.cylinder("plaster", Vector3(37.4, F + 2.55, 142.9), Vector3(-0.04, 0, 0), 0.18, 20, Color(0.95, 0.94, 0.9))
	f.cylinder("dark", Vector3(37.35, F + 2.55, 142.9), Vector3(-0.012, 0, 0), 0.19, 20)
	f.obox("dark", Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(37.34, F + 2.58, 142.9)), Vector3(0.008, 0.12, 0.012))
	f.obox("dark", Transform3D(Basis(Vector3.RIGHT, -1.9), Vector3(37.34, F + 2.55, 142.86)), Vector3(0.008, 0.09, 0.012))
	wheelchair(f, Vector3(27.6, F, 145.0), 2.4)


static func wheelchair(f: MillKit, at: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	f.obox("fabric", Transform3D(b, at + b * Vector3(0, 0.5, 0)), Vector3(0.45, 0.05, 0.42), Color(0.3, 0.3, 0.32))
	f.obox("fabric", Transform3D(b * Basis(Vector3.RIGHT, -0.15), at + b * Vector3(0, 0.78, -0.22)), Vector3(0.45, 0.45, 0.03), Color(0.3, 0.3, 0.32))
	for side: float in [-1.0, 1.0]:
		f.cylinder("rubber", at + b * Vector3(side * 0.3, 0.3, -0.08), b * Vector3(side * 0.03, 0, 0), 0.3, 16)
		f.rod("chrome", at + b * Vector3(side * 0.24, 0.5, 0.2), at + b * Vector3(side * 0.24, 0.1, 0.32), 0.012, 5)
		f.rod("chrome", at + b * Vector3(side * 0.24, 1.0, -0.26), at + b * Vector3(side * 0.24, 0.5, -0.2), 0.012, 5)
		f.cylinder("rubber", at + b * Vector3(side * 0.22, 0.0, 0.32), Vector3(0, 0.08, 0), 0.04, 8)
	f.collider_box(Transform3D(b, at + b * Vector3(0, 0.5, 0)), Vector3(0.7, 1.0, 0.7))


static func exam_room(f: MillKit, x0: float, x1: float, couch_west: bool, seed: int) -> void:
	var z0 := 146.4
	var z1 := 150.6
	var cx := x0 + 0.75 if couch_west else x1 - 0.75
	# the couch: a padded top on a cream frame, the head raised
	f.box("painted", Vector3(cx - 0.35, F, 147.0), Vector3(cx + 0.35, F + 0.62, 149.0), CREAM, true)
	f.box("plastic", Vector3(cx - 0.36, F + 0.62, 147.0), Vector3(cx + 0.36, F + 0.74, 148.5), Color(0.55, 0.85, 0.85))
	f.obox("plastic", Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(cx, F + 0.86, 148.7)), Vector3(0.72, 0.1, 0.62), Color(0.55, 0.85, 0.85))
	f.box("linen", Vector3(cx - 0.3, F + 0.745, 147.1), Vector3(cx + 0.3, F + 0.75, 148.4), Color(0.9, 0.9, 0.86))
	# glass-fronted cabinet on the lobby side, bottles inside; a sink on the other wall
	var gx := x1 - 1.9 if couch_west else x0 + 0.3
	cabinet(f, Vector3(gx, F, z0 + 0.02), Vector3(gx + 1.5, F + 1.9, z0 + 0.42), 1)
	for i in 7:
		f.cylinder("glass_clear", Vector3(gx + 0.2 + i * 0.18, F + 1.35, z0 + 0.25), Vector3(0, 0.14 + (i % 3) * 0.04, 0), 0.035, 8)
	var sx := x1 - 0.25 if couch_west else x0 + 0.25
	f.box("plaster", Vector3(sx - 0.25, F + 0.78, 149.4), Vector3(sx + 0.25, F + 0.9, 150.0), Color(0.95, 0.94, 0.9), true)
	f.box("dark", Vector3(sx - 0.18, F + 0.899, 149.5), Vector3(sx + 0.18, F + 0.9, 149.9))
	f.rod("chrome", Vector3(sx + (0.22 if couch_west else -0.22), F + 0.9, 149.7), Vector3(sx + (0.22 if couch_west else -0.22), F + 1.12, 149.7), 0.012, 5)
	f.rod("chrome", Vector3(sx + (0.22 if couch_west else -0.22), F + 1.12, 149.7), Vector3(sx + (0.1 if couch_west else -0.1), F + 1.1, 149.7), 0.01, 5)
	# a folding screen, and a stool (in the second room, knocked over)
	var px := cx + (1.0 if couch_west else -1.0)
	for i in 3:
		var a := -0.5 + i * 0.5
		var p := Vector3(px + (i - 1) * 0.5, F, 149.4 + absf(i - 1) * 0.15)
		f.obox("painted", Transform3D(Basis(Vector3.UP, a), p + Vector3(0, 0.9, 0)), Vector3(0.52, 1.8, 0.03), CREAM)
		f.obox("linen", Transform3D(Basis(Vector3.UP, a), p + Vector3(0, 0.95, 0.02)), Vector3(0.44, 1.5, 0.01), Color(0.7, 0.8, 0.76))
	var stool := Vector3((x0 + x1) * 0.5, F, 148.1)
	if seed == 2:
		f.cylinder("plastic", stool + Vector3(0, 0.2, 0), Vector3(0.5, 0.05, 0), 0.17, 12)
	else:
		f.cylinder("plastic", stool + Vector3(0, 0.5, 0), Vector3(0, 0.05, 0), 0.17, 12)
		f.rod("chrome", stool, stool + Vector3(0, 0.5, 0), 0.02, 6)
	# an examination lamp on a stand
	var lp := Vector3(cx + (0.6 if couch_west else -0.6), F, 147.2)
	f.rod("chrome", lp, lp + Vector3(0, 1.6, 0), 0.015, 6)
	f.rod("chrome", lp + Vector3(0, 1.6, 0), lp + Vector3(-0.35 if couch_west else 0.35, 1.75, 0.25), 0.012, 5)
	f.cylinder("painted", lp + Vector3(-0.35 if couch_west else 0.35, 1.68, 0.25), Vector3(0, 0.12, 0), 0.12, 12, CREAM, true, 0.06)


static func _exam_rooms(f: MillKit) -> void:
	exam_room(f, X0, 25.0, true, 1)
	exam_room(f, 29.6, 33.0, false, 2)
	# a trolley left in the hall between them
	var g := Vector3(27.3, F, 148.4)
	f.box("painted", g + Vector3(-0.32, 0.7, -0.95), g + Vector3(0.32, 0.76, 0.95), CREAM, true)
	f.box("linen", g + Vector3(-0.3, 0.76, -0.9), g + Vector3(0.3, 0.84, 0.9), Color(0.7, 0.68, 0.62))
	for sx: float in [-0.28, 0.28]:
		for sz: float in [-0.9, 0.9]:
			f.rod("chrome", g + Vector3(sx, 0.08, sz), g + Vector3(sx, 0.7, sz), 0.015, 5)
			f.cylinder("rubber", g + Vector3(sx, 0, sz), Vector3(0, 0.08, 0), 0.04, 8)


static func _ward(f: MillKit) -> void:
	# Four beds along the north wall, all on the dressed bed the nearest one
	# (WARD_HERO) was built with, each left differently: a blanket kicked to
	# one side, one pulled straight, one bed stripped to its mattress with the
	# blanket folded at its foot (MillWingDetail._ward). Lockers between them,
	# privacy curtains on ceiling tracks gathered to different widths.
	for i in 4:
		var x := 25.4 + i * 2.2
		var head := Vector3(x, F, Z1 - 0.12)
		bed(f, head, PI, false, false, "room_metal")
		match i:
			0: dressed_bed(f, head, PI, 0.3, 3, Color(0.64, 0.56, 0.44), 0.7, false, false)   # tan blanket, its corner off the wall side
			1: dressed_bed(f, head, PI, -0.42, 1)                                          # the hero: blue, the corner toward the door
			2: stripped_bed(f, head, PI)
			3: dressed_bed(f, head, PI, -0.12, 5, Color(0.52, 0.6, 0.5), 1.35, true, false)  # green, pulled nearly straight, the pillow slept on
		locker(f, Vector3(x + 0.6, F, Z1 - 0.55), Vector3(x + 1.05, F + 0.8, Z1 - 0.1), i == WARD_HERO or i == 3)
		if i == WARD_HERO:
			enamel_tray(f, Vector3(x + 0.84, F + 0.8, Z1 - 0.4), 0.12)
		if i < 3:
			# the curtain between this bed and the next, gathered toward the wall
			var open: float = [0.26, 0.42, 0.62][i]
			var cloth: float = [2.1, 2.4, 2.9][i]
			privacy_curtain(f, Vector3(x + 1.1, F, Z1 - 0.05), Vector3(x + 1.1, F, Z1 - 2.3), G_TOP - 0.3, G_TOP, open, cloth,
				[Color(0.6, 0.72, 0.68), Color(0.62, 0.74, 0.68), Color(0.58, 0.7, 0.7)][i] as Color, [8, 2, 11][i] as int)
	# the long curtain across the foot of the west beds, bunched at the west wall
	privacy_curtain(f, Vector3(24.4, F, 154.5), Vector3(30.0, F, 154.5), G_TOP - 0.3, G_TOP, 0.3, 3.2, Color(0.6, 0.72, 0.7), 7)
	# a drip stand by the second bed
	var d := Vector3(26.9, F, 155.2)
	f.rod("chrome", d, d + Vector3(0, 1.9, 0), 0.012, 5)
	f.rod("chrome", d + Vector3(-0.15, 1.85, 0), d + Vector3(0.15, 1.85, 0), 0.01, 4)
	for a in 5:
		f.rod("chrome", d, d + Vector3(cos(a * 1.256) * 0.25, 0.02, sin(a * 1.256) * 0.25), 0.012, 4)


static func _corridors(f: MillKit) -> void:
	# handrails along the ground corridor, a bench and a coat stand in the vestibule
	for r: Array in [[150.86, 20.2, 21.9], [150.86, 23.3, 30.9], [150.86, 32.3, 32.9], [152.94, 24.3, 26.9], [152.94, 28.5, 32.9]]:
		f.rod("varnish", Vector3(r[1], F + 0.9, r[0]), Vector3(r[2], F + 0.9, r[0]), 0.025, 6, Color(0.55, 0.4, 0.28))
	f.box("varnish", Vector3(X0 + 0.06, F + 0.42, 153.6), Vector3(X0 + 0.5, F + 0.47, 155.8), WOOD_TOP, true)
	for z: float in [153.8, 155.6]:
		f.box("painted", Vector3(X0 + 0.1, F, z - 0.03), Vector3(X0 + 0.46, F + 0.42, z + 0.03), Color(0.3, 0.3, 0.29))
	var cs := Vector3(23.6, F, 153.6)
	f.rod("varnish", cs, cs + Vector3(0, 1.8, 0), 0.025, 6, Color(0.45, 0.32, 0.22))
	for a in 4:
		f.rod("varnish", cs + Vector3(0, 1.65, 0), cs + Vector3(cos(a * 1.57) * 0.18, 1.75, sin(a * 1.57) * 0.18), 0.012, 4, Color(0.45, 0.32, 0.22))
	f.obox("fabric", Transform3D(Basis(Vector3.UP, 0.4), cs + Vector3(0.12, 1.25, 0.08)), Vector3(0.36, 0.8, 0.12), Color(0.3, 0.32, 0.36))
	# upstairs: a bench and a fire extinguisher in the corridor
	f.box("varnish", Vector3(21.0, U + 0.42, 148.1), Vector3(23.0, U + 0.47, 148.55), WOOD_TOP, true)
	f.cylinder("painted", Vector3(32.8, U + 0.25, 146.55), Vector3(0, 0.55, 0), 0.08, 10, Color(0.7, 0.1, 0.08))
	f.box("painted", Vector3(33.3, U + 0.42, 155.6), Vector3(35.0, U + 0.47, 156.1), Color(0.3, 0.3, 0.29), true)


static func _training_room(f: MillKit) -> void:
	# benches round two walls, set with instruments, as in a works test lab
	bench(f, Vector3(X0, U, 139.2), Vector3(X0 + 0.85, U, 145.6))
	bench(f, Vector3(21.0, U, 145.35), Vector3(29.9, U, 146.2))
	var seed := 3
	var z := 139.5
	while z < 145.2:
		seed += 1
		if seed % 4 != 0:
			instrument(f, Vector3(X0 + 0.42, U + 0.9, z), PI / 2.0, seed)
		z += 0.75
	var x := 21.4
	while x < 29.6:
		seed += 1
		if seed % 5 != 0:
			instrument(f, Vector3(x, U + 0.9, 145.78), PI, seed)
		x += 0.8
	# a tripod by the west bench
	var tp := Vector3(21.6, U, 140.2)
	for a in 3:
		f.rod("chrome", tp + Vector3(cos(a * 2.09) * 0.35, 0, sin(a * 2.09) * 0.35), tp + Vector3(0, 1.35, 0), 0.012, 4)
	f.box("painted", tp + Vector3(-0.12, 1.35, -0.08), tp + Vector3(0.12, 1.5, 0.16), Color(0.2, 0.2, 0.2))
	# two long runs of tables down the room, chairs at them, some pushed back
	for row: float in [141.3, 143.4]:
		for i in 3:
			table(f, Vector3(23.6 + i * 2.45, U, row), 2.4, 0.8)
	var k := 0
	for i in 6:
		var cx := 22.9 + i * 1.18
		k += 1
		chair(f, Vector3(cx, U, 140.5 - (0.25 if k % 3 == 0 else 0.0)), 0.15 * ((k % 3) - 1))
		if i % 2 == 0:
			chair(f, Vector3(cx + 0.4, U, 144.2), PI + 0.1 * (k % 3))
	# the lecturer's stand at the front
	var lec := Vector3(31.9, U, 142.4)
	f.box("varnish", lec + Vector3(-0.3, 0, -0.25), lec + Vector3(0.3, 1.0, 0.25), Color(0.5, 0.36, 0.24), true)
	f.obox("varnish", Transform3D(Basis(Vector3.FORWARD, 0.35), lec + Vector3(0.02, 1.08, 0)), Vector3(0.7, 0.04, 0.56), WOOD_TOP)
	for c in 3:
		fan(f, Vector3(23.6 + c * 3.4, U_TOP, 142.4), 0.3 * c)


static func _office(f: MillKit) -> void:
	table(f, Vector3(35.2, U, 142.4), 1.6, 0.8)
	chair(f, Vector3(35.2, U, 143.3), PI)
	f.obox("painted", Transform3D(Basis(Vector3.UP, 0.15), Vector3(34.9, U + 0.84, 142.3)), Vector3(0.45, 0.16, 0.38), Color(0.35, 0.36, 0.34))
	f.box("plaster", Vector3(35.4, U + 0.76, 142.1), Vector3(35.7, U + 0.8, 142.5), Color(0.9, 0.88, 0.8))
	cabinet(f, Vector3(36.8, U, 145.5), Vector3(37.38, U + 1.35, 146.18), 0, Color(0.48, 0.5, 0.48))
	shelf_unit(f, Vector3(33.25, U, 139.2), Vector3(33.65, U + 2.0, 141.6), 17)
	fan(f, Vector3(35.3, U_TOP, 142.4), 1.0)


static func _records(f: MillKit) -> void:
	var seed := 5
	for sx: float in [21.0, 22.6]:
		shelf_unit(f, Vector3(sx, U, 149.6), Vector3(sx + 0.45, U + 2.1, 155.8), seed)
		seed += 11
	shelf_unit(f, Vector3(24.0, U, 149.6), Vector3(24.45, U + 2.1, 155.8), seed)
	shelf_unit(f, Vector3(X0 + 0.08, U, 149.0), Vector3(X0 + 0.48, U + 2.1, 156.6), seed + 4)
	var z := 149.2
	while z < 156.2:
		cabinet(f, Vector3(25.95, U, z), Vector3(26.38, U + 1.32, z + 0.5), 0, Color(0.5, 0.52, 0.5))
		for d in 4:
			f.box("chrome", Vector3(25.93, U + 0.22 + d * 0.32, z + 0.2), Vector3(25.95, U + 0.25 + d * 0.32, z + 0.3), Color(0.7, 0.7, 0.7))
		z += 0.52
	# a drawer pulled out, files spilled on the floor
	for i in 6:
		f.obox("plaster", Transform3D(Basis(Vector3.UP, i * 0.9), Vector3(25.3 + (i % 3) * 0.15, U + 0.005 + i * 0.003, 152.0 + (i / 3) * 0.3)),
			Vector3(0.22, 0.006, 0.3), Color(0.85, 0.8, 0.62))


static func _staff_room(f: MillKit) -> void:
	table(f, Vector3(29.8, U, 152.6), 1.8, 0.9)
	chair(f, Vector3(29.2, U, 151.7), 0.0)
	chair(f, Vector3(30.4, U, 151.7), 0.3)
	chair(f, Vector3(29.2, U, 153.5), PI)
	chair(f, Vector3(30.8, U, 153.9), PI - 0.6)
	for i in 3:
		f.cylinder("plaster", Vector3(29.4 + i * 0.35, U + 0.76, 152.5 + (i % 2) * 0.2), Vector3(0, 0.1, 0), 0.04, 10, Color(0.92, 0.9, 0.86))
	# the kitchen counter along the north wall, a kettle, the fridge
	f.box("plywood", Vector3(27.0, U, 156.05), Vector3(30.0, U + 0.86, 156.64), Color(0.62, 0.6, 0.56), true)
	f.box("varnish", Vector3(26.95, U + 0.86, 156.0), Vector3(30.05, U + 0.9, 156.64), Color(0.5, 0.5, 0.48))
	f.cylinder("chrome", Vector3(27.6, U + 0.9, 156.3), Vector3(0, 0.22, 0), 0.09, 12, Color.WHITE, true, 0.07)
	f.box("painted", Vector3(30.2, U, 156.0), Vector3(30.9, U + 1.6, 156.64), Color(0.88, 0.87, 0.82), true)
	# a sofa against the east wall
	f.box("fabric", Vector3(32.2, U, 149.6), Vector3(32.98, U + 0.42, 151.9), Color(0.4, 0.3, 0.24), true)
	f.box("fabric", Vector3(32.75, U + 0.42, 149.6), Vector3(32.98, U + 0.85, 151.9), Color(0.4, 0.3, 0.24))
	for z: float in [149.6, 151.75]:
		f.box("fabric", Vector3(32.2, U + 0.42, z), Vector3(32.98, U + 0.6, z + 0.15), Color(0.38, 0.28, 0.22))
	# lockers by the door
	for i in 4:
		var lz := 149.3 + i * 0.5
		f.box("painted", Vector3(26.6, U, lz), Vector3(27.05, U + 1.85, lz + 0.48), Color(0.32, 0.38, 0.42), true)
	fan(f, Vector3(29.8, U_TOP, 152.6), 0.7)


# --- Lights and signs -------------------------------------------------------------------

## The reception desk's key light: a broad, soft spot from the tube fixture at
## `at`, aimed across the desktop so its top and the chair's near side are the
## brightest things in the lobby from the doorway. It dims with the tube (the
## mill's horror takes both), and it is the only shadowed light on the desk.
static func _desk_light(mi: MillInterior, root: Node3D, at: Vector3, mat: Material, seed: float) -> void:
	var spot := SpotLight3D.new()
	spot.position = at + Vector3(-0.35, -0.16, -0.15)      # the fixture's west end, by the chair's side
	root.add_child(spot)
	spot.look_at_from_position(spot.position, DESK_TOP + Vector3(0.1, 0, -0.1), Vector3.UP)
	spot.light_color = TUBE.lerp(Color(1.0, 0.97, 0.9), 0.35)
	spot.light_energy = 3.8
	spot.spot_range = 5.0
	spot.spot_angle = 34.0
	spot.spot_angle_attenuation = 0.55      # a wide, soft-edged pool, not a stage spot
	spot.spot_attenuation = 0.9
	spot.light_size = 0.35                   # a long tube: soft-edged shadows
	spot.shadow_enabled = true
	spot.shadow_bias = 0.04
	spot.light_specular = 0.6
	spot.light_volumetric_fog_energy = 0.4
	spot.light_bake_mode = Light3D.BAKE_DISABLED
	mi.flickers.append({"light": spot, "mat": null, "base": 3.8, "emit": 0.0, "seed": seed, "kind": "lamp"})


## Ceiling tubes: [x, z, floor, failing].
const TUBES := [
	[23.2, 141.2, "G", false], [27.6, 141.2, "G", false], [31.2, 143.6, "G", true], [23.2, 144.6, "G", false],
	[22.5, 148.5, "G", false], [27.3, 148.4, "G", false], [31.3, 148.5, "G", true],
	[23.0, 151.9, "G", false], [30.0, 151.9, "G", false], [22.0, 155.0, "G", false],
	[25.8, 155.0, "G", false], [28.7, 155.0, "G", false], [31.4, 155.0, "G", true], [34.1, 150.5, "G", false], [36.3, 155.6, "U", false],
	[24.6, 142.4, "U", false], [29.0, 142.4, "U", true], [35.3, 141.0, "U", false],
	[24.0, 147.5, "U", false], [31.0, 147.5, "U", false], [35.3, 147.8, "U", false],
	[22.4, 152.8, "U", false], [25.2, 153.6, "U", true], [29.8, 151.0, "U", false],
]


static func _lights(mi: MillInterior, root: Node3D) -> void:
	var fix := MillKit.new()
	var i := 0
	for t: Array in TUBES:
		i += 1
		var ceiling := G_TOP if t[2] == "G" else U_TOP
		var at := Vector3(t[0], ceiling, t[1])
		fix.box("painted", at + Vector3(-0.65, -0.1, -0.09), at + Vector3(0.65, -0.02, 0.09), CREAM)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.95, 0.98, 0.96)
		mat.emission_enabled = true
		mat.emission = TUBE
		mat.emission_energy_multiplier = 3.2
		var tube := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.018
		cm.bottom_radius = 0.018
		cm.height = 1.2
		cm.material = mat
		tube.mesh = cm
		tube.rotation.z = PI / 2.0
		tube.position = at + Vector3(0, -0.13, 0)
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(tube)
		var here := Vector2(t[0], t[1])
		var key: bool = t[2] == "G" and here == KEY_TUBE
		var dim: bool = t[2] == "G" and here == DIM_TUBE
		var base := 0.7 if key else (0.5 if dim else 1.35)
		var emit := 4.2 if key else (1.0 if dim else 3.2)
		mat.emission_energy_multiplier = emit
		var light := MillBuild.omni(root, at + Vector3(0, -0.35, 0), TUBE, base, 7.0, i % 6 == 1)
		light.distance_fade_enabled = true
		light.distance_fade_begin = 30.0
		light.distance_fade_length = 8.0
		var kind: String = "tube" if t[3] and not key else "lamp"
		mi.flickers.append({"light": light, "mat": mat, "base": base, "emit": emit, "seed": 40.0 + i * 3.7, "kind": kind})
		if key:
			_desk_light(mi, root, at, mat, 40.0 + i * 3.7)
		if kind == "tube":
			mi.sound_at("buzz", at, -20.0, true, root)
	fix.build(root, "wing_tube_fixtures", false)


static func _signs(mi: MillInterior, root: Node3D) -> void:
	var board := Color(0.86, 0.84, 0.76)
	var ink := Color(0.1, 0.2, 0.24)
	# hanging over the lobby, lettered both ways
	for s: Array in [["RECEPTION", Vector3(31.3, G_TOP - 0.55, 140.7)], ["WAITING", Vector3(23.8, G_TOP - 0.55, 141.8)]]:
		var at: Vector3 = s[1]
		var k := MillKit.new()
		k.rod("chrome", at + Vector3(-0.35, 0.15, 0), at + Vector3(-0.35, 0.55, 0), 0.006, 3)
		k.rod("chrome", at + Vector3(0.35, 0.15, 0), at + Vector3(0.35, 0.55, 0), 0.006, 3)
		k.build(root, "wing_sign_wires", false)
		MillGuide.plaque(root, at, 0.0, s[0], board, ink)
		MillGuide.plaque(root, at - Vector3(0, 0, 0.04), PI, s[0], board, ink)
	# over the doors
	MillGuide.plaque(root, Vector3(22.6, F + 2.55, 150.86), 0.0, "EXAM 1", board, ink)
	MillGuide.plaque(root, Vector3(31.6, F + 2.55, 150.86), 0.0, "EXAM 2", board, ink)
	MillGuide.plaque(root, Vector3(27.7, F + 2.55, 152.94), PI, "WARD", board, ink)
	MillGuide.plaque(root, Vector3(32.94, F + 2.55, 151.9), -PI / 2.0, "STAIRS", board, ink)
	MillGuide.plaque(root, Vector3(34.2, F + 2.55, 146.14), PI, "STAIRS  ·  FIRST FLOOR", board, ink)
	MillGuide.plaque(root, Vector3(27.3, F + 3.1, 146.14), PI, "TREATMENT ROOMS", board, ink)
	MillGuide.plaque(root, Vector3(22.8, F + 2.55, Z1 - 0.08), PI, "WEAVING SHED", board, ink)
	MillGuide.plaque(root, Vector3(31.2, U + 2.55, 146.46), 0.0, "TRAINING ROOM", board, ink)
	MillGuide.plaque(root, Vector3(35.2, U + 2.55, 146.46), 0.0, "OFFICE", board, ink)
	MillGuide.plaque(root, Vector3(25.2, U + 2.55, 148.54), PI, "RECORDS", board, ink)
	MillGuide.plaque(root, Vector3(28.6, U + 2.55, 148.54), PI, "STAFF ROOM", board, ink)
	# the ways out: back into the spinning hall, and on into the weaving shed
	MillGuide.exit_sign(mi, root, Vector3(X0 + 0.08, MillGuide.WING_DOOR_B.end.y + 0.3, 151.9), PI / 2.0, "EXIT")
	MillGuide.exit_sign(mi, root, Vector3(22.8, MillGuide.WING_DOOR_C.end.y + 0.25, Z1 - 0.1), PI, "EXIT")
