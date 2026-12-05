class_name MillWingDetail
extends RefCounted
## The east wing, finished and lived in (MillWing.build calls build()):
##
## - every doorway framed, and real doors standing open in the room doorways
##   (wired glass in some, kick plates, handles);
## - walls: grime along every skirting, scuffs down the corridors, cracks,
##   plaster fallen off to the brick, mould up by the ceilings, rain run down
##   under the windows; ceilings: water stains, vents, smoke detectors, the
##   pipes run along the corridors;
## - cast-iron radiators under the windows, switches by the doors, sockets,
##   the conduit up from them;
## - what was left in each room: papers, a tipped bin, a water cooler and a
##   wet-floor sign in the lobby; scales and bins in the treatment rooms; a
##   laundry cart and bedside things in the ward; a mop bucket, a trolley and
##   a hose reel in the corridor; a chalkboard and a projector in the training
##   room; a calendar and boxes in the office; a step ladder in records; mugs
##   and a radio in the staff room.

const F := MillWing.F
const U := MillWing.U
const G_TOP := MillWing.G_TOP
const U_TOP := MillWing.U_TOP
const CREAM := MillWing.CREAM
const HOUSE := "res://assets/house/house_"
const MILL_TEX := "res://assets/mill/textures/"
const DOOR_WOOD := Color(0.5, 0.38, 0.26)

## Rooms: name, floor, x0, z0, x1, z1.
const ROOMS := [
	["lobby", F, 20.0, 138.6, 37.4, 146.2], ["exam1", F, 20.0, 146.4, 25.0, 150.6], ["hall", F, 25.2, 146.4, 29.4, 150.6],
	["exam2", F, 29.6, 146.4, 33.0, 150.6], ["corridor", F, 20.0, 150.8, 33.0, 153.0], ["vestibule", F, 20.0, 153.2, 24.0, 156.7],
	["ward", F, 24.2, 153.2, 33.0, 156.7], ["stairs", F, 33.2, 146.4, 35.0, 156.7],
	["lab", U, 20.0, 138.6, 33.0, 146.2], ["office", U, 33.2, 138.6, 37.4, 146.2], ["upper", U, 20.0, 146.4, 33.0, 148.6],
	["records", U, 20.0, 148.8, 26.4, 156.7], ["staff", U, 26.6, 148.8, 33.0, 156.7],
]

## Doorways: [hinge end x/z, along wall (true: the wall runs along x), wall
## centre line, width, floor, side the door opens to (+1/-1 across the wall,
## 0: a frame only), how far it stands open (degrees; negative: hung on the far
## jamb instead), wall thickness]. Each swing was chosen to clear what stands in the room.
const DOORS := [
	[22.0, true, 150.7, 1.2, F, -1, 168.0, 0.2], [31.0, true, 150.7, 1.2, F, -1, 168.0, 0.2],
	[27.0, true, 153.1, 1.4, F, 1, 165.0, 0.2], [33.5, true, 146.3, 1.4, F, 0, 0.0, 0.2],
	[151.1, false, 33.1, 1.6, F, 1, 165.0, 0.2],
	[30.6, true, 146.3, 1.2, U, -1, -165.0, 0.2], [34.6, true, 146.3, 1.2, U, -1, 165.0, 0.2],
	[24.6, true, 148.7, 1.2, U, 1, 165.0, 0.2], [28.0, true, 148.7, 1.2, U, 1, 160.0, 0.2],
	[151.0, false, 19.88, 1.8, F, 0, 0.0, 0.36], [22.0, true, 156.97, 1.6, F, 0, 0.0, 0.66],
]


static var _paper_spots: Array = []     # Transform3D of each paper on a floor or a table


static func build(mi: MillInterior, root: Node3D) -> void:
	_paper_spots.clear()
	var f := MillKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1957
	for d: Array in DOORS:
		_doorway(f, d, rng)
	_radiators(f)
	_services(f)
	_lobby(f, rng)
	_treatment(f, rng)
	_ward(f, rng)
	_corridor(f, rng)
	_lab(f, rng)
	_office(f, rng)
	_records(f, rng)
	_staff(f, rng)
	f.build(root, "wing_detail")
	_decals(root, rng)
	papers(root, _paper_spots, rng)
	_posters(root)
	for r: Array in ROOMS:
		var top: float = G_TOP if float(r[1]) == F else U_TOP
		PhotoTextures.cobwebs(root, r[2], r[3], r[4], r[5], top - 0.02, rng, 2)


# --- Doors -------------------------------------------------------------------------------

