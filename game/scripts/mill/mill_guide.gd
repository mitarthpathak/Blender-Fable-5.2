class_name MillGuide
extends RefCounted
## Finding the way through the mill (MillBuild.build calls build()). Before, a
## step through the dock door led into black, and nothing said where to go.
## Now every way on is marked by light: caged wall lamps along the receiving
## bay, a lamp and a sign over each doorway (fire door, the arch, the door into
## the east wing), green EXIT signs that lead back out, and in the weaving shed
## EXIT signs hanging over the main aisle, its edges painted in yellow.
## Signs are Label3D over a painted board; lamps are the mill's own (they
## flicker with the others, and the horror's dimming takes them too).

const F := MillBuild.F
const WARM := Color(1.0, 0.74, 0.46)
const EXIT_GREEN := Color(0.25, 1.0, 0.5)
## The door from the spinning hall into the east wing, in its east wall (x 19.7).
const WING_DOOR_B := Rect2(151.0, F, 1.8, 2.3)        # z, y, width, height
## The door from the east wing into the weaving shed, in its north wall (z 157.3).
const WING_DOOR_C := Rect2(22.0, F, 1.6, 2.3)         # x, y, width, height


static func build(mi: MillInterior, room_a: Node3D, deep: Node3D) -> void:
	# --- the receiving bay: lamps along the back wall, the way on lit and marked
	var z_a := MillBuild.A_Z.y - 0.06
	for x: float in [-6.0, 0.0, 13.6]:
		wall_lamp(mi, room_a, Vector3(x, F + 2.55, z_a), PI, x == 13.6)
	var fd := MillBuild.FIRE_DOOR
	wall_lamp(mi, room_a, Vector3(fd.get_center().x, fd.end.y + 0.35, z_a), PI)
	plaque(room_a, Vector3(fd.get_center().x, fd.end.y + 0.78, z_a), PI, "SPINNING HALL", Color(0.86, 0.82, 0.7), Color(0.12, 0.12, 0.1))
	# --- the spinning hall: the door into the east wing, the arch, and the way back out
	var x_b := MillBuild.B_X.y - 0.06
	var wz := WING_DOOR_B.position.x + WING_DOOR_B.size.x * 0.5
	wall_lamp(mi, deep, Vector3(x_b, WING_DOOR_B.end.y + 0.4, wz), -PI / 2.0)
	plaque(deep, Vector3(x_b, WING_DOOR_B.end.y + 0.85, wz), -PI / 2.0, "INFIRMARY  ·  OFFICES", Color(0.86, 0.82, 0.7), Color(0.1, 0.18, 0.22))
	var arch := MillBuild.ARCH
	var z_b := MillBuild.B_Z.y - 0.06
	wall_lamp(mi, deep, Vector3(arch.get_center().x, arch.end.y + 0.35, z_b), PI)
	plaque(deep, Vector3(arch.get_center().x, arch.end.y + 0.8, z_b), PI, "WEAVING SHED", Color(0.86, 0.82, 0.7), Color(0.12, 0.12, 0.1))
	exit_sign(mi, deep, Vector3(fd.get_center().x, fd.end.y + 0.45, MillBuild.B_Z.x + 0.06), 0.0, "EXIT  ↑")
	# --- the weaving shed: EXIT over the arch and the wing door, signs over the aisle
	var z_c := MillBuild.C_Z.x + 0.06
	exit_sign(mi, deep, Vector3(arch.get_center().x, arch.end.y + 0.45, z_c), 0.0, "EXIT")
	plaque(deep, Vector3(WING_DOOR_C.get_center().x, WING_DOOR_C.end.y + 0.5, z_c), 0.0, "INFIRMARY", Color(0.86, 0.82, 0.7), Color(0.1, 0.18, 0.22))
	wall_lamp(mi, deep, Vector3(WING_DOOR_C.get_center().x, WING_DOOR_C.end.y + 0.15, z_c), 0.0, true)
	var aisle := (MillBuild.AISLE.x + MillBuild.AISLE.y) * 0.5
	for z: float in [164.0, 172.0, 180.0]:
		hanging_exit(mi, deep, Vector3(aisle, F + 3.3, z), MillBuild.C_WALL)
	# yellow safety lines down both edges of the main aisle
	var k := MillKit.new()
	for x: float in [MillBuild.AISLE.x, MillBuild.AISLE.y]:
		k.box("painted", Vector3(x - 0.05, F, MillBuild.C_Z.x + 0.4), Vector3(x + 0.05, F + 0.004, MillBuild.C_Z.y - 0.4), Color(0.95, 0.75, 0.15))
	k.build(deep, "mill_aisle_lines", false)


