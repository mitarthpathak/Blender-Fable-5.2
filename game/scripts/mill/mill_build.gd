class_name MillBuild
extends RefCounted
## Builds the inside of the Halden mill (scripts/mill/mill_interior.gd calls
## build()). Godot coordinates; the mill's outside is projects/03-town's
## tk/store.py `mill()` and tk/mill_road.py `receiving_yard()`, and every room
## here sits inside those walls:
##
##   A  receiving bay   behind the dock facade, under the tin loading shed
##   B  spinning hall   the four-storey spinning block, its floors fallen in
##   C  weaving shed    82 m by 26 m under the sawtooth roof, the looms
##   D  east wing       infirmary and offices on two floors (mill_wing.gd)
##
## The player comes in through the middle dock door (x 1..5) from the yard.

const Y_YARD := -3.185
const F := -2.455                     # the floor: dock height
const DOOR := Rect2(1.0, F, 4.0, 3.47)        # the dock door, x and y (top at Y_YARD + 4.2)
const FACE_Z := 136.95                # the dock facade's front face
const BACK_Z := 138.3                 # its back face
# Room A, the receiving bay
const A_X := Vector2(-9.7, 15.7)
const A_Z := Vector2(138.3, 142.7)
const A_TOP := 1.55
# Room B, the spinning hall
const B_X := Vector2(-11.7, 19.7)
const B_Z := Vector2(143.3, 156.7)
const B_TOP := 15.4
const B_LEVELS := [2.64, 7.0, 11.4]   # the old floors, by the bands on the outside
# Room C, the weaving shed
const C_X := Vector2(-43.7, 37.7)
const C_Z := Vector2(157.3, 182.7)
const C_WALL := 7.815                 # eaves: the sawtooth valleys
const C_PEAK := 11.215
const TOOTH := 26.0 / 7.0             # the seven sawtooth spans
const FIRE_DOOR := Rect2(8.6, F, 1.4, 2.25)   # A to B, in the wall at z 142.7..143.3
const ARCH := Rect2(2.0, F, 5.0, 4.0)         # B to C, in the wall at z 156.7..157.3
const BOILER_X := Vector2(-20.6, -18.0)       # the chained door in C's south wall
const OFFICE := Rect2(29.5, 171.0, 8.2, 11.7) # x, z, w, d: the foreman's office in C
const COLLAPSE := Rect2(-43.7, 171.86, 12.7, 10.84)   # the fallen roof corner of C (x, z, w, d)
const AISLE := Vector2(1.6, 7.4)      # the main aisle through C, x

const TEXDIR := "res://assets/mill/textures/"


static func build(mi: MillInterior) -> void:
	var t0 := Time.get_ticks_msec()
	var room_a := Node3D.new()
	room_a.name = "RoomA"
	mi.add_child(room_a)
	var deep := Node3D.new()           # rooms B and C: hidden while the camera is outside
	deep.name = "Deep"
	mi.add_child(deep)
	mi.deep_root = deep
	mi.room_a_root = room_a
	_dock(mi, room_a)
	_room_a(mi, room_a)
	_room_b(mi, deep)
	_room_c(mi, deep)
	MillWing.build(mi, deep)            # the east wing: infirmary and offices, two floors
	MillGuide.build(mi, room_a, deep)   # lamps and signs that show the way
	MillDetail.build(mi, room_a, deep)  # the old rooms filled in: pipes, panels, debris, carts, stains
	MillHallDetail.build(mi, room_a, deep)   # the small things the last shift left (mill_hall_detail.gd)
	print("mill pigeons: ", MillPigeons.build(deep))   # roosting on the beams, their mess below (mill_pigeons.gd)
	print("mill drips: ", MillDrips.build(deep))       # water falling from the leaks, rings in the puddles (mill_drips.gd)
	print("mill interior built in %d ms" % (Time.get_ticks_msec() - t0))


# --- Helpers ----------------------------------------------------------------------

## A wall along x (thickness z0..z1) or along z (thickness x0..x1), from y0 to
## y1, with rectangular openings (Rect2: along-position, y, width, height).
static func wall(k: MillKit, along_x: bool, a0: float, a1: float, t0: float, t1: float, y0: float, y1: float,
		holes: Array = [], key := "brick", color := Color.WHITE, grime := 0.35) -> void:
	var sorted := holes.duplicate()
	sorted.sort_custom(func(p: Rect2, q: Rect2) -> bool: return p.position.x < q.position.x)
	var cur := a0
	var pieces: Array = []      # [a0, a1, y0, y1]
	for h: Rect2 in sorted:
		if h.position.x > cur:
			pieces.append([cur, h.position.x, y0, y1])
		if h.position.y > y0:
			pieces.append([h.position.x, h.end.x, y0, h.position.y])
		if h.end.y < y1:
			pieces.append([h.position.x, h.end.x, h.end.y, y1])
		cur = h.end.x
	if cur < a1:
		pieces.append([cur, a1, y0, y1])
	for p in pieces:
		if along_x:
			k.box(key, Vector3(p[0], p[2], t0), Vector3(p[1], p[3], t1), color, true, "", grime)
		else:
			k.box(key, Vector3(t0, p[2], p[0]), Vector3(t1, p[3], p[1]), color, true, "", grime)


static func decal(parent: Node3D, tex: String, at: Vector3, into: Vector3, width: float, height: float,
		depth := 0.4, tint := Color.WHITE, up := Vector3.UP) -> Decal:
	var d := Decal.new()
	d.texture_albedo = load(tex if tex.begins_with("res://") else TEXDIR + tex)
	d.modulate = tint
	d.size = Vector3(width, depth, height)
	var y := -into.normalized()
	var z := -up.normalized()
	if absf(y.dot(z)) > 0.99:
		z = Vector3.FORWARD
	var x := y.cross(z).normalized()
	z = x.cross(y).normalized()
	d.transform = Transform3D(Basis(x, y, z), at)
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.normal_fade = 0.4
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 40.0
	d.distance_fade_length = 8.0
	parent.add_child(d)
	return d