## A framed doorway, and its door standing open into the room on `opens` side.
static func _doorway(f: MillKit, d: Array, rng: RandomNumberGenerator) -> void:
	var a0: float = d[0]
	var along_x: bool = d[1]
	var t: float = d[2]
	var w: float = d[3]
	var y: float = d[4]
	var opens: int = d[5]
	var h := MillWing.DOOR_H
	var wall_t: float = d[7]
	var thick := wall_t + 0.06            # the architraves stand 3 cm proud of each face
	# architraves both sides: two jambs and a head, cream gloss
	for side: float in [-1.0, 1.0]:
		var face := t + side * (thick * 0.5)
		for jamb: float in [a0 - 0.07, a0 + w]:
			_bar(f, along_x, jamb, jamb + 0.07, face - 0.015, face + 0.015, y, y + h + 0.07, CREAM)
		_bar(f, along_x, a0 - 0.07, a0 + w + 0.07, face - 0.015, face + 0.015, y + h, y + h + 0.07, CREAM)
	if opens == 0:
		return
	# the door: a wooden leaf on its hinges, swung open against the wall, 80..105 degrees
	var leaf_w := w - 0.04
	var far := float(d[6]) < 0.0
	var swing := deg_to_rad(absf(float(d[6])) + rng.randf_range(-3.0, 3.0))
	var face_t := t + float(opens) * wall_t * 0.5
	var ha := a0 + w - 0.02 if far else a0 + 0.02
	var hinge := Vector3(ha, y, face_t) if along_x else Vector3(face_t, y, ha)
	var dir_along := (Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)) * (-1.0 if far else 1.0)
	var dir_across := (Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)) * float(opens)
	var leaf_dir := (dir_along * cos(swing) + dir_across * sin(swing)).normalized()
	var yaw := atan2(leaf_dir.x, leaf_dir.z) - PI / 2.0
	var b := Basis(Vector3.UP, yaw)
	var centre := hinge + leaf_dir * (leaf_w * 0.5) + dir_across * 0.02 + Vector3(0, 2.18 * 0.5 + 0.01, 0)
	var glazed := rng.randf() < 0.5
	if not glazed:
		f.obox("varnish", Transform3D(b, centre), Vector3(leaf_w, 2.18, 0.045), DOOR_WOOD, true)
	else:
		# the leaf in four pieces around its pane (y 0.175..0.725 up from the leaf's
		# middle, the middle 40% of its width), so the room shows through the glass
		var gw := leaf_w * 0.4
		var side_w := (leaf_w - gw) * 0.5
		f.obox("varnish", Transform3D(b, centre + Vector3(0, (-1.09 + 0.175) * 0.5, 0)), Vector3(leaf_w, 1.265, 0.045), DOOR_WOOD, true)
		f.obox("varnish", Transform3D(b, centre + Vector3(0, (0.725 + 1.09) * 0.5, 0)), Vector3(leaf_w, 0.365, 0.045), DOOR_WOOD, true)
		for sd: float in [-1.0, 1.0]:
			f.obox("varnish", Transform3D(b, centre + b * Vector3(sd * (gw + side_w) * 0.5, 0.45, 0)), Vector3(side_w, 0.55, 0.045), DOOR_WOOD, true)
		f.obox("glass_clear", Transform3D(b, centre + Vector3(0, 0.45, 0)), Vector3(leaf_w * 0.4, 0.55, 0.05))
		f.obox("varnish", Transform3D(b, centre + Vector3(0, 0.45 + 0.29, 0)), Vector3(leaf_w * 0.46, 0.04, 0.052), DOOR_WOOD * 0.85)
		f.obox("varnish", Transform3D(b, centre + Vector3(0, 0.45 - 0.29, 0)), Vector3(leaf_w * 0.46, 0.04, 0.052), DOOR_WOOD * 0.85)
	f.obox("chrome", Transform3D(b, centre - Vector3(0, 0.95, 0)), Vector3(leaf_w - 0.04, 0.2, 0.05), Color(0.62, 0.62, 0.6))
	var handle := hinge + leaf_dir * (leaf_w - 0.08) + Vector3(0, 1.0, 0)
	for s: float in [-1.0, 1.0]:
		var out := b * Vector3(0, 0, s * 0.06)
		f.rod("chrome", handle + out * 0.5, handle + out, 0.01, 5)
		f.rod("chrome", handle + out, handle + out - leaf_dir * 0.11, 0.01, 5)
	for hy: float in [0.25, 1.9]:
		f.cylinder("chrome", hinge + Vector3(0, hy, 0), Vector3(0, 0.1, 0), 0.012, 6)


## An axis-aligned bar on a wall: a along the wall, t across it.
static func _bar(f: MillKit, along_x: bool, a0: float, a1: float, t0: float, t1: float, y0: float, y1: float, col: Color) -> void:
	if along_x:
		f.box("painted", Vector3(a0, y0, t0), Vector3(a1, y1, t1), col)
	else:
		f.box("painted", Vector3(t0, y0, a0), Vector3(t1, y1, a1), col)


# --- Fittings ----------------------------------------------------------------------------