## A caged bulkhead lamp on a wall, facing `yaw` (0 faces +z): warm, short reach.
static func wall_lamp(mi: MillInterior, parent: Node3D, at: Vector3, yaw: float, failing := false) -> void:
	var b := Basis(Vector3.UP, yaw)
	var k := MillKit.new()
	k.obox("painted", Transform3D(b, at + b * Vector3(0, 0, 0.04)), Vector3(0.26, 0.2, 0.08), Color(0.28, 0.3, 0.28))
	for i in 3:
		k.obox("iron", Transform3D(b, at + b * Vector3(-0.08 + i * 0.08, 0, 0.13)), Vector3(0.012, 0.18, 0.012), MillProps.RUST)
	k.obox("iron", Transform3D(b, at + b * Vector3(0, 0, 0.13)), Vector3(0.2, 0.012, 0.012), MillProps.RUST)
	k.build(parent, "mill_wall_lamp", false)
	var mat := (MillKit.material("bulb") as StandardMaterial3D).duplicate() as StandardMaterial3D
	mat.emission = WARM
	mat.emission_energy_multiplier = 4.0
	var bulb := MeshInstance3D.new()
	bulb.mesh = MillProps.bulb_mesh(mat, 0.055)
	bulb.position = at + b * Vector3(0, 0, 0.11)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(bulb)
	var light := MillBuild.omni(parent, at + b * Vector3(0, -0.05, 0.3), WARM, 1.1, 7.0)
	mi.flickers.append({"light": light, "mat": mat, "base": 1.1, "emit": 4.0, "seed": at.x * 3.1 + at.z,
		"kind": "bulb" if failing else "lamp"})


## A painted board with lettering, on a wall, facing `yaw`.
static func plaque(parent: Node3D, at: Vector3, yaw: float, text: String, board: Color, ink: Color) -> Label3D:
	var b := Basis(Vector3.UP, yaw)
	var width := 0.16 + text.length() * 0.085
	var k := MillKit.new()
	k.obox("painted", Transform3D(b, at + b * Vector3(0, 0, 0.015)), Vector3(width, 0.3, 0.03), board)
	k.build(parent, "mill_sign", false)
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.0035
	label.modulate = ink
	label.outline_size = 0
	label.double_sided = false
	label.transform = Transform3D(b, at + b * Vector3(0, 0, 0.032))
	parent.add_child(label)
	return label


## A lit green EXIT box over a doorway, with a little green light of its own.
static func exit_sign(mi: MillInterior, parent: Node3D, at: Vector3, yaw: float, text: String) -> void:
	var b := Basis(Vector3.UP, yaw)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.5, 0.22)
	mat.emission_enabled = true
	mat.emission = EXIT_GREEN
	mat.emission_energy_multiplier = 1.6
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.62, 0.24, 0.07)
	bm.material = mat
	box.mesh = bm
	box.transform = Transform3D(b, at + b * Vector3(0, 0, 0.04))
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(box)
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = 0.0032
	label.modulate = Color(0.92, 1.0, 0.94)
	label.shaded = false
	label.transform = Transform3D(b, at + b * Vector3(0, 0, 0.078))
	parent.add_child(label)
	var light := MillBuild.omni(parent, at + b * Vector3(0, -0.2, 0.35), EXIT_GREEN, 0.35, 4.5)
	mi.flickers.append({"light": light, "mat": mat, "base": 0.35, "emit": 1.6, "seed": at.z, "kind": "lamp"})


## An EXIT sign hung on chains over the aisle, lettered both ways, pointing
## back to the arch (towards -z).
static func hanging_exit(mi: MillInterior, parent: Node3D, at: Vector3, ceiling: float) -> void:
	var k := MillKit.new()
	for dx: float in [-0.25, 0.25]:
		k.rod("iron", at + Vector3(dx, 0.13, 0), Vector3(at.x + dx, ceiling, at.z), 0.006, 3, MillProps.RUST)
	k.build(parent, "mill_exit_chain", false)
	exit_sign(mi, parent, at, 0.0, "EXIT  ↑")                          # seen walking out: ahead
	exit_sign(mi, parent, at - Vector3(0, 0, 0.09), PI, "EXIT  ↓")     # seen walking in: behind you