static func multimesh(parent: Node3D, mesh: Mesh, xforms: Array, label: String, shadows := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = mm
	node.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func omni(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float, shadows := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.shadow_enabled = shadows
	l.shadow_bias = 0.05
	l.light_volumetric_fog_energy = 1.2
	l.light_bake_mode = Light3D.BAKE_DISABLED
	parent.add_child(l)
	return l


## A hanging lamp with its own bulb material (so it can be switched alone).
static func hanging_lamp(mi: MillInterior, parent: Node3D, ceiling: Vector3, drop: float, color: Color,
		energy: float, reach: float, lit: bool, shadows := false) -> Dictionary:
	var k := MillProps.pendant(drop)
	var fixture := MeshInstance3D.new()
	fixture.mesh = k.to_mesh()
	fixture.position = ceiling
	parent.add_child(fixture)
	var mat := (MillKit.material("bulb") as StandardMaterial3D).duplicate() as StandardMaterial3D
	mat.emission = color
	var bulb := MeshInstance3D.new()
	bulb.mesh = MillProps.bulb_mesh(mat)
	bulb.position = ceiling + Vector3(0, -drop - 0.22, 0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(bulb)
	var light := omni(parent, ceiling + Vector3(0, -drop - 0.32, 0), color, energy, reach, shadows)
	var lamp := {"light": light, "mat": mat, "base": energy, "emit": mat.emission_energy_multiplier, "on": lit}
	mi.set_lamp(lamp, lit)
	return lamp


static func note(mi: MillInterior, at: Vector3, title: String, text: String) -> void:
	mi.notes.append({"pos": at, "title": title, "text": text})


# --- The dock and the doorway ---------------------------------------------------------

static func _dock(mi: MillInterior, parent: Node3D) -> void:
	var k := MillKit.new()
	var top := DOOR.end.y
	# the doorway through the 1.35 m wall: jambs, lintel, threshold
	k.box("brick", Vector3(DOOR.position.x - 0.25, F, FACE_Z), Vector3(DOOR.position.x, top + 0.02, BACK_Z), Color(0.86, 0.8, 0.74), true, "", 0.3)
	k.box("brick", Vector3(DOOR.end.x, F, FACE_Z), Vector3(DOOR.end.x + 0.25, top + 0.02, BACK_Z), Color(0.86, 0.8, 0.74), true, "", 0.3)
	k.box("concrete", Vector3(DOOR.position.x - 0.05, top, FACE_Z), Vector3(DOOR.end.x + 0.05, top + 0.3, BACK_Z), Color(0.7, 0.68, 0.64))
	k.box("concrete", Vector3(DOOR.position.x - 0.25, F - 0.25, FACE_Z - 0.12), Vector3(DOOR.end.x + 0.25, F, BACK_Z),
		Color(0.62, 0.6, 0.56), true)
	# the steel door frame and the shutter's guide rails
	for x in [DOOR.position.x - 0.08, DOOR.end.x]:
		k.box("painted", Vector3(x, F, FACE_Z - 0.12), Vector3(x + 0.08, top, FACE_Z - 0.02), Color(0.36, 0.4, 0.36))
	k.box("painted", Vector3(DOOR.position.x - 0.08, top - 0.08, FACE_Z - 0.12), Vector3(DOOR.end.x + 0.08, top, FACE_Z - 0.02), Color(0.36, 0.4, 0.36))
	# the roller shutter, jammed a little over halfway up, its bottom slats buckled
	var bottom := top - 1.05
	var slat := 0.19
	var y := top - slat
	while y > bottom:
		k.box("shutter", Vector3(DOOR.position.x + 0.02, y, FACE_Z - 0.1), Vector3(DOOR.end.x - 0.02, y + slat - 0.02, FACE_Z - 0.06),
			Color(0.8, 0.79, 0.74), false)
		y -= slat
	k.collider_box(Transform3D(Basis.IDENTITY, Vector3(DOOR.get_center().x, (bottom + top) / 2.0, FACE_Z - 0.08)),
		Vector3(DOOR.size.x, top - bottom, 0.06))
	for i in 2:
		# the bottom slats, torn half off: hanging from one end
		var tilt := Basis(Vector3.FORWARD, 0.1 + i * 0.12) * Basis(Vector3.RIGHT, 0.12)
		var w := DOOR.size.x * (0.55 - i * 0.2)
		k.obox("shutter", Transform3D(tilt, Vector3(DOOR.position.x + 0.1 + w * 0.5, bottom - 0.14 - i * 0.2, FACE_Z - 0.09)),
			Vector3(w, 0.17, 0.035), Color(0.74, 0.73, 0.68))
	# chain and pull hanging from the shutter
	k.rod("iron", Vector3(DOOR.end.x - 0.3, bottom, FACE_Z - 0.13), Vector3(DOOR.end.x - 0.28, bottom - 1.2, FACE_Z - 0.15), 0.012, 4, MillProps.RUST)
	# steps up to the dock: three concrete treads and a pipe rail
	var steps := Vector2(2.0, 4.0)
	var rise := (F - Y_YARD) / 3.0
	for s in 3:
		var z0 := 134.05 + s * 0.42
		var z1 := 135.36 if s == 2 else z0 + 0.42
		k.box("concrete", Vector3(steps.x, Y_YARD, z0), Vector3(steps.y, Y_YARD + rise * (s + 1), z1),
			Color(0.64, 0.62, 0.58), false, "-y", 0.25)
	for x: float in [steps.x + 0.05, steps.y - 0.05]:
		k.rod("iron", Vector3(x, Y_YARD, 134.1), Vector3(x, Y_YARD + 1.0, 134.1), 0.025, 6, MillProps.RUST)
		k.rod("iron", Vector3(x, Y_YARD + 1.0, 134.1), Vector3(x, F + 1.0, 135.3), 0.025, 6, MillProps.RUST)
		k.rod("iron", Vector3(x, F + 1.0, 135.3), Vector3(x, F, 135.3), 0.025, 6, MillProps.RUST)
	k.build(parent, "mill_dock")
	# a ramp under the steps for the player (it cannot climb a 24 cm tread)
	var ramp := StaticBody3D.new()
	ramp.name = "mill_dock_ramp"
	var shape := CollisionShape3D.new()
	var poly := ConvexPolygonShape3D.new()
	var z_foot := 133.85
	var z_top := 135.36
	poly.points = PackedVector3Array([
		Vector3(steps.x, Y_YARD, z_foot), Vector3(steps.y, Y_YARD, z_foot),
		Vector3(steps.x, Y_YARD, z_top), Vector3(steps.y, Y_YARD, z_top),
		Vector3(steps.x, F, z_top), Vector3(steps.y, F, z_top)])
	shape.shape = poly
	ramp.add_child(shape)
	parent.add_child(ramp)
	# a notice by the door, and the clipboard on a nail
	note(mi, Vector3(DOOR.end.x + 0.6, F + 1.4, FACE_Z - 0.1), "Clipboard, Dock 04",
		"NORTH RECEIVING  -  DOCK 04\n\n27 OCT 95   Wool, 40 bales.   Signed: R. Kessler\n28 OCT 95   Wool, 40 bales.   Signed: R. Kessler\n29 OCT 95   Wool, 40 bales.   Signed: E. Vale\n30 OCT 95   Nothing came. The looms ran all night anyway.\n31 OCT 95\n\n(The last line is blank. Someone has pressed so hard on it that the pen went through.)")
	var board := MillKit.new()
	board.box("wood", Vector3(DOOR.end.x + 0.42, F + 1.18, FACE_Z - 0.04), Vector3(DOOR.end.x + 0.78, F + 1.62, FACE_Z - 0.02), Color(0.6, 0.5, 0.4))
	board.box("plaster", Vector3(DOOR.end.x + 0.45, F + 1.2, FACE_Z - 0.05), Vector3(DOOR.end.x + 0.75, F + 1.56, FACE_Z - 0.04), Color(0.85, 0.82, 0.74))
	board.build(parent, "mill_clipboard", false)


# --- Room A: the receiving bay -------------------------------------------------------

static func _room_a(mi: MillInterior, parent: Node3D) -> void:
	var k := MillKit.new()
	var x0 := A_X.x
	var x1 := A_X.y
	var z0 := A_Z.x
	var z1 := A_Z.y
	k.box("floor", Vector3(x0, F - 0.3, z0), Vector3(x1, F, z1 + 0.6), Color(0.8, 0.78, 0.74), true, "-y")
	k.box("tin", Vector3(x0, A_TOP, z0), Vector3(x1, A_TOP + 0.12, z1), Color(0.6, 0.56, 0.52), false, "+y")
	wall(k, false, z0, z1 + 0.6, x0 - 0.3, x0, F, A_TOP)
	wall(k, false, z0, z1 + 0.6, x1, x1 + 0.3, F, A_TOP)
	# the north wall is the facade's back face (cut open by MillInterior); the south wall
	# carries the fire door into the spinning hall
	wall(k, true, x0 - 0.3, x1 + 0.3, z1, z1 + 0.6, F, A_TOP + 0.12, [FIRE_DOOR])
	# a painted dado round the walls, chipped
	for side in [[x0 + 0.01, true], [x1 - 0.03, true]]:
		k.box("painted", Vector3(side[0], F, z0), Vector3(side[0] + 0.02, F + 1.25, z1), Color(0.36, 0.42, 0.37))
	k.box("painted", Vector3(x0, F, z1 - 0.02), Vector3(FIRE_DOOR.position.x - 0.1, F + 1.25, z1), Color(0.36, 0.42, 0.37))
	k.box("painted", Vector3(FIRE_DOOR.end.x + 0.1, F, z1 - 0.02), Vector3(x1, F + 1.25, z1), Color(0.36, 0.42, 0.37))
	# roof trusses under the tin
	var x := x0 + 1.5
	while x < x1:
		k.box("iron", Vector3(x - 0.06, A_TOP - 0.35, z0), Vector3(x + 0.06, A_TOP, z1), MillProps.RUST)
		k.box("iron", Vector3(x - 0.1, A_TOP - 0.38, z0), Vector3(x + 0.1, A_TOP - 0.33, z1), MillProps.RUST)
		x += 3.2
	# the conveyor from the dock door into the bay, its rollers seized
	var cz := Vector2(138.9, 142.0)
	for cx: float in [5.8, 7.6]:
		k.box("painted", Vector3(cx - 0.05, F + 0.55, cz.x), Vector3(cx + 0.05, F + 0.72, cz.y), MillProps.GREEN)
		for z: float in [cz.x + 0.2, cz.y - 0.2]:
			k.box("painted", Vector3(cx - 0.04, F, z - 0.04), Vector3(cx + 0.04, F + 0.6, z + 0.04), MillProps.GREEN)
	var rz := cz.x + 0.1
	while rz < cz.y:
		k.cylinder("iron", Vector3(5.8, F + 0.7, rz), Vector3(1.8, 0, 0), 0.04, 8, MillProps.RUST, false)
		rz += 0.16
	k.collider_box(Transform3D(Basis.IDENTITY, Vector3(6.7, F + 0.36, (cz.x + cz.y) / 2.0)), Vector3(1.9, 0.72, cz.y - cz.x))
	# a box left on the rollers, split open
	k.obox("plywood", Transform3D(Basis(Vector3.UP, 0.2), Vector3(6.6, F + 1.0, 140.9)), Vector3(0.8, 0.55, 0.6), Color(0.7, 0.62, 0.52))
	# wool bales stacked by the west wall, pallets and crates by the east
	var seed := 40
	for bx: float in [-8.6, -7.3, -6.0]:
		for bz: float in [139.2, 140.3, 141.4]:
			seed += 1
			MillProps.bale(k, Vector3(bx, F, bz), (seed % 3) * 0.05, seed)
			if seed % 3 != 0:
				MillProps.bale(k, Vector3(bx, F + 0.8, bz), 0.1 * (seed % 2), seed + 100)
	MillProps.pallet(k, Vector3(12.8, F, 139.6), 0.1, true)
	MillProps.pallet(k, Vector3(12.9, F + 1.1, 139.6), 0.25, true, false)
	MillProps.pallet(k, Vector3(14.3, F, 141.6), -0.2, false)
	MillProps.pallet(k, Vector3(11.2, F, 141.8), 1.2, true)
	# lockers along the east wall, one door hanging open
	for i in 6:
		var lz := 139.0 + i * 0.5
		k.box("painted", Vector3(x1 - 0.5, F, lz), Vector3(x1 - 0.02, F + 1.85, lz + 0.48), Color(0.32, 0.38, 0.42), i == 0 or i == 5)
		for v in 3:
			k.box("dark", Vector3(x1 - 0.505, F + 1.5 + v * 0.06, lz + 0.12), Vector3(x1 - 0.5, F + 1.53 + v * 0.06, lz + 0.36))
	k.collider_box(Transform3D(Basis.IDENTITY, Vector3(x1 - 0.26, F + 0.92, 140.5)), Vector3(0.5, 1.85, 3.0))
	k.obox("painted", Transform3D(Basis(Vector3.UP, -1.1), Vector3(x1 - 0.72, F + 0.93, 140.95)), Vector3(0.46, 1.8, 0.02), Color(0.3, 0.36, 0.4))
	# the time clock by the fire door, and its card racks: every card still in IN
	var tx := FIRE_DOOR.position.x - 1.6
	k.box("painted", Vector3(tx - 0.2, F + 1.3, z1 - 0.26), Vector3(tx + 0.2, F + 1.85, z1), Color(0.42, 0.36, 0.3))
	k.cylinder("plaster", Vector3(tx, F + 1.68, z1 - 0.27), Vector3(0, 0, -0.02), 0.13, 16, Color(0.85, 0.82, 0.74))
	for side: float in [-1.0, 1.0]:
		var rx := tx + side * 0.75
		k.box("wood", Vector3(rx - 0.3, F + 0.9, z1 - 0.08), Vector3(rx + 0.3, F + 2.0, z1), Color(0.5, 0.42, 0.34))
		for row in 10:
			for col in 3:
				k.box("plaster", Vector3(rx - 0.26 + col * 0.18, F + 0.95 + row * 0.1, z1 - 0.1),
					Vector3(rx - 0.12 + col * 0.18, F + 1.08 + row * 0.1, z1 - 0.07), Color(0.82, 0.78, 0.68))
	note(mi, Vector3(tx, F + 1.5, z1 - 0.3), "Time clock",
		"The clock has stopped at 22:10.\n\nEvery card in the rack is punched IN on 30 OCT 1995.\nNot one of them is punched OUT.\n\nThere are a hundred and twelve cards. The bus that night was booked for six.")
	k.build(parent, "mill_a")
	# lights: a failing tube over the conveyor; the yard's moonlight through the door
	var tube := MillKit.new()
	tube.box("painted", Vector3(1.4, A_TOP - 0.52, 139.9), Vector3(4.6, A_TOP - 0.44, 140.2), Color(0.4, 0.42, 0.4))
	tube.rod("iron", Vector3(1.6, A_TOP - 0.44, 140.05), Vector3(1.6, A_TOP - 0.35, 140.05), 0.01, 4)
	tube.rod("iron", Vector3(4.4, A_TOP - 0.44, 140.05), Vector3(4.4, A_TOP - 0.35, 140.05), 0.01, 4)
	tube.build(parent, "mill_a_tube_fixture", false)
	var tube_mat := StandardMaterial3D.new()
	tube_mat.emission_enabled = true
	tube_mat.emission = Color(0.75, 0.95, 0.88)
	tube_mat.albedo_color = Color(0.9, 0.95, 0.92)
	tube_mat.emission_energy_multiplier = 3.0
	var tube_mesh := CylinderMesh.new()
	tube_mesh.top_radius = 0.018
	tube_mesh.bottom_radius = 0.018
	tube_mesh.height = 2.9
	tube_mesh.material = tube_mat
	var tube_node := MeshInstance3D.new()
	tube_node.mesh = tube_mesh
	tube_node.rotation.z = PI / 2.0
	tube_node.position = Vector3(3.0, A_TOP - 0.55, 140.05)
	tube_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(tube_node)
	var light := omni(parent, Vector3(3.0, A_TOP - 0.7, 140.05), Color(0.72, 0.95, 0.86), 1.5, 10.0, false)
	mi.flickers.append({"light": light, "mat": tube_mat, "base": 1.5, "emit": 3.0, "seed": 3.0, "kind": "tube"})
	mi.sound_at("buzz", Vector3(3.0, A_TOP - 0.6, 140.05), -14.0, true, parent)
	# writing on the wall by the fire door
	decal(parent, "scrawl_go_home.png", Vector3(FIRE_DOOR.end.x + 1.8, F + 1.9, z1 - 0.05), Vector3(0, 0, 1), 2.6, 1.0, 0.3)
	decal(parent, "res://assets/town/textures/oil_stain.png", Vector3(3.0, F, 140.6), Vector3.DOWN, 2.4, 2.4, 0.4, Color(1, 1, 1, 0.9))
	decal(parent, "res://assets/town/textures/water_streaks.png", Vector3(-4.0, F + 1.0, z1 - 0.05), Vector3(0, 0, 1), 3.0, 2.0, 0.3)
	# the fire door into the spinning hall
	mi.add_door(parent, FIRE_DOOR, z1 + 0.3, "Fire door")


# --- Room B: the spinning hall -----------------------------------------------------------

static func _room_b(mi: MillInterior, parent: Node3D) -> void:
	var k := MillKit.new()
	var x0 := B_X.x
	var x1 := B_X.y
	var z0 := B_Z.x
	var z1 := B_Z.y
	k.box("damaged", Vector3(x0, F - 0.3, z0), Vector3(x1, F, z1 + 0.6), Color(0.78, 0.76, 0.72), true, "-y")
	k.box("damaged", Vector3(x0, F - 0.3, z0 - 0.6), Vector3(A_X.x - 0.3, F, z0), Color(0.78, 0.76, 0.72), true, "-y")
	k.box("damaged", Vector3(A_X.y + 0.3, F - 0.3, z0 - 0.6), Vector3(x1, F, z0), Color(0.78, 0.76, 0.72), true, "-y")
	# the north wall: beside room A down to the floor, above it from room A's roof up
	wall(k, true, x0 - 0.3, A_X.x - 0.3, z0 - 0.6, z0, F, B_TOP, [], "brick", Color(0.82, 0.76, 0.7))
	wall(k, true, A_X.y + 0.3, x1 + 0.3, z0 - 0.6, z0, F, B_TOP, [], "brick", Color(0.82, 0.76, 0.7))
	wall(k, true, A_X.x - 0.3, A_X.y + 0.3, z0 - 0.6, z0, A_TOP + 0.12, B_TOP, [], "brick", Color(0.82, 0.76, 0.7))
	wall(k, false, z0 - 0.6, z1 + 0.6, x0 - 0.3, x0, F, B_TOP, [], "brick", Color(0.82, 0.76, 0.7))
	wall(k, false, z0 - 0.6, z1 + 0.6, x1, x1 + 0.3, F, B_TOP, [MillGuide.WING_DOOR_B], "brick", Color(0.82, 0.76, 0.7))   # into the east wing
	# north wall above room A's roof, south wall with the arch into the weaving shed
	wall(k, true, x0 - 0.3, x1 + 0.3, z1, z1 + 0.6, F, B_TOP, [ARCH], "brick", Color(0.82, 0.76, 0.7))
	# roof, with a hole where it fell in (x 0..6, z 146..151)
	var hole := Rect2(0.0, 146.0, 6.0, 5.0)
	for r in [Rect2(x0, z0 - 0.6, hole.position.x - x0, z1 - z0 + 1.2), Rect2(hole.end.x, z0 - 0.6, x1 - hole.end.x, z1 - z0 + 1.2),
			Rect2(hole.position.x, z0 - 0.6, hole.size.x, hole.position.y - z0 + 0.6), Rect2(hole.position.x, hole.end.y, hole.size.x, z1 + 0.6 - hole.end.y)]:
		k.box("wood", Vector3(r.position.x, B_TOP, r.position.y), Vector3(r.end.x, B_TOP + 0.25, r.end.y), Color(0.5, 0.45, 0.4), false, "+y")
	# roof beams across, some ending at the hole, one hanging down into it
	var bx := x0 + 2.0
	while bx < x1:
		var into_hole := bx > hole.position.x and bx < hole.end.x
		if into_hole:
			k.box("iron", Vector3(bx - 0.12, B_TOP - 0.45, z0), Vector3(bx + 0.12, B_TOP, hole.position.y), MillProps.RUST)
			k.box("iron", Vector3(bx - 0.12, B_TOP - 0.45, hole.end.y), Vector3(bx + 0.12, B_TOP, z1), MillProps.RUST)
		else:
			k.box("iron", Vector3(bx - 0.12, B_TOP - 0.45, z0), Vector3(bx + 0.12, B_TOP, z1), MillProps.RUST)
		bx += 3.0
	k.obox("iron", Transform3D(Basis(Vector3.RIGHT, -1.0) * Basis(Vector3.FORWARD, 0.15), Vector3(2.8, B_TOP - 2.4, 147.6)),
		Vector3(0.24, 0.45, 5.6), MillProps.RUST)
	# the old floors: ledges along both walls at each level, broken off, with rails
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for li in B_LEVELS.size():
		var y: float = B_LEVELS[li]
		for side: float in [-1, 1]:
			var depth := 3.6 if side < 0 else 3.0
			var ex := x0 + depth if side < 0 else x1 - depth           # the broken edge
			var lz0 := z0
			var lz1 := z1
			if side > 0:
				lz0 = 148.4                                             # the lift shaft stands in the corner
			if li == 1 and side < 0:
				lz1 = 151.5                                             # this one gave way at the far end
			var lo := Vector3(minf(ex, x0 if side < 0 else x1), y - 0.35, lz0)
			var hi := Vector3(maxf(ex, x0 if side < 0 else x1), y, lz1)
			k.box("concrete", lo, hi, Color(0.7, 0.68, 0.64), false)
			# beams under it, and broken ends of boards sticking out
			var z := lz0 + 0.8
			while z < lz1:
				k.box("iron", Vector3(lo.x, y - 0.62, z - 0.1), Vector3(hi.x, y - 0.35, z + 0.1), MillProps.RUST)
				if rng.randf() < 0.5:
					var stub := Transform3D(Basis(Vector3.FORWARD, side * rng.randf_range(0.1, 0.5)),
						Vector3(ex + side * -0.3, y - 0.2, z + 0.5))
					k.obox("wood", stub, Vector3(1.0, 0.06, 0.25), Color(0.55, 0.48, 0.4))
				z += 2.2
			# the railing along the edge: posts and two rails, bent in places
			var rz := lz0 + 0.3
			while rz < lz1 - 0.2:
				k.rod("iron", Vector3(ex, y, rz), Vector3(ex - side * rng.randf_range(-0.05, 0.12), y + 1.0, rz), 0.02, 4, MillProps.RUST)
				rz += 1.5
			for ry: float in [0.5, 1.0]:
				k.rod("iron", Vector3(ex, y + ry, lz0 + 0.3), Vector3(ex, y + ry - rng.randf_range(0.0, 0.3), lz1 - 0.3), 0.018, 4, MillProps.RUST)
			# spinning frames left up there, seen from below
			if li < 2:
				var fz := lz0 + 1.8
				while fz < lz1 - 2.0:
					var fk := MillProps.spinning_frame(int(fz * 10) + li)
					var px := (x0 + ex) / 2.0 if side < 0 else (x1 + ex) / 2.0
					k.merge(fk, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(px, y, fz + 1.2)))
					fz += 6.0
	# the slab that came down, lying across the floor below its gap
	k.obox("concrete", Transform3D(Basis(Vector3.FORWARD, 0.45) * Basis(Vector3.RIGHT, 0.12), Vector3(-9.0, F + 1.1, 154.0)),
		Vector3(3.8, 0.35, 4.6), Color(0.66, 0.64, 0.6), true)
	for i in 26:
		var p := Vector3(rng.randf_range(-11.0, -5.0), F, rng.randf_range(151.0, 156.5))
		var s := Vector3(rng.randf_range(0.15, 0.6), rng.randf_range(0.08, 0.3), rng.randf_range(0.15, 0.5))
		var b := Basis(Vector3(rng.randf(), rng.randf(), rng.randf()).normalized(), rng.randf_range(0, 1.2))
		k.obox("concrete" if i % 3 else "brick", Transform3D(b, p + Vector3(0, s.y * 0.4, 0)), s, Color(0.68, 0.66, 0.62))
	# columns under the ledge edges
	for cx: float in [x0 + 3.6, x1 - 3.0]:
		for cz: float in [146.0, 150.0, 154.0]:
			if cx > 0 and cz < 148.4:
				continue
			k.cylinder("painted", Vector3(cx, F, cz), Vector3(0, B_TOP - F, 0), 0.17, 12, Color(0.3, 0.34, 0.32), false, -1.0, true)
	# spinning frames on the ground floor, either side of the way through
	for fz: float in [146.6, 150.2, 153.8]:
		for fx: float in [-5.0, 0.6]:
			k.merge(MillProps.spinning_frame(int(fz) + int(fx * 3)), Transform3D(Basis.IDENTITY, Vector3(fx, F, fz)))
			k.collider_box(Transform3D(Basis.IDENTITY, Vector3(fx, F + 0.72, fz)), Vector3(5.0, 1.45, 0.8))
		if fz > 147.0:
			k.merge(MillProps.spinning_frame(int(fz) + 9), Transform3D(Basis.IDENTITY, Vector3(14.0, F, fz)))
			k.collider_box(Transform3D(Basis.IDENTITY, Vector3(14.0, F + 0.72, fz)), Vector3(5.0, 1.45, 0.8))
	# the goods lift in the north-east corner: its cage up the full height, the car stuck at the second floor
	var lift := Rect2(16.0, 143.6, 3.4, 4.2)
	for cx: float in [lift.position.x, lift.end.x]:
		for cz: float in [lift.position.y, lift.end.y]:
			k.box("iron", Vector3(cx - 0.06, F, cz - 0.06), Vector3(cx + 0.06, B_TOP, cz + 0.06), MillProps.RUST)
	var ly := F + 0.5
	while ly < B_TOP:
		for e in [[Vector3(lift.position.x, ly, lift.position.y), Vector3(lift.end.x, ly, lift.position.y)],
				[Vector3(lift.position.x, ly, lift.end.y), Vector3(lift.end.x, ly, lift.end.y)],
				[Vector3(lift.position.x, ly, lift.position.y), Vector3(lift.position.x, ly, lift.end.y)]]:
			k.rod("iron", e[0], e[1], 0.025, 4, MillProps.RUST)
		ly += 1.1
	var gx := lift.position.x + 0.15
	while gx < lift.end.x:
		k.rod("iron", Vector3(gx, F, lift.position.y), Vector3(gx, F + 2.4, lift.position.y), 0.01, 3, MillProps.RUST)
		gx += 0.12
	var car_y := B_LEVELS[1] + 0.3
	k.box("plate", Vector3(lift.position.x + 0.1, car_y, lift.position.y + 0.1), Vector3(lift.end.x - 0.1, car_y + 0.15, lift.end.y - 0.1), Color(0.5, 0.5, 0.48))
	k.box("plate", Vector3(lift.position.x + 0.1, car_y + 2.4, lift.position.y + 0.1), Vector3(lift.end.x - 0.1, car_y + 2.5, lift.end.y - 0.1), Color(0.5, 0.5, 0.48))
	var cgx := lift.position.x + 0.15
	while cgx < lift.end.x - 0.1:
		k.rod("iron", Vector3(cgx, car_y + 0.15, lift.position.y + 0.12), Vector3(cgx, car_y + 2.4, lift.position.y + 0.12), 0.008, 3, MillProps.RUST)
		cgx += 0.1
	for c in 2:
		k.rod("iron", Vector3(lift.get_center().x - 0.3 + c * 0.6, car_y + 2.5, lift.get_center().y), Vector3(lift.get_center().x - 0.3 + c * 0.6, B_TOP, lift.get_center().y), 0.02, 4, MillProps.RUST)
	note(mi, Vector3(lift.position.x - 0.1, F + 1.5, lift.position.y + 1.2), "Tag on the lift gate",
		"OUT OF SERVICE\n\nCar stuck between 2 and 3 since Tuesday.\nEngineer called, did not come.\n\nIf it knocks, do NOT answer it.\nIt is not Dale.\n\n- Maintenance")
	# windows high on the side walls: grimy panes the night shows through, some boarded
	for side: float in [-1, 1]:
		var wx := x0 + 0.02 if side < 0 else x1 - 0.02
		for li in 4:
			var wy := F + 1.6 + li * 4.4
			var wz := z0 + 1.2
			while wz < z1 - 1.5:
				var key := "glass" if rng.randf() > 0.2 else "plywood"
				if li == 0 and side > 0 and wz < 148.0:
					wz += 4.0
					continue
				var face := Vector3(-side * 0.01, 0, 0)
				var a := Vector3(wx, wy, wz) + face
				var b := Vector3(wx, wy, wz + 1.8) + face
				var c := Vector3(wx, wy + 2.6, wz + 1.8) + face
				var d := Vector3(wx, wy + 2.6, wz) + face
				if side < 0:
					k.wall_quad(key, b, a, d, c)
				else:
					k.wall_quad(key, a, b, c, d)
				for m in 2:
					var mz := wz + 0.6 + m * 0.6
					k.box("painted", Vector3(wx - 0.03, wy, mz - 0.03), Vector3(wx + 0.03, wy + 2.6, mz + 0.03), Color(0.25, 0.28, 0.26))
				k.box("concrete", Vector3(wx - 0.12 if side < 0 else wx - 0.12, wy - 0.12, wz - 0.1), Vector3(wx + 0.12, wy, wz + 1.9), Color(0.66, 0.64, 0.6))
				wz += 4.0
	k.build(parent, "mill_b")
	# the crane hook on its chain, swaying a little over the way through
	var hook := Node3D.new()
	hook.name = "CraneHook"
	hook.position = Vector3(5.0, B_TOP - 0.5, 149.5)
	parent.add_child(hook)
	var hk := MillKit.new()
	var cy := 0.0
	while cy > -(B_TOP - F - 3.6):
		hk.obox("iron", Transform3D(Basis(Vector3.UP, 0.0 if int(-cy * 8) % 2 == 0 else PI / 2.0), Vector3(0, cy - 0.06, 0)), Vector3(0.06, 0.12, 0.015), MillProps.RUST)
		cy -= 0.11
	hk.box("iron", Vector3(-0.12, cy - 0.3, -0.06), Vector3(0.12, cy, 0.06), MillProps.RUST)
	hk.obox("iron", Transform3D(Basis(Vector3.FORWARD, 0.5), Vector3(0.08, cy - 0.5, 0)), Vector3(0.06, 0.35, 0.06), MillProps.RUST)
	hk.obox("iron", Transform3D(Basis(Vector3.FORWARD, -0.6), Vector3(-0.02, cy - 0.72, 0)), Vector3(0.06, 0.25, 0.06), MillProps.RUST)
	hk.build(hook, "hook", true)
	mi.swingers.append(hook)
	# a caged lamp still burning on a long flex over the frames
	mi.flickers.append(hanging_lamp(mi, parent, Vector3(9.5, B_TOP - 0.5, 151.0), 10.5, Color(1.0, 0.7, 0.42), 2.2, 11.0, true, true).merged({"seed": 7.0, "kind": "bulb"}))
	# the writing, the stain under the lift, the shaft of moonlight through the roof
	decal(parent, "scrawl_dont_look.png", Vector3(x0 + 0.05, F + 2.0, 152.0), Vector3(-1, 0, 0), 3.0, 1.1, 0.3)
	decal(parent, "blood_pool.png", Vector3(lift.get_center().x, F, lift.get_center().y + 0.3), Vector3.DOWN, 2.6, 2.6, 0.5, Color(1, 1, 1, 0.85))
	decal(parent, "res://assets/town/textures/puddle.png", Vector3(3.2, F, 149.0), Vector3.DOWN, 4.0, 3.4, 0.4)
	mi.add_shaft(parent, Vector3(3.0, B_TOP, 148.5), Vector2(6.0, 5.0), B_TOP - F + 2.0)
	mi.sound_at("drip_a", Vector3(3.0, F + 0.2, 149.0), -10.0, false, parent, 2.5)
	mi.watcher_spots["ledge"] = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(x0 + 2.2, B_LEVELS[1], 147.0))


# --- Room C: the weaving shed --------------------------------------------------------------

static func _room_c(mi: MillInterior, parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1995
	# split in two halves (west, east) so each culls on its own
	var halves := [MillKit.new(), MillKit.new()]
	var mid := 0.0
	var pick := func(x: float) -> MillKit: return halves[0] if x < mid else halves[1]
	var x0 := C_X.x
	var x1 := C_X.y
	var z0 := C_Z.x
	var z1 := C_Z.y
	for h in 2:
		var hx0 := x0 if h == 0 else mid
		var hx1 := mid if h == 0 else x1
		var k: MillKit = halves[h]
		k.box("floor", Vector3(hx0, F - 0.3, z0), Vector3(hx1, F, z1 + 0.3), Color(0.76, 0.74, 0.7), true, "-y")
		# north wall (the arch is in the spinning hall's south wall, already built)
		for seg in [[hx0, minf(hx1, B_X.x - 0.3)], [maxf(hx0, B_X.y + 0.3), hx1]]:
			if seg[1] > seg[0]:
				# the door in from the east wing (MillWing), where it falls in this stretch
				var wd := MillGuide.WING_DOOR_C
				var nh: Array = [wd] if wd.position.x > seg[0] and wd.end.x < seg[1] else []
				wall(k, true, seg[0], seg[1], z0 - 0.6, z0, F, C_WALL, nh)
		# south wall, with the boiler room door
		var holes: Array = []
		if BOILER_X.x > hx0 and BOILER_X.y < hx1:
			holes.append(Rect2(BOILER_X.x, F, BOILER_X.y - BOILER_X.x, 2.6))
		wall(k, true, hx0, hx1, z1, z1 + 0.3, F, C_WALL, holes)
	wall(halves[0], false, z0 - 0.6, z1 + 0.3, x0 - 0.3, x0, F, C_WALL)
	wall(halves[1], false, z0 - 0.6, z1 + 0.3, x1, x1 + 0.3, F, C_WALL)
	# the sawtooth roof: boarded slopes, north glass, gable ends in brick, valley beams
	var glass_zs: Array[float] = []
	for t in 7:
		var zh := 183.0 - t * TOOTH        # valley (low edge)
		var zl := zh - TOOTH               # ridge, where the glass stands
		glass_zs.append(zl)
		var d := Vector3(0, C_PEAK - C_WALL, -TOOTH)
		var n := Vector3(0, TOOTH, C_PEAK - C_WALL).normalized()
		var basis := Basis(Vector3.RIGHT, n, -d.normalized())
		var segs := [[x0, mid], [mid, x1]]
		for h in 2:
			var sa: float = segs[h][0]
			var sb: float = segs[h][1]
			var k: MillKit = halves[h]
			# the fallen corner: no roof over it
			if h == 0 and zl > COLLAPSE.position.y - 0.1:
				sa = COLLAPSE.end.x
				# broken boards hanging from the edge of the hole
				for b in 5:
					var bz := zh - (b + 0.5) * TOOTH / 5.0
					var by := lerpf(C_WALL, C_PEAK, (zh - bz) / TOOTH)
					k.obox("wood", Transform3D(Basis(Vector3.FORWARD, rng.randf_range(0.6, 1.3)), Vector3(sa - 0.5, by - 0.7, bz)),
						Vector3(2.0, 0.04, 0.24), Color(0.5, 0.44, 0.38))
			var centre := Vector3((sa + sb) / 2.0, (C_WALL + C_PEAK) / 2.0, (zh + zl) / 2.0)
			k.obox("wood", Transform3D(basis, centre), Vector3(sb - sa, 0.08, d.length()), Color(0.52, 0.47, 0.42))
			# the glass: panes between mullions, some broken, some painted out
			var gx := sa
			while gx < sb - 0.01:
				var gw := minf(1.4, sb - gx)
				var roll := rng.randf()
				var key := "glass_broken" if roll < 0.12 else ("dark" if roll < 0.2 else "glass")
				k.wall_quad(key, Vector3(gx, C_WALL, zl + 0.02), Vector3(gx + gw, C_WALL, zl + 0.02),
					Vector3(gx + gw, C_PEAK, zl + 0.02), Vector3(gx, C_PEAK, zl + 0.02))
				k.box("painted", Vector3(gx - 0.03, C_WALL, zl), Vector3(gx + 0.03, C_PEAK, zl + 0.06), Color(0.22, 0.25, 0.23))
				gx += gw
			k.box("painted", Vector3(sa, C_PEAK - 0.06, zl - 0.02), Vector3(sb, C_PEAK + 0.04, zl + 0.08), Color(0.22, 0.25, 0.23))
			# the valley beam and gutter, carried by the columns
			if t > 0:
				k.box("iron", Vector3(sa, C_WALL - 0.42, zh - 0.18), Vector3(sb, C_WALL, zh + 0.18), MillProps.RUST)
		# gable triangles at both ends
		for gxe: float in [x0, x1]:
			var k: MillKit = halves[0] if gxe < mid else halves[1]
			var p0 := Vector3(gxe, C_WALL, zh)
			var p1 := Vector3(gxe, C_WALL, zl)
			var p2 := Vector3(gxe, C_PEAK, zl)
			if gxe < mid:
				if zl > COLLAPSE.position.y - 0.1:
					continue
				k.wall_quad("brick", p0, p1, p2, p2, Color(0.82, 0.76, 0.7))
			else:
				k.wall_quad("brick", p1, p0, p2, p2, Color(0.82, 0.76, 0.7))
	# the columns, on the valley lines; the main aisle is left clear
	var col_x: Array[float] = []
	var cx := -37.5
	while cx < 36.0:
		if cx < AISLE.x - 0.5 or cx > AISLE.y + 0.5:
			col_x.append(cx)
		cx += 7.0
	var col_xf: Array = []
	for t in range(1, 7):
		var vz := 183.0 - t * TOOTH
		for x in col_x:
			if COLLAPSE.has_point(Vector2(x, vz)):
				continue
			if OFFICE.grow(0.4).has_point(Vector2(x, vz)):
				continue
			col_xf.append(Transform3D(Basis.IDENTITY, Vector3(x, F, vz)))
			(pick.call(x) as MillKit).collider_box(Transform3D(Basis.IDENTITY, Vector3(x, F + 2.0, vz)), Vector3(0.36, 4.0, 0.36))
	multimesh(parent, MillProps.column(C_WALL - 0.42 - F).to_mesh(), col_xf, "mill_c_columns")
	# line shafts along the valleys with pulleys, and the belts down to the looms
	for t in range(1, 7):
		var vz := 183.0 - t * TOOTH + 0.45
		var sy := F + 5.4
		for h in 2:
			var sa := x0 + 0.5 if h == 0 else mid
			var sb := mid if h == 0 else x1 - 0.5
			if h == 0 and vz > COLLAPSE.position.y:
				sa = COLLAPSE.end.x + 2.0
			var k: MillKit = halves[h]
			k.cylinder("iron", Vector3(sa, sy, vz), Vector3(sb - sa, 0, 0), 0.05, 8, MillProps.RUST, false)
			var hx := sa + 1.0
			while hx < sb:
				k.rod("iron", Vector3(hx, sy, vz), Vector3(hx, C_WALL - 0.42, vz - 0.2), 0.03, 4, MillProps.RUST)
				k.cylinder("iron", Vector3(hx + 1.7, sy, vz), Vector3(0.1, 0, 0), 0.32, 14, MillProps.RUST)
				hx += 3.5
	# the looms: a row in every bay, a few stripped, a few knocked over
	var loom_full := MillProps.loom(false, 3).to_mesh()
	var loom_bare := MillProps.loom(true, 4).to_mesh()
	var full: Array = []
	var bare: Array = []
	var running_spot := Vector3.ZERO
	for bay in 7:
		var zc := 183.0 - (bay + 0.5) * TOOTH
		if bay == 6:
			zc = 159.2
		var lx := x0 + 2.2
		while lx < x1 - 1.5:
			if lx > AISLE.x - 1.3 and lx < AISLE.y + 1.3:
				lx += 3.0
				continue
			if COLLAPSE.grow(0.6).has_point(Vector2(lx, zc)) or OFFICE.grow(1.4).has_point(Vector2(lx, zc)):
				lx += 3.0
				continue
			if bay == 6 and lx > B_X.x - 1.5 and lx < B_X.y + 1.5 and absf(lx - 4.5) < 6.0:
				lx += 3.0
				continue
			var yaw := 0.0 if bay % 2 == 0 else PI
			var b := Basis(Vector3.UP, yaw + rng.randf_range(-0.04, 0.04))
			var roll := rng.randf()
			var pos := Vector3(lx + rng.randf_range(-0.1, 0.1), F, zc)
			if roll < 0.06:
				b = Basis(Vector3.FORWARD, rng.randf_range(0.9, 1.4) * (1 if rng.randf() < 0.5 else -1)) * b
				pos.y += 0.55
			(bare if roll < 0.3 else full).append(Transform3D(b, pos))
			(pick.call(lx) as MillKit).collider_box(Transform3D(b, pos + Vector3(0, 0.7, 0)), Vector3(2.45, 1.4, 1.4))
			# a belt from the shaft down to the loom's pulley, a few snapped
			if roll >= 0.06 and rng.randf() < 0.75:
				var pulley := pos + b * Vector3(1.23, 1.02, 0.22)
				var shaft_z := 183.0 - (bay + (1 if bay % 2 == 0 else 0)) * TOOTH + 0.45
				if bay == 6:
					shaft_z = 183.0 - 6 * TOOTH + 0.45
				var top := Vector3(pulley.x, F + 5.4, shaft_z)
				var k: MillKit = pick.call(lx)
				if rng.randf() < 0.85:
					k.obox("rubber", Transform3D(Basis.looking_at(top - pulley, Vector3.RIGHT), (top + pulley) / 2.0),
						Vector3(0.008, 0.09, (top - pulley).length()), Color(0.45, 0.4, 0.34))
				else:
					k.obox("rubber", Transform3D(Basis(Vector3.RIGHT, 0.08), top + Vector3(0, -1.6, 0)), Vector3(0.09, 3.2, 0.008), Color(0.45, 0.4, 0.34))
			if bay == 2 and running_spot == Vector3.ZERO and lx > 12.0:
				running_spot = pos
			lx += 3.0
	multimesh(parent, loom_full, full, "mill_c_looms")
	multimesh(parent, loom_bare, bare, "mill_c_looms_bare")
	mi.loom_spot = running_spot
	mi.sound_at("loom", running_spot + Vector3(0, 1.0, 0), -2.0, true, parent, 0.0, "loom")
	# the collapsed corner: rubble, a fallen truss, the roof boards and glass on the floor
	var ck: MillKit = halves[0]
	for i in 90:
		var p := Vector3(rng.randf_range(COLLAPSE.position.x + 0.5, COLLAPSE.end.x - 0.3), F,
			rng.randf_range(COLLAPSE.position.y + 0.5, COLLAPSE.end.y - 0.4))
		var heap := 1.0 - clampf(p.distance_to(Vector3(-38.0, F, 178.0)) / 7.0, 0.0, 1.0)
		var s := Vector3(rng.randf_range(0.2, 1.4), rng.randf_range(0.05, 0.3), rng.randf_range(0.2, 1.1))
		var key: String = ["brick", "wood", "tin", "concrete", "wood"][i % 5]
		var b := Basis(Vector3(rng.randf() - 0.5, rng.randf() * 0.3 + 0.1, rng.randf() - 0.5).normalized(), rng.randf_range(0.0, 0.9)) \
			* Basis(Vector3.UP, rng.randf() * TAU)
		p.y += heap * rng.randf_range(0.0, 1.6) + s.y * 0.5
		ck.obox(key, Transform3D(b, p), s, Color(0.7, 0.66, 0.6), heap > 0.5 and s.x > 0.8)
	ck.obox("iron", Transform3D(Basis(Vector3.FORWARD, 0.95) * Basis(Vector3.UP, 0.4), Vector3(-35.0, F + 3.4, 176.5)), Vector3(9.5, 0.4, 0.25), MillProps.RUST, true)
	ck.obox("iron", Transform3D(Basis(Vector3.FORWARD, 0.95) * Basis(Vector3.UP, 0.4), Vector3(-35.0, F + 3.0, 176.6)), Vector3(9.0, 0.08, 0.6), MillProps.RUST)
	ck.collider_box(Transform3D(Basis.IDENTITY, Vector3(-38.5, F + 0.6, 178.0)), Vector3(7.5, 1.2, 7.0))
	decal(parent, "res://assets/town/textures/puddle.png", Vector3(-33.0, F, 174.0), Vector3.DOWN, 5.0, 4.0, 0.4)
	mi.add_rain(parent, Vector3(-37.0, C_PEAK + 1.0, 177.0), Vector3(6.0, 0.5, 5.0))
	mi.sound_at("drip_b", Vector3(-34.0, F + 0.3, 175.0), -6.0, false, parent, 1.7)
	# the foreman's office in the south-east corner: plywood below, glass above
	var ok: MillKit = halves[1]
	var o := OFFICE
	var oy := F + 2.7
	var door_gap := Rect2(o.position.x + 1.5, F, 1.0, 2.1)
	ok.box("plywood", Vector3(o.position.x, F, o.position.y - 0.08), Vector3(door_gap.position.x, F + 1.1, o.position.y), Color(0.7, 0.64, 0.56), true)
	ok.box("plywood", Vector3(door_gap.end.x, F, o.position.y - 0.08), Vector3(o.end.x, F + 1.1, o.position.y), Color(0.7, 0.64, 0.56), true)
	ok.box("plywood", Vector3(o.position.x - 0.08, F, o.position.y), Vector3(o.position.x, F + 1.1, o.end.y), Color(0.7, 0.64, 0.56), true)
	ok.box("glass_clear", Vector3(door_gap.end.x, F + 1.1, o.position.y - 0.05), Vector3(o.end.x, oy - 0.1, o.position.y - 0.03), Color.WHITE, false, "+x-x+y-y")
	ok.box("glass_clear", Vector3(o.position.x, F + 1.1, o.position.y - 0.05), Vector3(door_gap.position.x, oy - 0.1, o.position.y - 0.03), Color.WHITE, false, "+x-x+y-y")
	ok.box("glass_clear", Vector3(o.position.x - 0.05, F + 1.1, o.position.y), Vector3(o.position.x - 0.03, oy - 0.1, o.end.y), Color.WHITE, false, "+z-z+y-y+x")
	ok.collider_box(Transform3D(Basis.IDENTITY, Vector3((door_gap.end.x + o.end.x) / 2.0, F + 1.9, o.position.y - 0.04)), Vector3(o.end.x - door_gap.end.x, 1.6, 0.08))
	ok.collider_box(Transform3D(Basis.IDENTITY, Vector3((o.position.x + door_gap.position.x) / 2.0, F + 1.9, o.position.y - 0.04)), Vector3(door_gap.position.x - o.position.x, 1.6, 0.08))
	ok.collider_box(Transform3D(Basis.IDENTITY, Vector3(o.position.x - 0.04, F + 1.9, (o.position.y + o.end.y) / 2.0)), Vector3(0.08, 1.6, o.size.y))
	ok.box("wood", Vector3(o.position.x - 0.1, oy - 0.1, o.position.y - 0.1), Vector3(o.end.x, oy + 0.06, o.end.y), Color(0.55, 0.5, 0.44))
	for mx in range(int(o.position.x) + 1, int(o.end.x), 1):
		if mx < door_gap.position.x or mx > door_gap.end.x:
			ok.box("wood", Vector3(mx - 0.04, F + 1.1, o.position.y - 0.08), Vector3(mx + 0.04, oy - 0.1, o.position.y), Color(0.5, 0.44, 0.38))
	# inside: the desk, a chair pushed back, filing cabinets, the radio, a lamp
	var dk := Vector3(34.2, F, 179.6)
	ok.box("wood", dk + Vector3(-0.9, 0.72, -0.45), dk + Vector3(0.9, 0.78, 0.45), Color(0.5, 0.4, 0.32), true)
	for lx: float in [-0.85, 0.75]:
		ok.box("wood", dk + Vector3(lx, 0.0, -0.4), dk + Vector3(lx + 0.1, 0.72, 0.4), Color(0.45, 0.37, 0.3))
	ok.box("plaster", dk + Vector3(-0.4, 0.78, -0.2), dk + Vector3(0.2, 0.79, 0.15), Color(0.86, 0.82, 0.72))
	ok.obox("wood", Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.25), dk + Vector3(0.3, 0.45, -1.2)), Vector3(0.45, 0.06, 0.45), Color(0.45, 0.37, 0.3))
	ok.obox("wood", Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -0.1), dk + Vector3(0.42, 0.75, -1.45)), Vector3(0.45, 0.6, 0.05), Color(0.45, 0.37, 0.3))
	for i in 3:
		var fz := 175.0 + i * 0.6
		ok.box("painted", Vector3(o.end.x - 0.55, F, fz), Vector3(o.end.x - 0.02, F + 1.32, fz + 0.5), Color(0.4, 0.42, 0.4), true)
		for dz in 4:
			ok.box("dark", Vector3(o.end.x - 0.56, F + 0.3 + dz * 0.3, fz + 0.05), Vector3(o.end.x - 0.55, F + 0.32 + dz * 0.3, fz + 0.45))
	ok.box("painted", dk + Vector3(0.45, 0.78, 0.1), dk + Vector3(0.8, 0.98, 0.3), Color(0.25, 0.2, 0.18))
	ok.lathe("painted", dk + Vector3(-0.65, 0.78, 0.2), [Vector2(0.08, 0.0), Vector2(0.08, 0.02), Vector2(0.015, 0.03), Vector2(0.015, 0.3),
		Vector2(0.03, 0.31), Vector2(0.14, 0.44), Vector2(0.12, 0.45)], 12, Color(0.2, 0.3, 0.24))
	note(mi, dk + Vector3(-0.1, 0.9, 0.0), "Foreman's log",
		"3 Oct - Night shift says the looms on row six start by themselves after the second tone. Told them it is the line shaft.\n\n11 Oct - Counted the dress forms in stores. There are more than we bought.\n\n19 Oct - Kessler will not go past the boiler door. Says somebody knocks from the other side. The boiler has been cold since spring.\n\n26 Oct - Elian Vale signed for a delivery. I have seen the county notice. I have seen the signature. It is her hand.\n\n30 Oct - Nobody clocked out tonight. I can hear them working.\n\n31 Oct - Last shift. If you are reading this, do not wait for the second tone.\nGo home.")
	mi.flickers.append({"light": omni(parent, dk + Vector3(-0.65, 1.08, 0.2), Color(1.0, 0.68, 0.38), 1.4, 5.5, true),
		"mat": null, "base": 1.4, "emit": 0.0, "seed": 11.0, "kind": "lamp"})
	var lamp_bulb := MeshInstance3D.new()
	var lamp_mat := (MillKit.material("bulb") as StandardMaterial3D).duplicate() as StandardMaterial3D
	lamp_bulb.mesh = MillProps.bulb_mesh(lamp_mat, 0.03)
	lamp_bulb.position = dk + Vector3(-0.65, 1.12, 0.2)
	parent.add_child(lamp_bulb)
	mi.flickers[-1]["mat"] = lamp_mat
	mi.flickers[-1]["emit"] = lamp_mat.emission_energy_multiplier
	mi.sound_at("radio", dk + Vector3(0.6, 0.9, 0.2), -12.0, true, parent, 0.0, "radio")
	mi.radio_pos = dk + Vector3(0.6, 0.9, 0.2)
	decal(parent, "calendar_1995.png", Vector3(o.end.x - 0.04, F + 1.7, 180.5), Vector3(1, 0, 0), 0.5, 0.62, 0.15)
	decal(parent, "scrawl_tally.png", Vector3(o.end.x - 0.04, F + 1.6, 172.6), Vector3(1, 0, 0), 2.2, 1.1, 0.15)
	var poster := Sprite3D.new()
	poster.texture = load("res://assets/town/textures/mill_notices.png")
	poster.region_enabled = true
	poster.region_rect = Rect2(0, 256, 512, 256)
	poster.pixel_size = 0.0011
	poster.shaded = true
	poster.double_sided = false
	poster.position = Vector3(o.end.x - 0.03, F + 1.65, 177.6)
	poster.rotation.y = -PI / 2.0
	parent.add_child(poster)
	note(mi, poster.position + Vector3(-0.3, 0, 0), "County notice, pinned up",
		"MISSING\nELIAN VALE\nLAST SEEN 18 OCT 1994\nCOUNTY FILE 071\n\nSomeone has written underneath, in pencil:\n\"She came back for her cards.\"")
	# the boiler room door, chained, and what is written beside it
	var bk: MillKit = halves[0]
	var bdx := BOILER_X
	for leaf in 2:
		var lx0 := bdx.x + leaf * (bdx.y - bdx.x) / 2.0
		bk.box("plate", Vector3(lx0 + 0.02, F, z1 - 0.06), Vector3(lx0 + (bdx.y - bdx.x) / 2.0 - 0.02, F + 2.58, z1), Color(0.4, 0.38, 0.36), true)
	bk.box("painted", Vector3(bdx.x - 0.1, F + 2.58, z1 - 0.1), Vector3(bdx.y + 0.1, F + 2.7, z1), Color(0.3, 0.32, 0.3))
	for c in 14:
		var cxp := lerpf(bdx.x + 0.2, bdx.y - 0.2, c / 13.0)
		var sag := sin(c / 13.0 * PI) * 0.18
		bk.obox("iron", Transform3D(Basis(Vector3.RIGHT, 0.0 if c % 2 == 0 else PI / 2.0), Vector3(cxp, F + 1.25 - sag, z1 - 0.1)), Vector3(0.16, 0.05, 0.02), MillProps.RUST)
	bk.box("iron", Vector3(-19.4, F + 0.95, z1 - 0.16), Vector3(-19.2, F + 1.17, z1 - 0.1), Color(0.5, 0.45, 0.35))
	mi.boiler_door = Vector3((bdx.x + bdx.y) / 2.0, F + 1.2, z1 - 0.2)
	var red := omni(parent, Vector3(-19.3, F + 3.0, z1 - 0.3), Color(1.0, 0.08, 0.04), 1.2, 6.0, false)
	mi.flickers.append({"light": red, "mat": MillKit.material("red_lamp"), "base": 1.2, "emit": 4.0, "seed": 21.0, "kind": "pulse"})
	bk.box("red_lamp", Vector3(-19.45, F + 2.85, z1 - 0.12), Vector3(-19.15, F + 3.05, z1 - 0.02))
	decal(parent, "blood_hands.png", Vector3(-19.3, F + 1.3, z1 - 0.05), Vector3(0, 0, 1), 2.2, 1.8, 0.3)
	decal(parent, "scrawl_elian.png", Vector3(-26.5, F + 2.2, z1 - 0.04), Vector3(0, 0, 1), 6.5, 1.6, 0.3)
	decal(parent, "blood_drag.png", Vector3(-12.0, F, 181.0), Vector3.DOWN, 2.0, 16.0, 0.4, Color(1, 1, 1, 0.9), Vector3(1, 0, 0.3))
	decal(parent, "blood_drag.png", Vector3(-4.0, F, 179.5), Vector3.DOWN, 1.8, 8.0, 0.4, Color(1, 1, 1, 0.8), Vector3(1, 0, -0.2))
	# the big writing: across the south wall at the end of the aisle, and above the looms
	decal(parent, "scrawl_clocked_out.png", Vector3(4.5, F + 4.0, z1 - 0.05), Vector3(0, 0, 1), 11.0, 2.75, 0.3)
	decal(parent, "scrawl_looms.png", Vector3(-24.0, F + 4.2, z0 + 0.05), Vector3(0, 0, -1), 10.0, 2.5, 0.3)
	decal(parent, "scrawl_wears_us.png", Vector3(x1 - 0.05, F + 3.4, 165.0), Vector3(1, 0, 0), 5.0, 1.9, 0.3)
	for i in 14:
		var p := Vector3(rng.randf_range(x0 + 4.0, x1 - 10.0), F, rng.randf_range(z0 + 1.0, z1 - 1.0))
		decal(parent, "res://assets/town/textures/oil_stain.png", p, Vector3.DOWN, rng.randf_range(1.2, 2.6), rng.randf_range(1.2, 2.6), 0.4,
			Color(1, 1, 1, 0.8), Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized())
	for i in 6:
		var p := Vector3(rng.randf_range(x0 + 14.0, x1 - 10.0), F, glass_zs[i] + 4.6 + rng.randf_range(-0.5, 0.5))
		decal(parent, "res://assets/town/textures/puddle.png", p, Vector3.DOWN, rng.randf_range(2.0, 4.0), rng.randf_range(1.5, 3.0), 0.4)
	for i in 10:
		var p := Vector3(rng.randf_range(x0 + 2.0, x1 - 2.0), F, rng.randf_range(z0 + 1.0, z1 - 1.0))
		decal(parent, "res://assets/town/textures/litter.png", p, Vector3.DOWN, 1.6, 1.6, 0.3)
	# build the two halves
	halves[0].build(parent, "mill_c_west")
	halves[1].build(parent, "mill_c_east")
	# the sheets hanging from the valley beams
	var spots: Array = []
	for t in range(1, 7):
		var vz := 183.0 - t * TOOTH
		for j in 3:
			var sx := rng.randf_range(x0 + 14.0, x1 - 12.0)
			if absf(sx - 4.5) < 2.5:
				sx += 5.0
			spots.append(Vector3(sx, C_WALL - 0.45, vz + rng.randf_range(-0.3, 0.3)))
	for zz: float in [167.0, 174.0]:
		spots.append(Vector3(3.2, C_WALL - 0.45, zz))
	for p in spots:
		mi.add_sheet(parent, p, rng.randf_range(4.8, 7.6), rng.randf_range(1.4, 2.2), rng.randf() * TAU)
	# the moonlight shafts through the north glass (Low only), the lamps down the aisle
	for zl in glass_zs:
		mi.add_glass_shaft(parent, zl, x0, x1)
	for i in 5:
		var lz := 161.5 + i * 4.6
		mi.aisle_lamps.append(hanging_lamp(mi, parent, Vector3(4.5, C_WALL - 0.42, lz), 3.2, Color(1.0, 0.72, 0.44), 2.6, 12.0, false, i == 2))
	# dress forms: in clusters among the looms, and a row in the aisle with their backs to you
	var forms: Array[Vector3] = []
	for i in 22:
		var bay := rng.randi_range(0, 5)
		var zc := 183.0 - (bay + 1) * TOOTH + rng.randf_range(-0.4, 0.4)
		var fx := rng.randf_range(x0 + 12.0, x1 - 11.0)
		if absf(fx - 4.5) < 3.2:
			fx += 7.0
		forms.append(Vector3(fx, F, zc))
	for i in forms.size():
		mi.add_form(parent, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), forms[i]), i % 4 == 0, i)
	for i in 7:
		var p := Vector3(2.2 + i * 0.75, F, 178.6 + (i % 2) * 0.35)
		mi.lineup.append(mi.add_form(parent, Transform3D(Basis(Vector3.UP, PI + rng.randf_range(-0.1, 0.1)), p), true, 100 + i))
	mi.watcher_spots["aisle_end"] = Transform3D(Basis.IDENTITY, Vector3(4.6, F, 181.6))
	mi.watcher_spots["between_looms"] = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-6.0, F, 173.7))
	mi.watcher_spots["office"] = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(31.0, F, 176.0))
	mi.watcher_spots["collapse"] = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(-30.0, F, 168.0))