## Column radiators under the windows, on their pipes.
static func _radiators(f: MillKit) -> void:
	for w: Array in MillWing.WINDOWS:
		var yaw: float = w[0]
		if yaw != 0.0 and float(w[2]) == U and float(w[1]) > 149.2:
			continue                      # the window over the stairs: nothing under it but the drop
		var b := Basis(Vector3.UP, yaw)
		var floor_y: float = w[2]
		var width: float = float(w[3]) * 0.7
		var c := Vector3(float(w[1]), floor_y, MillWing.Z0) if yaw == 0.0 else Vector3(MillWing.X1, floor_y, float(w[1]))
		var n := int(width / 0.07)
		for i in n:
			var x := -width * 0.5 + (i + 0.5) * width / n
			f.obox("painted", Transform3D(b, c + b * Vector3(x, 0.47, 0.14)), Vector3(0.045, 0.62, 0.13), Color(0.8, 0.78, 0.72))
		for y: float in [0.18, 0.76]:
			f.obox("painted", Transform3D(b, c + b * Vector3(0, y, 0.14)), Vector3(width, 0.04, 0.05), Color(0.74, 0.72, 0.66))
		f.rod("iron", c + b * Vector3(-width * 0.5 - 0.05, 0.18, 0.14), c + b * Vector3(-width * 0.5 - 0.05, 0.0, 0.14), 0.016, 6, MillProps.RUST)
		f.cylinder("iron", c + b * Vector3(width * 0.5 + 0.06, 0.66, 0.14), Vector3(0, 0.1, 0), 0.025, 8, MillProps.RUST)
		f.collider_box(Transform3D(b, c + b * Vector3(0, 0.45, 0.14)), Vector3(width, 0.9, 0.16))


## Pipes along the corridor ceilings, switches by the doors, sockets and their conduit.
static func _services(f: MillKit) -> void:
	for run: Array in [[20.1, 32.9, 152.82, G_TOP], [20.1, 33.1, 148.42, U_TOP]]:
		for k in 2:
			var y: float = float(run[3]) - 0.16 - k * 0.14
			var r := 0.045 - k * 0.012
			f.rod("painted", Vector3(run[0], y, float(run[2]) - k * 0.03), Vector3(run[1], y, float(run[2]) - k * 0.03), r, 8, Color(0.78, 0.76, 0.7))
		var x: float = run[0] + 0.6
		while x < float(run[1]):
			f.box("iron", Vector3(x - 0.02, float(run[3]) - 0.34, float(run[2]) - 0.1), Vector3(x + 0.02, float(run[3]), float(run[2]) + 0.06), MillProps.RUST)
			x += 1.8
	# a switch by each room door, the conduit from it up the wall
	for d: Array in MillWingDetail.DOORS:
		if int(d[5]) == 0:
			continue
		var along_x: bool = d[1]
		var a: float = float(d[0]) + float(d[3]) + 0.25
		var t: float = d[2]
		var y: float = d[4]
		var top := G_TOP if y == F else U_TOP
		var half: float = float(d[7]) * 0.5
		for side: float in [-1.0, 1.0]:
			var n := Vector3(0, 0, side) if along_x else Vector3(side, 0, 0)
			var c := (Vector3(a, y + 1.25, t) if along_x else Vector3(t, y + 1.25, a)) + n * half
			var flat := Vector3(0.045, 0.065, 0.0) if along_x else Vector3(0.0, 0.065, 0.045)
			var pa := c - flat
			var pb := c + flat + n * 0.012
			f.box("plaster", pa.min(pb), pa.max(pb), Color(0.92, 0.9, 0.84))
			var nub := Vector3(0.008, 0.02, 0.0) if along_x else Vector3(0.0, 0.02, 0.008)
			var na := c - nub + n * 0.012
			var nb := c + nub + n * 0.022
			f.box("dark", na.min(nb), na.max(nb))
			f.rod("painted", c + n * 0.012 + Vector3(0, 0.07, 0), Vector3(c.x, top, c.z) + n * 0.012, 0.012, 5, Color(0.6, 0.6, 0.58))


# --- Rooms -------------------------------------------------------------------------------

static func _papers(f: MillKit, rng: RandomNumberGenerator, centre: Vector3, spread: float, count: int) -> void:
	for i in count:
		var p := centre + Vector3(rng.randf_range(-spread, spread), 0.004 + i * 0.0015, rng.randf_range(-spread, spread))
		_paper_spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))


## Papers, folders, clipboards and cards from gen/floor_papers_atlas.png, one
## atlas cell each, lying flat where they fell.
static func papers(root: Node3D, spots: Array, rng: RandomNumberGenerator) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.44, 0.44)
	quad.orientation = PlaneMesh.FACE_Y
	for t: Transform3D in spots:
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = PhotoTextures.atlas_card("floor_papers_atlas.png", 4, rng.randi_range(0, 15), true)
		mi.transform = t
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 24.0
		root.add_child(mi)


## A safety poster from gen/safety_posters_atlas.png on a wall, facing `yaw`.
static func poster(root: Node3D, at: Vector3, yaw: float, cell: int, size := Vector2(0.6, 0.6)) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = PhotoTextures.atlas_card("safety_posters_atlas.png", 2, cell, false)
	mi.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func _posters(root: Node3D) -> void:
	poster(root, Vector3(21.2, F + 1.6, 150.81), 0.0, 2)       # corridor: wash your hands
	poster(root, Vector3(29.9, F + 1.6, 152.99), PI, 0)        # corridor: no smoking
	poster(root, Vector3(36.0, F + 1.65, 146.19), PI, 3)       # lobby, by the stairs: first aid
	poster(root, Vector3(20.07, F + 1.6, 145.0), PI / 2.0, 1)  # lobby: safety first
	poster(root, Vector3(32.99, U + 1.6, 153.6), -PI / 2.0, 0) # staff room: no smoking
	poster(root, Vector3(26.61, U + 1.6, 154.2), PI / 2.0, 1)  # staff room: safety first


static func _bin(f: MillKit, at: Vector3, tipped: bool) -> void:
	if tipped:
		f.cylinder("painted", at + Vector3(0, 0.16, 0), Vector3(0.42, 0.02, 0.12), 0.15, 12, Color(0.4, 0.42, 0.4), false, 0.17)
		for i in 4:
			f.obox("plaster", Transform3D(Basis(Vector3.UP, i * 1.3), at + Vector3(0.45 + i * 0.12, 0.02, 0.05 * i)), Vector3(0.12, 0.06, 0.1), Color(0.85, 0.83, 0.76))
	else:
		f.cylinder("painted", at, Vector3(0, 0.38, 0), 0.15, 12, Color(0.4, 0.42, 0.4), false, 0.17)


static func _lobby(f: MillKit, rng: RandomNumberGenerator) -> void:
	_papers(f, rng, Vector3(28.0, F, 140.4), 1.4, 9)
	# sheets that slid out of the open drawer, in a heap below it (MillWing.reception_desk)
	_papers(f, rng, Vector3(32.2, F, 142.5), 0.13, 4)
	_bin(f, Vector3(29.2, F, 140.6), true)
	_bin(f, Vector3(32.2, F, 143.2), false)
	# a water cooler by the east wall, its bottle half empty
	var wc := Vector3(34.2, F, 139.0)
	f.box("painted", wc + Vector3(-0.17, 0, -0.17), wc + Vector3(0.17, 0.95, 0.17), Color(0.88, 0.87, 0.82), true)
	f.cylinder("glass_clear", wc + Vector3(0, 0.95, 0), Vector3(0, 0.42, 0), 0.14, 14)
	f.cylinder("plastic", wc + Vector3(-0.17, 0.62, 0.05), Vector3(-0.03, 0, 0), 0.02, 6)
	# a yellow wet-floor sign, folded open
	var ws := Vector3(27.4, F, 139.4)
	for s: float in [-1.0, 1.0]:
		f.obox("painted", Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, s * 0.22), ws + Basis(Vector3.UP, 0.4) * Vector3(0, 0.3, s * 0.07)),
			Vector3(0.3, 0.62, 0.012), Color(0.95, 0.75, 0.1))
	# a coat stand and a bench by the stair door, a fire extinguisher
	f.box("varnish", Vector3(35.2, F + 0.42, 145.75), Vector3(37.2, F + 0.47, 146.15), MillWing.WOOD_TOP, true)
	f.cylinder("painted", Vector3(33.3, F + 0.25, 145.95), Vector3(0, 0.55, 0), 0.08, 10, Color(0.7, 0.1, 0.08))
	f.box("dark", Vector3(33.25, F + 0.82, 145.9), Vector3(33.35, F + 0.86, 146.0))


static func _scale(f: MillKit, at: Vector3) -> void:
	f.box("painted", at + Vector3(-0.2, 0, -0.25), at + Vector3(0.2, 0.08, 0.25), Color(0.85, 0.85, 0.82), true)
	f.rod("chrome", at + Vector3(0, 0.08, -0.22), at + Vector3(0, 1.45, -0.22), 0.025, 6)
	f.box("chrome", at + Vector3(-0.22, 1.35, -0.26), at + Vector3(0.22, 1.42, -0.18), Color(0.7, 0.7, 0.68))
	f.rod("chrome", at + Vector3(0, 1.42, -0.22), at + Vector3(0, 1.95, -0.22), 0.01, 5)


static func _treatment(f: MillKit, rng: RandomNumberGenerator) -> void:
	_scale(f, Vector3(24.4, F, 147.2))
	_bin(f, Vector3(20.4, F, 146.8), false)
	_papers(f, rng, Vector3(22.4, F, 149.0), 0.7, 3)
	# boxes and bottles on the cabinets
	for c: Vector3 in [Vector3(23.4, F + 1.9, 146.6), Vector3(30.3, F + 1.9, 146.6)]:
		for i in 3:
			f.box("cardboard", c + Vector3(i * 0.35, 0, 0), c + Vector3(i * 0.35 + 0.3, 0.18 + 0.06 * (i % 2), 0.28), Color(0.85, 0.82, 0.72))
	_scale(f, Vector3(31.0, F, 147.2))
	f.cylinder("painted", Vector3(32.6, F, 150.2), Vector3(0, 0.38, 0), 0.15, 12, Color(0.82, 0.82, 0.78), false, 0.17)
	# a towel on the second room's sink, a coat on a hook
	f.obox("linen", Transform3D(Basis(Vector3.FORWARD, 1.45), Vector3(29.62, F + 0.78, 149.6)), Vector3(0.5, 0.02, 0.35), Color(0.85, 0.88, 0.86))
	f.obox("linen", Transform3D(Basis(Vector3.UP, 0.1), Vector3(24.94, F + 1.35, 147.9)), Vector3(0.06, 1.0, 0.5), Color(0.92, 0.92, 0.9))


static func _ward(f: MillKit, rng: RandomNumberGenerator) -> void:
	# a laundry cart, a wheelchair, an overturned chair; cups and a jug on the lockers
	var lc := Vector3(31.9, F, 153.9)
	f.box("painted", lc + Vector3(-0.4, 0.15, -0.3), lc + Vector3(0.4, 0.85, 0.3), Color(0.5, 0.55, 0.6), true)
	f.box("linen", lc + Vector3(-0.36, 0.85, -0.26), lc + Vector3(0.36, 0.98, 0.26), Color(0.88, 0.88, 0.84))
	for sx: float in [-0.35, 0.35]:
		for sz: float in [-0.25, 0.25]:
			f.cylinder("rubber", lc + Vector3(sx, 0, sz), Vector3(0, 0.12, 0), 0.05, 8)
	MillWing.wheelchair(f, Vector3(25.0, F, 154.0), 0.9)
	MillWing.chair(f, Vector3(29.0, F + 0.04, 154.2), 1.2, 1.5)
	for i in 4:
		var x := 25.4 + i * 2.2 + 0.82
		# the cup stands back on the nearest bed's locker, where the nurse's tray leaves room
		var cup := Vector3(x - 0.14, F + 0.8, MillWing.Z1 - 0.2) if i == MillWing.WARD_HERO else Vector3(x, F + 0.8, MillWing.Z1 - 0.35)
		f.cylinder("plaster", cup, Vector3(0, 0.1, 0), 0.04, 10, Color(0.92, 0.9, 0.86))
		if i % 2 == 0:
			f.cylinder("glass_clear", Vector3(x - 0.1, F + 0.8, MillWing.Z1 - 0.25), Vector3(0, 0.2, 0), 0.06, 10)
	# the stripped bed's blanket, folded at its foot (the others are on their beds)
	for i: int in [2]:
		var x := 25.4 + i * 2.2
		f.box("fabric", Vector3(x - 0.38, F + 0.61, 154.75), Vector3(x + 0.38, F + 0.71, 155.1), Color(0.5, 0.36, 0.3))
	_papers(f, rng, Vector3(28.5, F, 154.0), 0.6, 2)


static func _corridor(f: MillKit, rng: RandomNumberGenerator) -> void:
	# a mop bucket with its mop, a hose reel cabinet, a trolley against the wall
	var mb := Vector3(30.3, F, 152.55)
	f.cylinder("plastic", mb, Vector3(0, 0.3, 0), 0.2, 14, Color(0.95, 0.8, 0.15), false, 0.23)
	f.rod("varnish", mb + Vector3(0.05, 0.1, 0), mb + Vector3(0.25, 1.4, -0.1), 0.014, 5, Color(0.6, 0.5, 0.36))
	f.cylinder("linen", mb + Vector3(0, 0.05, 0), Vector3(0, 0.2, 0), 0.1, 8, Color(0.6, 0.58, 0.5))
	f.box("painted", Vector3(23.9, F + 1.0, 150.8), Vector3(24.7, F + 1.8, 150.98), Color(0.75, 0.1, 0.08), true)
	f.cylinder("dark", Vector3(24.3, F + 1.4, 150.98), Vector3(0, 0, 0.01), 0.25, 16)
	var t := Vector3(25.4, F, 152.62)
	f.box("painted", t + Vector3(-0.9, 0.7, -0.3), t + Vector3(0.9, 0.76, 0.3), CREAM, true)
	f.box("linen", t + Vector3(-0.85, 0.76, -0.28), t + Vector3(0.85, 0.82, 0.28), Color(0.78, 0.8, 0.76))
	for sx: float in [-0.85, 0.85]:
		for sz: float in [-0.25, 0.25]:
			f.rod("chrome", t + Vector3(sx, 0.08, sz), t + Vector3(sx, 0.7, sz), 0.015, 5)
	_papers(f, rng, Vector3(24.0, F, 151.9), 1.2, 5)
	# a wall phone by the vestibule, its receiver hanging on the cord
	f.box("painted", Vector3(20.06, F + 1.35, 154.2), Vector3(20.14, F + 1.6, 154.38), Color(0.2, 0.2, 0.2))
	f.obox("painted", Transform3D(Basis.IDENTITY, Vector3(20.18, F + 0.75, 154.3)), Vector3(0.05, 0.2, 0.06), Color(0.2, 0.2, 0.2))
	f.rod("dark", Vector3(20.12, F + 1.36, 154.3), Vector3(20.18, F + 0.86, 154.3), 0.005, 3)


static func _lab(f: MillKit, rng: RandomNumberGenerator) -> void:
	# a chalkboard on the east wall, a projector on its cart
	f.box("painted", Vector3(32.92, U + 0.9, 139.4), Vector3(32.98, U + 2.2, 143.0), Color(0.16, 0.26, 0.2))
	for e: Array in [[U + 0.86, U + 0.9], [U + 2.2, U + 2.24]]:
		f.box("varnish", Vector3(32.9, float(e[0]), 139.36), Vector3(32.99, float(e[1]), 143.04), MillWing.WOOD_TOP)
	f.box("varnish", Vector3(32.82, U + 0.88, 139.4), Vector3(32.99, U + 0.9, 143.0), MillWing.WOOD_TOP)
	for i in 5:
		# chalk on the room side of the board (the board's face is x 32.92)
		f.box("plaster", Vector3(32.912, U + 1.4 + i * 0.12, 139.8 + i * 0.4), Vector3(32.919, U + 1.41 + i * 0.12, 140.6 + i * 0.5), Color(0.55, 0.6, 0.56))
	var pc := Vector3(27.0, U, 139.6)
	f.box("painted", pc + Vector3(-0.35, 0.72, -0.25), pc + Vector3(0.35, 0.76, 0.25), Color(0.3, 0.3, 0.3), true)
	for sx: float in [-0.3, 0.3]:
		for sz: float in [-0.2, 0.2]:
			f.rod("chrome", pc + Vector3(sx, 0, sz), pc + Vector3(sx, 0.72, sz), 0.012, 5)
	f.box("painted", pc + Vector3(-0.2, 0.76, -0.15), pc + Vector3(0.2, 0.94, 0.15), Color(0.6, 0.58, 0.52))
	f.cylinder("dark", pc + Vector3(0, 0.85, 0.15), Vector3(0, 0, 0.06), 0.05, 10)
	# papers and binders left on the tables, a chair knocked over, boxes under the bench
	for row: float in [141.3, 143.4]:
		_papers(f, rng, Vector3(26.0, U + 0.765, row), 1.0, 4)
	for i in 3:
		f.obox("painted", Transform3D(Basis(Vector3.UP, i * 0.5), Vector3(24.2 + i * 2.2, U + 0.81, 143.3)), Vector3(0.3, 0.06, 0.28),
			[Color(0.2, 0.3, 0.5), Color(0.5, 0.15, 0.12), Color(0.2, 0.4, 0.25)][i] as Color)
	MillWing.chair(f, Vector3(31.3, U + 0.04, 144.8), 2.6, 1.5)
	for i in 4:
		f.box("cardboard", Vector3(21.2 + i * 1.6, U, 144.9), Vector3(21.7 + i * 1.6, U + 0.35, 145.3), Color(0.7, 0.6, 0.45))
	_papers(f, rng, Vector3(29.0, U, 140.5), 1.6, 6)


static func _office(f: MillKit, rng: RandomNumberGenerator) -> void:
	# cartons stacked in the corner, against the radiator's end and both
	# walls: set apart, they left a pocket narrower than a person by the
	# radiator, where the player stuck fast
	for i in 4:
		f.box("cardboard", Vector3(36.12, U + i * 0.3, 138.64), Vector3(36.8, U + i * 0.3 + 0.28, 139.14), Color(0.72, 0.62, 0.46), i == 0)
	for i in 2:
		f.box("cardboard", Vector3(36.84, U + i * 0.3, 138.64), Vector3(37.38, U + i * 0.3 + 0.28, 139.1), Color(0.66, 0.57, 0.42), i == 0)
	_papers(f, rng, Vector3(35.0, U + 0.765, 142.3), 0.5, 4)
	_papers(f, rng, Vector3(34.8, U, 143.8), 0.8, 5)
	_bin(f, Vector3(34.2, U, 142.2), false)
	f.box("painted", Vector3(36.2, U + 0.76, 142.15), Vector3(36.45, U + 0.84, 142.4), Color(0.15, 0.15, 0.15))


static func _records(f: MillKit, rng: RandomNumberGenerator) -> void:
	# a step ladder between the stacks, archive boxes on the floor
	var sl := Vector3(23.5, U, 152.0)
	for s: float in [-1.0, 1.0]:
		f.obox("chrome", Transform3D(Basis(Vector3.RIGHT, s * 0.22), sl + Vector3(-0.22, 0.6, s * 0.14)), Vector3(0.03, 1.25, 0.04), Color(0.7, 0.7, 0.68))
		f.obox("chrome", Transform3D(Basis(Vector3.RIGHT, s * 0.22), sl + Vector3(0.22, 0.6, s * 0.14)), Vector3(0.03, 1.25, 0.04), Color(0.7, 0.7, 0.68))
	for i in 3:
		f.box("painted", sl + Vector3(-0.22, 0.3 + i * 0.3, -0.18 + i * 0.07), sl + Vector3(0.22, 0.33 + i * 0.3, 0.02 + i * 0.07), Color(0.6, 0.6, 0.58))
	for i in 5:
		var p := Vector3(21.7 + (i % 2) * 0.1, U, 150.0 + i * 0.9)
		f.obox("cardboard", Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), p + Vector3(0, 0.14, 0)), Vector3(0.35, 0.28, 0.45), Color(0.72, 0.64, 0.48))
	_papers(f, rng, Vector3(23.3, U, 154.5), 0.4, 6)


static func _staff(f: MillKit, rng: RandomNumberGenerator) -> void:
	# a radio and a dish rack on the counter, a coat over a chair, magazines on the sofa
	f.box("painted", Vector3(28.3, U + 0.9, 156.2), Vector3(28.75, U + 1.12, 156.45), Color(0.35, 0.26, 0.2))
	f.cylinder("chrome", Vector3(28.7, U + 1.12, 156.3), Vector3(0.1, 0.35, 0), 0.004, 3)
	f.box("chrome", Vector3(29.1, U + 0.9, 156.15), Vector3(29.6, U + 0.95, 156.5), Color(0.7, 0.7, 0.7))
	for i in 3:
		f.obox("plaster", Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(29.2 + i * 0.12, U + 1.0, 156.3)), Vector3(0.1, 0.01, 0.18), Color(0.9, 0.9, 0.86))
	f.obox("fabric", Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 0.4), Vector3(30.85, U + 0.7, 154.05)), Vector3(0.5, 0.06, 0.7), Color(0.25, 0.28, 0.3))
	for i in 3:
		f.obox("plaster", Transform3D(Basis(Vector3.UP, i * 0.7), Vector3(32.5, U + 0.43 + i * 0.006, 150.3 + i * 0.2)), Vector3(0.21, 0.005, 0.28),
			[Color(0.7, 0.25, 0.2), Color(0.25, 0.4, 0.6), Color(0.85, 0.8, 0.5)][i] as Color)
	f.box("painted", Vector3(30.25, U + 1.6, 156.05), Vector3(30.85, U + 1.95, 156.6), Color(0.86, 0.86, 0.84))
	f.box("dark", Vector3(30.3, U + 1.65, 156.03), Vector3(30.65, U + 1.9, 156.05))
	_papers(f, rng, Vector3(29.5, U, 154.5), 0.8, 3)


# --- Decals ------------------------------------------------------------------------------

static func _decal(root: Node3D, tex: String, at: Vector3, into: Vector3, w: float, h: float, depth: float, tint := Color.WHITE,
		up := Vector3.UP) -> void:
	var d := MillBuild.decal(root, tex, at, into, w, h, depth, tint, up)
	d.distance_fade_begin = 22.0
	d.distance_fade_length = 6.0
	d.normal_fade = 0.5


static func _decals(root: Node3D, rng: RandomNumberGenerator) -> void:
	for r: Array in ROOMS:
		var y: float = r[1]
		var x0: float = r[2]
		var z0: float = r[3]
		var x1: float = r[4]
		var z1: float = r[5]
		var top := G_TOP if y == F else U_TOP
		var cx := (x0 + x1) * 0.5
		var cz := (z0 + z1) * 0.5
		# grime along the skirting on all four walls
		for side: Array in [[Vector3(cx, y + 0.22, z0), Vector3(0, 0, -1), x1 - x0], [Vector3(cx, y + 0.22, z1), Vector3(0, 0, 1), x1 - x0],
				[Vector3(x0, y + 0.22, cz), Vector3(-1, 0, 0), z1 - z0], [Vector3(x1, y + 0.22, cz), Vector3(1, 0, 0), z1 - z0]]:
			_decal(root, HOUSE + "contact_dirt.png", side[0], side[1], float(side[2]), 0.46, 0.4, Color(0.75, 0.72, 0.68, 0.9))
		# water stains on the ceiling, one or two a room
		for i in rng.randi_range(1, 2):
			var p := Vector3(rng.randf_range(x0 + 0.6, x1 - 0.6), top, rng.randf_range(z0 + 0.6, z1 - 0.6))
			var s := rng.randf_range(0.8, 1.8)
			_decal(root, PhotoTextures.GEN + "ceiling_water_stains.png", p, Vector3.UP, s * 1.2, s * 1.2, 0.4,
				Color(1, 1, 1, 0.9), Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized())
		# mould up in a corner
		var corner := Vector3(x0 if rng.randf() < 0.5 else x1, top - 0.35, z0 if rng.randf() < 0.5 else z1)
		var wall_dir := Vector3(signf(corner.x - cx), 0, 0)
		_decal(root, HOUSE + "mould.png", corner + Vector3(0, 0, signf(cz - corner.z) * 0.7), wall_dir, 1.4, 0.8, 0.4,
			Color(0.55, 0.6, 0.5, 0.8))
		# a crack, now and then plaster fallen off to the brick
		var wall_pick := rng.randi_range(0, 3)
		var wp := [Vector3(rng.randf_range(x0 + 0.5, x1 - 0.5), y + rng.randf_range(1.2, 2.2), z0), Vector3(rng.randf_range(x0 + 0.5, x1 - 0.5), y + rng.randf_range(1.2, 2.2), z1),
			Vector3(x0, y + rng.randf_range(1.2, 2.2), rng.randf_range(z0 + 0.5, z1 - 0.5)), Vector3(x1, y + rng.randf_range(1.2, 2.2), rng.randf_range(z0 + 0.5, z1 - 0.5))][wall_pick] as Vector3
		var wn := [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][wall_pick] as Vector3
		var roll := rng.randf()
		if roll < 0.4:
			_decal(root, PhotoTextures.GEN + "peeling_paint.png", wp, wn, rng.randf_range(0.7, 1.3), rng.randf_range(0.7, 1.3), 0.3)
		elif roll < 0.65:
			_decal(root, HOUSE + "plaster_damage.png", wp, wn, rng.randf_range(0.6, 1.0), rng.randf_range(0.6, 1.0), 0.3)
		else:
			_decal(root, HOUSE + "crack.png", wp, wn, 1.4, 1.4, 0.3, Color(0.4, 0.38, 0.36))
		# and low on another wall, paint coming away above the skirting
		if rng.randf() < 0.5:
			var other := (wall_pick + 2) % 4
			var lp := [Vector3(rng.randf_range(x0 + 0.5, x1 - 0.5), y + 0.6, z0), Vector3(rng.randf_range(x0 + 0.5, x1 - 0.5), y + 0.6, z1),
				Vector3(x0, y + 0.6, rng.randf_range(z0 + 0.5, z1 - 0.5)), Vector3(x1, y + 0.6, rng.randf_range(z0 + 0.5, z1 - 0.5))][other] as Vector3
			var ln := [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][other] as Vector3
			_decal(root, PhotoTextures.GEN + "peeling_paint.png", lp, ln, 0.8, 0.6, 0.3, Color(1, 1, 1, 0.9))
		# where people walked, the floor is worn grey
		_decal(root, HOUSE + "floor_grime.png", Vector3(cx, y, cz), Vector3.DOWN, (x1 - x0) * 0.7, (z1 - z0) * 0.7, 0.3,
			Color(0.7, 0.68, 0.64, 0.55), Vector3(0, 0, 1))
	# scuffs down both corridors
	for c: Array in [[F, 150.8, 153.0, 33.0], [U, 146.4, 148.6, 33.0]]:
		var y: float = c[0]
		for z: float in [float(c[1]), float(c[2])]:
			_decal(root, HOUSE + "scuffs.png", Vector3(26.5, y + 0.45, z), Vector3(0, 0, -1 if z == float(c[1]) else 1), 12.0, 0.4, 0.3,
				Color(0.6, 0.6, 0.6, 0.8))
	# rain run down under each window, and rust under the radiator valves
	for w: Array in MillWing.WINDOWS:
		var yaw: float = w[0]
		var b := Basis(Vector3.UP, yaw)
		var c := Vector3(float(w[1]), float(w[2]) + 0.6, MillWing.Z0) if yaw == 0.0 else Vector3(MillWing.X1, float(w[2]) + 0.6, float(w[1]))
		_decal(root, HOUSE + "runoff.png", c + b * Vector3(0, 0, 0.02), b * Vector3(0, 0, -1), float(w[3]) * 0.9, 1.0, 0.3, Color(0.6, 0.55, 0.48, 0.7))
		_decal(root, PhotoTextures.GEN + "rust_streaks.png", c + b * Vector3(float(w[3]) * 0.35 + 0.06, -0.3, 0.02), b * Vector3(0, 0, -1), 0.3, 0.55, 0.3)
	# muddy footprints: in from the spinning hall, down the corridor, to the stairs and up
	for fp: Array in [[Vector3(22.5, F, 151.9), Vector3(1, 0, 0)], [Vector3(26.2, F, 152.0), Vector3(1, 0, 0)],
			[Vector3(29.9, F, 151.8), Vector3(1, 0, 0)], [Vector3(34.1, F, 153.8), Vector3(0, 0, 1)],
			[Vector3(34.3, U, 147.5), Vector3(-1, 0, 0)], [Vector3(30.6, U, 147.4), Vector3(-1, 0, 0)],
			# in from the hall to the reception desk, ending at the chair
			[Vector3(28.2, F, 144.75), Vector3(1, 0, -0.55)], [Vector3(29.95, F, 143.55), Vector3(1, 0, -0.55)]]:
		_decal(root, PhotoTextures.GEN + "dirt_footprints.png", fp[0], Vector3.DOWN, 1.0, 2.0, 0.3, Color(1, 1, 1, 0.85), (fp[1] as Vector3).normalized())   # the trail walks up the image
	# the floor under the reception chair, worn by years of it being pushed back
	# and pulled in: a grey patch where the feet stand, and drag marks running
	# to and from the desk (MillWing.DESK_CHAIR)
	var ch := MillWing.DESK_CHAIR
	_decal(root, HOUSE + "floor_grime.png", ch + Vector3(0, 0, 0.12), Vector3.DOWN, 1.0, 0.75, 0.2, Color(0.4, 0.37, 0.33, 1.0), Vector3(1, 0, 0))
	for dx: float in [-0.19, 0.19]:
		_decal(root, HOUSE + "scuffs.png", ch + Vector3(dx, 0, 0.18), Vector3.DOWN, 0.9, 0.16, 0.2, Color(0.3, 0.28, 0.26, 1.0), Vector3(1, 0, 0))
	# a calendar on the office wall
	_decal(root, MILL_TEX + "calendar_1995.png", Vector3(33.2, U + 1.6, 144.6), Vector3(-1, 0, 0), 0.42, 0.6, 0.1)
	# a puddle under the lobby's leaking window
	_decal(root, "res://assets/town/textures/puddle.png", Vector3(25.7, F, 139.3), Vector3.DOWN, 1.4, 0.9, 0.3, Color(1, 1, 1, 0.85), Vector3(1, 0, 0))
