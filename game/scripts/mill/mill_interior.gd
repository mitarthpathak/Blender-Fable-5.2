class_name MillInterior
extends Node3D
## The way into the Halden mill, and everything inside it.
##
## town.gd calls MillInterior.attach(self) once the town is set up. Then:
##
## - the middle dock door of the receiving facade is opened: the facade's
##   front and back faces are rebuilt with a doorway cut through them, the
##   door's slats are taken out, and a jammed roller shutter, steps up to the
##   dock and a doorway through the wall are added (scripts/mill/mill_build.gd);
## - inside are three rooms, all within the mill's outside walls: the
##   receiving bay, the four-storey spinning hall and the weaving shed;
## - while the camera is inside, the mill has its own environment (dark,
##   dusty, its own fog), the distant mill shell is hidden, and deeper in the
##   street, the house and the night outside are put away; its own moonlight
##   comes through the roof glass;
## - E opens doors, reads what is left lying about and turns off the radio;
## - MillHorror (scripts/mill/mill_horror.gd) runs what happens in there.
##
## Command line (after `--`, with `--world=town`):
##   --mill-selftest   walk from the yard into the mill and through it, and out
##   --wing-selftest   walk through the east wing, up its stairs, and out into the weaving shed
##   --mill-shots      screenshots inside [--out=dir] [--frames=n] [--views=a,b]
##                     [--lock-exposure: eyes fully adjusted and the flicker clock
##                     held, so two captures compare; --no-grain: see graphics_extras;
##                     --stats: print frame time, draw calls and primitives per view]

const LAYER := 1
const CUT := AABB(Vector3(0.95, -2.62, 136.74), Vector3(4.1, 3.7, 0.24))   # the dock door, through the facade
const FOOTPRINT := Rect2(-44.0, 138.32, 82.0, 45.0)                         # inside the mill, x and z
const DEEP_Z := 143.0                                                       # past the receiving bay
const SOUNDS := "res://assets/mill/audio/"
const LOOPS := ["drone", "loom", "radio", "buzz", "heartbeat"]

## Fixed views for --mill-shots: position, look at.
const VIEWS := {
	"dock": [Vector3(6.0, -1.6, 129.5), Vector3(3.0, -1.2, 137.5)],
	"doorway": [Vector3(3.0, -0.8, 134.6), Vector3(3.0, -1.0, 142.0)],
	"receiving": [Vector3(-3.0, -0.6, 138.9), Vector3(12.0, -1.6, 142.4)],
	"spinning_hall": [Vector3(9.0, -0.9, 144.0), Vector3(-3.0, 4.0, 154.0)],
	"spinning_up": [Vector3(6.0, -0.8, 155.5), Vector3(-8.0, 9.0, 146.0)],
	"weaving": [Vector3(4.5, -0.75, 158.5), Vector3(4.5, -0.6, 182.0)],
	"weaving_wide": [Vector3(-2.0, 2.4, 159.0), Vector3(-30.0, -1.5, 176.0)],
	"weaving_east": [Vector3(8.0, -0.8, 170.5), Vector3(30.0, -0.5, 172.0)],
	"lineup": [Vector3(4.5, -0.8, 172.5), Vector3(4.5, -1.0, 180.0)],
	"collapse": [Vector3(-22.0, -0.6, 168.0), Vector3(-37.0, 0.0, 177.0)],
	"office": [Vector3(30.8, -0.8, 170.2), Vector3(35.0, -1.3, 180.0)],
	"boiler": [Vector3(-14.0, -0.9, 176.0), Vector3(-19.3, -1.3, 182.7)],
	# the east wing (MillWing)
	"lobby": [Vector3(20.8, -0.85, 139.2), Vector3(33.0, -1.5, 143.6)],
	"lobby_desk": [Vector3(26.8, -0.85, 145.9), Vector3(31.5, -1.4, 140.3)],
	"office_close": [Vector3(30.1, -0.95, 143.7), Vector3(31.2, -1.7, 141.8)],
	"office_sweep": [Vector3(28.9, -1.05, 143.0), Vector3(31.6, -1.75, 141.9)],
	"wing_corridor": [Vector3(20.5, -0.85, 151.9), Vector3(33.0, -1.2, 151.9)],
	"exam": [Vector3(24.6, -0.85, 150.3), Vector3(20.5, -1.7, 147.4)],
	"ward": [Vector3(27.7, -0.85, 153.4), Vector3(31.0, -1.6, 156.5)],
	"ward_close": [Vector3(28.7, -0.95, 153.7), Vector3(27.5, -1.9, 155.7)],
	"ward_bed": [Vector3(28.45, -1.2, 155.0), Vector3(27.55, -1.85, 156.1)],
	"ward_east": [Vector3(29.4, -0.95, 153.55), Vector3(31.4, -1.9, 155.9)],
	"stairs": [Vector3(34.1, -0.85, 156.3), Vector3(36.2, 0.6, 149.4)],
	"training": [Vector3(32.4, 2.95, 145.7), Vector3(21.0, 1.9, 139.8)],
	"training_side": [Vector3(20.6, 2.95, 145.6), Vector3(30.5, 2.0, 139.2)],
	"wing_office": [Vector3(33.6, 2.95, 145.8), Vector3(36.9, 2.2, 139.4)],
	"records": [Vector3(25.2, 2.95, 149.1), Vector3(25.2, 2.1, 156.2)],
	"staff": [Vector3(27.4, 2.95, 149.3), Vector3(31.5, 1.9, 155.6)],
}

var main: Node
var world: Node3D
var town: Node3D
var player: CharacterBody3D
var deep_root: Node3D
var room_a_root: Node3D
var horror: MillHorror

var notes: Array = []                # {pos, title, text}
var doors: Array = []                # {pivot, closed, open_yaw, open, centre, label}
var flickers: Array = []             # {light, mat, base, emit, seed, kind}
var aisle_lamps: Array = []          # the hanging lamps down the weaving shed's main aisle
var swingers: Array[Node3D] = []     # things hanging that sway: the crane hook
var forms: Array[Node3D] = []        # the dress forms
var lineup: Array[Node3D] = []       # the ones in the aisle, backs turned
var sheets: Array[MeshInstance3D] = []
var sounds := {}                     # key -> AudioStreamPlayer3D
var watcher_spots := {}              # name -> Transform3D
var loom_spot := Vector3.ZERO
var radio_pos := Vector3.ZERO
var boiler_door := Vector3.ZERO

var zone := "out"                    # out, a (receiving bay), deep (B and C)
var inside_since := 0.0
var _env: Environment
var _moon: DirectionalLight3D
var _shafts: Array[MeshInstance3D] = []
var _rain: GPUParticles3D
var _dust: GPUParticles3D
var _drone: AudioStreamPlayer
var _cam_with_env: Camera3D
var _quality := ""
var _time := 0.0
var _lock_exposure := false        # --mill-shots --lock-exposure: comparison captures
var _noise := FastNoiseLite.new()
var _oneshots: Array = []            # [player, interval, timer]
var _prompt: Label
var _hint: Label
var _hint_time := 0.0
var _panel: PanelContainer
var _panel_title: Label
var _panel_text: Label
var _reading := false
var _streams := {}
var _sheet_mat: ShaderMaterial
var _radio_on := true


## Build the mill under the town world's root. Returns the node.
static func attach(world_root: Node3D) -> MillInterior:
	var mi := MillInterior.new()
	mi.name = "MillInterior"
	world_root.add_child(mi)
	mi.setup(world_root)
	return mi


func setup(world_root: Node3D) -> void:
	world = world_root
	main = world.get_parent()
	town = world.get_node_or_null("Town")
	_noise.frequency = 1.0
	_make_bus()
	if town:
		_open_facade(town)
	MillBuild.build(self)
	_make_lighting()
	_make_particles()
	_make_ui()
	_drone = AudioStreamPlayer.new()
	_drone.stream = _stream("drone", true)
	_drone.bus = "Mill"
	_drone.volume_db = -60.0
	add_child(_drone)
	horror = MillHorror.new()
	horror.name = "MillHorror"
	add_child(horror)
	horror.setup(self)
	_set_zone("out", true)
	var args := OS.get_cmdline_user_args()
	if "--mill-selftest" in args:
		_self_test.call_deferred()
	elif "--wing-selftest" in args:
		_wing_test.call_deferred()
	elif "--mill-shots" in args:
		_shots.call_deferred()


# --- Cutting the doorway into the facade --------------------------------------------

## The dock facade's front (z 136.95) and back (138.3) are single big quads:
## each is rebuilt with the doorway left out, its uvs and colours carried over
## exactly. The middle dock door (its dark box and slats) is taken out, and so
## is the far mill shell's loading-shed front, which stood inside the wall and
## would show through the doorway.
func _open_facade(town_node: Node3D) -> void:
	var facade := town_node.get_node_or_null("barrier_mill_receiving") as MeshInstance3D
	if facade:
		var rebuilt := _cut(facade, true)
		var body := facade.get_node_or_null("barrier_mill_receiving_col")
		for child in facade.get_children():
			if child is StaticBody3D:
				child.free()
		facade.create_trimesh_collision()
		print("mill doorway: facade rebuilt (%d faces), collision %s" % [rebuilt, "replaced" if body else "made"])
	var shell := town_node.get_node_or_null("backdrop_mill") as MeshInstance3D
	if shell:
		_cut(shell, false)
	# the invisible wall along the yard's south edge (inside the facade) gets a
	# gap at the doorway: two boxes either side of it
	var edge := town_node.get_node_or_null("edge_wall_yard_s") as StaticBody3D
	if edge:
		for child in edge.get_children():
			child.free()
		var gap := Vector2(MillBuild.DOOR.position.x - 0.25, MillBuild.DOOR.end.x + 0.25)
		for span in [Vector2(-9.0, gap.x), Vector2(gap.y, 19.0)]:
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(span.y - span.x, 12.0, 0.3)
			cs.shape = bs
			cs.position = edge.transform.affine_inverse() * Vector3((span.x + span.y) / 2.0, -2.0, 137.15)
			edge.add_child(cs)


func _cut(mi: MeshInstance3D, facade: bool) -> int:
	var xf := mi.transform
	var inv := xf.affine_inverse()
	var mesh := ArrayMesh.new()
	var rebuilt := 0
	for s in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(s)
		var mat := mi.mesh.surface_get_material(s)
		var mname := mat.resource_name if mat else ""
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			idx = PackedInt32Array(range(verts.size()))
		var kept := PackedInt32Array()
		var big: Array = []          # big quads to rebuild: [z, facing (+1/-1), vertex indices]
		for t in range(0, idx.size(), 3):
			var a := xf * verts[idx[t]]
			var b := xf * verts[idx[t + 1]]
			var c := xf * verts[idx[t + 2]]
			var box := AABB(a, Vector3.ZERO).expand(b).expand(c)
			var drop := false
			if facade and CUT.encloses(box):
				drop = true                                   # the door's slats and dark box
			elif facade and mname.begins_with("decal_") and CUT.intersects(box):
				drop = true                                   # moss and streaks across the doorway
			elif facade and mname == "brick_mill" and box.size.z < 0.003 and box.size.x > 20.0 \
					and (absf(box.position.z - MillBuild.FACE_Z) < 0.01 or absf(box.position.z - MillBuild.BACK_Z) < 0.01):
				drop = true
				big.append([box.position.z, [idx[t], idx[t + 1], idx[t + 2]]])
			elif not facade and mname == "roof_tin" and box.size.z < 0.003 and absf(box.position.z - 137.0) < 0.01:
				drop = true                                   # the far shell's shed front, inside the wall
			if not drop:
				kept.append_array([idx[t], idx[t + 1], idx[t + 2]])
		var out := arrays.duplicate()
		out[Mesh.ARRAY_INDEX] = kept
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		if not big.is_empty():
			rebuilt += _rebuild_faces(mesh, arrays, big, mat, xf, inv)
	mi.mesh = mesh
	return rebuilt


## The front and back faces, each now four quads round the doorway, with every
## attribute interpolated from the face's own four corners.
func _rebuild_faces(mesh: ArrayMesh, arrays: Array, big: Array, mat: Material, xf: Transform3D, inv: Transform3D) -> int:
	var by_z := {}
	for entry in big:
		var key := snappedf(entry[0], 0.01)
		if not by_z.has(key):
			by_z[key] = {}
		for i in entry[1]:
			by_z[key][i] = true
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	var out_t := PackedFloat32Array()
	var out_c := PackedColorArray()
	var out_uv := PackedVector2Array()
	var out_uv2 := PackedVector2Array()
	var has := {}
	for a in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		has[a] = arrays[a] != null and arrays[a].size() > 0
	var faces := 0
	for z in by_z:
		var ids: Array = (by_z[z] as Dictionary).keys()
		# the face's extent in world x and y, and the vertex at each corner
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for i in ids:
			var w := xf * verts[i]
			lo = Vector2(minf(lo.x, w.x), minf(lo.y, w.y))
			hi = Vector2(maxf(hi.x, w.x), maxf(hi.y, w.y))
		var corner := {}
		for i in ids:
			var w := xf * verts[i]
			var key := Vector2i(0 if absf(w.x - lo.x) < 0.01 else 1, 0 if absf(w.y - lo.y) < 0.01 else 1)
			corner[key] = i
		if corner.size() < 4:
			push_warning("mill doorway: a facade face had %d corners, left as it was" % corner.size())
			continue
		var facing := -1.0 if absf(z - MillBuild.FACE_Z) < 0.05 else 1.0     # front looks -z, back +z
		var door := Rect2(MillBuild.DOOR.position.x, MillBuild.F, MillBuild.DOOR.size.x, MillBuild.DOOR.end.y - MillBuild.F)
		var rects := [Rect2(lo.x, lo.y, door.position.x - lo.x, hi.y - lo.y), Rect2(door.end.x, lo.y, hi.x - door.end.x, hi.y - lo.y),
			Rect2(door.position.x, door.end.y, door.size.x, hi.y - door.end.y), Rect2(door.position.x, lo.y, door.size.x, door.position.y - lo.y)]
		for r: Rect2 in rects:
			if r.size.x <= 0.001 or r.size.y <= 0.001:
				continue
			var pts := [Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)]
			if facing < 0.0:
				pts = [pts[1], pts[0], pts[3], pts[2]]       # counter-clockwise as seen from -z
			for k: int in [0, 2, 1, 0, 3, 2]:                       # clockwise triangles are Godot's front
				var p: Vector2 = pts[k]
				var u := (p.x - lo.x) / (hi.x - lo.x)
				var v := (p.y - lo.y) / (hi.y - lo.y)
				out_v.append(inv * Vector3(p.x, p.y, z))
				if has[Mesh.ARRAY_NORMAL]:
					out_n.append(_bilerp_v3(arrays[Mesh.ARRAY_NORMAL], corner, u, v).normalized())
				if has[Mesh.ARRAY_TANGENT]:
					var tg: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
					var i0: int = corner[Vector2i(0, 0)]
					out_t.append_array([tg[i0 * 4], tg[i0 * 4 + 1], tg[i0 * 4 + 2], tg[i0 * 4 + 3]])
				if has[Mesh.ARRAY_COLOR]:
					out_c.append(_bilerp_col(arrays[Mesh.ARRAY_COLOR], corner, u, v))
				if has[Mesh.ARRAY_TEX_UV]:
					out_uv.append(_bilerp_v2(arrays[Mesh.ARRAY_TEX_UV], corner, u, v))
				if has[Mesh.ARRAY_TEX_UV2]:
					out_uv2.append(_bilerp_v2(arrays[Mesh.ARRAY_TEX_UV2], corner, u, v))
		faces += 1
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = out_v
	if has[Mesh.ARRAY_NORMAL]:
		surface[Mesh.ARRAY_NORMAL] = out_n
	if has[Mesh.ARRAY_TANGENT]:
		surface[Mesh.ARRAY_TANGENT] = out_t
	if has[Mesh.ARRAY_COLOR]:
		surface[Mesh.ARRAY_COLOR] = out_c
	if has[Mesh.ARRAY_TEX_UV]:
		surface[Mesh.ARRAY_TEX_UV] = out_uv
	if has[Mesh.ARRAY_TEX_UV2]:
		surface[Mesh.ARRAY_TEX_UV2] = out_uv2
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	return faces


static func _bilerp_v2(arr: PackedVector2Array, c: Dictionary, u: float, v: float) -> Vector2:
	var b := arr[c[Vector2i(0, 0)]].lerp(arr[c[Vector2i(1, 0)]], u)
	var t := arr[c[Vector2i(0, 1)]].lerp(arr[c[Vector2i(1, 1)]], u)
	return b.lerp(t, v)


static func _bilerp_v3(arr: PackedVector3Array, c: Dictionary, u: float, v: float) -> Vector3:
	var b := arr[c[Vector2i(0, 0)]].lerp(arr[c[Vector2i(1, 0)]], u)
	var t := arr[c[Vector2i(0, 1)]].lerp(arr[c[Vector2i(1, 1)]], u)
	return b.lerp(t, v)


static func _bilerp_col(arr: PackedColorArray, c: Dictionary, u: float, v: float) -> Color:
	var b := arr[c[Vector2i(0, 0)]].lerp(arr[c[Vector2i(1, 0)]], u)
	var t := arr[c[Vector2i(0, 1)]].lerp(arr[c[Vector2i(1, 1)]], u)
	return b.lerp(t, v)


# --- Things the builder adds -------------------------------------------------------------

## A steel fire door on its hinge (the left end of `rect`), opening into the next room.
func add_door(parent: Node3D, rect: Rect2, z: float, label: String) -> void:
	var pivot := Node3D.new()
	pivot.name = "Door_" + label.replace(" ", "_")
	pivot.position = Vector3(rect.position.x, rect.position.y, z)
	parent.add_child(pivot)
	var k := MillKit.new()
	var w := rect.size.x - 0.04
	var h := rect.size.y - 0.03
	k.box("plate", Vector3(0.02, 0.0, -0.03), Vector3(w, h, 0.03), Color(0.42, 0.46, 0.42))
	k.box("iron", Vector3(w - 0.9, 0.95, -0.09), Vector3(w - 0.1, 1.0, -0.05), Color(0.7, 0.66, 0.6))
	k.box("iron", Vector3(w - 0.9, 0.95, 0.05), Vector3(w - 0.1, 1.0, 0.09), Color(0.7, 0.66, 0.6))
	k.box("painted", Vector3(0.3, h - 0.55, -0.035), Vector3(w - 0.3, h - 0.25, -0.03), Color(0.62, 0.12, 0.08))
	k.build(pivot, "leaf", true)
	for side: float in [-1.0, 1.0]:
		PhotoTextures.card(pivot, "steel_door.png", Vector3(w * 0.5 + 0.01, h * 0.5, side * 0.031), Basis(Vector3.UP, 0.0 if side > 0 else PI),
			Vector2(w - 0.02, h), 1, 0, false)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, h, 0.06)
	shape.shape = bs
	shape.position = Vector3(w / 2.0 + 0.02, h / 2.0, 0.0)
	body.add_child(shape)
	pivot.add_child(body)
	doors.append({"pivot": pivot, "closed": 0.0, "open_yaw": deg_to_rad(-100.0), "open": false,
		"centre": Vector3(rect.get_center().x, rect.position.y + 1.1, z), "label": label})


func toggle_door(door: Dictionary) -> void:
	door["open"] = not door["open"]
	var pivot: Node3D = door["pivot"]
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(pivot, "rotation:y", door["open_yaw"] if door["open"] else door["closed"], 1.6 if door["open"] else 1.0)
	play_at("creak_long" if door["open"] else "bang_b", door["centre"], -4.0 if door["open"] else -10.0)


## A sheet of cloth hanging from a beam at `top`, `length` long.
func add_sheet(parent: Node3D, top: Vector3, length: float, width: float, phase: float) -> void:
	if _sheet_mat == null:
		_sheet_mat = ShaderMaterial.new()
		_sheet_mat.shader = load("res://scripts/mill/cloth.gdshader")
		_sheet_mat.set_shader_parameter("cloth_tex", load(MillBuild.TEXDIR + "cloth_sheet.png"))
		_sheet_mat.set_shader_parameter("normal_tex", load("res://assets/town/textures/fabric_nor.png"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(width, length)
	plane.subdivide_width = 3
	plane.subdivide_depth = 14
	plane.orientation = PlaneMesh.FACE_Z
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = _sheet_mat
	mi.position = top + Vector3(0, -length / 2.0, 0)
	mi.rotation.y = randf_range(-0.3, 0.3)
	mi.set_instance_shader_parameter("phase", phase)
	parent.add_child(mi)
	sheets.append(mi)


## A dress form, with a little collision so the player bumps into it.
func add_form(parent: Node3D, xform: Transform3D, head: bool, seed: int) -> Node3D:
	var node := StaticBody3D.new()
	node.name = "Form%d" % seed
	node.transform = xform
	var mesh := MeshInstance3D.new()
	mesh.mesh = MillProps.dress_form(head, seed).to_mesh()
	node.add_child(mesh)
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.2
	cyl.height = 1.7
	shape.shape = cyl
	shape.position.y = 0.95
	node.add_child(shape)
	parent.add_child(node)
	forms.append(node)
	return node


## A shaft of light down through a hole in a roof, for Low quality.
func add_shaft(parent: Node3D, top: Vector3, size: Vector2, length: float) -> void:
	var dir := _light_dir()
	var beam := CylinderMesh.new()
	beam.top_radius = 0.5
	beam.bottom_radius = 0.5
	beam.height = 1.0
	beam.radial_segments = 16
	beam.rings = 1
	beam.cap_top = false
	beam.cap_bottom = false
	var mi := MeshInstance3D.new()
	mi.mesh = beam
	mi.material_override = _shaft_material(0.5)
	var y := -dir
	var x := Vector3.RIGHT
	var z := x.cross(y).normalized()
	x = y.cross(z).normalized()
	mi.transform = Transform3D(Basis(x * size.x, y * length, z * size.y), top + dir * length * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_shafts.append(mi)


## The light through one run of north glass, as a long slanting sheet (Low only).
func add_glass_shaft(parent: Node3D, glass_z: float, x0: float, x1: float) -> void:
	var dir := _light_dir()
	var length := (MillBuild.C_PEAK - MillBuild.F) / -dir.y
	var top := Vector3((x0 + x1) / 2.0, (MillBuild.C_WALL + MillBuild.C_PEAK) / 2.0, glass_z + 0.1)
	var y := -dir
	var x := Vector3.RIGHT
	var z := x.cross(y).normalized()
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = _shaft_material(0.16)
	var thick := (MillBuild.C_PEAK - MillBuild.C_WALL) * absf(dir.z)
	mi.transform = Transform3D(Basis(x * (x1 - x0 - 1.0), y * length, z * thick), top + dir * length * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_shafts.append(mi)


var _shaft_mat_cache := {}


func _shaft_material(strength: float) -> ShaderMaterial:
	if _shaft_mat_cache.has(strength):
		return _shaft_mat_cache[strength]
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/mill/shaft.gdshader")
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.width = 128
	noise.height = 128
	var fn := FastNoiseLite.new()
	fn.frequency = 0.05
	noise.noise = fn
	m.set_shader_parameter("noise_tex", noise)
	m.set_shader_parameter("strength", strength)
	_shaft_mat_cache[strength] = m
	return m


## Rain falling through the hole in the roof.
func add_rain(parent: Node3D, top: Vector3, extents: Vector3) -> void:
	_rain = GPUParticles3D.new()
	_rain.amount = 260
	_rain.lifetime = 1.4
	_rain.preprocess = 1.4
	_rain.position = top
	_rain.visibility_aabb = AABB(Vector3(-8, -16, -8), Vector3(16, 18, 16))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0.1, -1, 0.15)
	pm.spread = 3.0
	pm.initial_velocity_min = 9.0
	pm.initial_velocity_max = 11.0
	pm.gravity = Vector3(0, -2.0, 0)
	_rain.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.012, 0.45)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_color = Color(0.6, 0.68, 0.8, 0.22)
	quad.material = m
	_rain.draw_pass_1 = quad
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(_rain)


## A sound fixed in the mill: looping, or played now and then (`interval`
## seconds, give or take), or kept under `key` for scripted use.
func sound_at(sound: String, at: Vector3, db: float, loop: bool, parent: Node3D, interval := 0.0, key := "") -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = _stream(sound, loop)
	p.position = at
	p.volume_db = db
	p.bus = "Mill"
	p.unit_size = 4.0
	p.max_distance = 45.0
	p.attenuation_filter_cutoff_hz = 3500.0
	p.attenuation_filter_db = -18.0
	parent.add_child(p)
	if loop:
		p.autoplay = true
	if interval > 0.0:
		_oneshots.append([p, interval, randf_range(0.5, interval)])
	if key != "":
		sounds[key] = p
	return p


## A one-off sound at a place: it removes itself when done.
func play_at(sound: String, at: Vector3, db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = _stream(sound, false)
	p.position = at
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = "Mill"
	p.unit_size = 6.0
	p.max_distance = 70.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


## A sound with no place: in the player's head.
func play_flat(sound: String, db := 0.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = _stream(sound, false)
	p.volume_db = db
	p.bus = "Mill"
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p


func _stream(sound: String, loop: bool) -> AudioStream:
	var key := sound + ("_loop" if loop else "")
	if _streams.has(key):
		return _streams[key]
	var s := load(SOUNDS + sound + ".wav") as AudioStreamWAV
	if loop and s:
		s = s.duplicate() as AudioStreamWAV
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = s.get_length() * s.mix_rate
	_streams[key] = s
	return s


func set_lamp(lamp: Dictionary, on: bool) -> void:
	lamp["on"] = on
	(lamp["light"] as Light3D).visible = on
	var mat: StandardMaterial3D = lamp["mat"]
	mat.emission_energy_multiplier = lamp["emit"] if on else 0.0
	mat.albedo_color = Color(1.0, 0.85, 0.6) if on else Color(0.25, 0.24, 0.22)


# --- Lighting, particles, sound, UI ---------------------------------------------------------

## Where the moonlight inside travels: from the north sky, steeply down through
## the north-facing roof glass.
func _light_dir() -> Vector3:
	return Vector3(0.12, -1.0, 0.5).normalized()


func _make_lighting() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.008, 0.01, 0.014)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.13, 0.15, 0.2)
	_env.ambient_light_energy = 0.4
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.6
	_env.tonemap_white = 6.0
	_env.glow_enabled = true
	_env.glow_intensity = 0.6
	_env.glow_bloom = 0.08
	_env.ssao_enabled = true
	_env.ssao_radius = 1.4
	_env.ssao_intensity = 2.0
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 0.82
	_env.adjustment_contrast = 1.1
	_env.volumetric_fog_density = 0.028
	_env.volumetric_fog_albedo = Color(0.7, 0.68, 0.64)
	_env.volumetric_fog_emission = Color(0.004, 0.0045, 0.006)
	_env.volumetric_fog_anisotropy = 0.62
	_env.volumetric_fog_length = 64.0
	_env.volumetric_fog_detail_spread = 1.5
	_env.volumetric_fog_gi_inject = 0.4
	_env.fog_light_color = Color(0.045, 0.05, 0.06)
	_env.fog_density = 0.03
	_env.fog_sky_affect = 1.0
	_env.sdfgi_use_occlusion = true
	_env.sdfgi_cascades = 4
	_env.sdfgi_min_cell_size = 0.2
	_env.sdfgi_energy = 0.8
	_env.sdfgi_read_sky_light = false
	_moon = DirectionalLight3D.new()
	_moon.name = "MillMoon"
	_moon.light_color = Color(0.55, 0.66, 1.0)
	_moon.light_energy = 1.8
	_moon.light_volumetric_fog_energy = 3.2
	_moon.shadow_enabled = true
	_moon.shadow_bias = 0.05
	_moon.shadow_normal_bias = 1.0
	_moon.shadow_blur = 1.4
	_moon.directional_shadow_max_distance = 95.0
	_moon.light_angular_distance = 0.5
	_moon.light_bake_mode = Light3D.BAKE_DISABLED
	_moon.visible = false
	add_child(_moon)
	_moon.global_basis = Basis.looking_at(_light_dir(), Vector3.UP)


func _make_particles() -> void:
	# dust hanging in the air round the camera, drifting
	_dust = GPUParticles3D.new()
	_dust.amount = 220
	_dust.lifetime = 9.0
	_dust.preprocess = 9.0
	_dust.local_coords = false
	_dust.visibility_aabb = AABB(Vector3(-12, -8, -12), Vector3(24, 16, 24))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(7, 3, 7)
	pm.gravity = Vector3(0, -0.01, 0)
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.05
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.turbulence_noise_scale = 2.0
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0))
	fade.add_point(Vector2(0.2, 1))
	fade.add_point(Vector2(0.8, 1))
	fade.add_point(Vector2(1, 0))
	var ft := CurveTexture.new()
	ft.curve = fade
	pm.alpha_curve = ft
	_dust.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.012, 0.012)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.85, 0.82, 0.75, 0.5)
	m.roughness = 1.0
	quad.material = m
	_dust.draw_pass_1 = quad
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.emitting = false
	_dust.visible = false
	add_child(_dust)


func _make_bus() -> void:
	if AudioServer.get_bus_index("Mill") != -1:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, "Mill")
	AudioServer.set_bus_send(i, "Master")
	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.9
	reverb.damping = 0.35
	reverb.spread = 0.8
	reverb.wet = 0.28
	reverb.dry = 0.9
	reverb.predelay_msec = 40.0
	AudioServer.add_bus_effect(i, reverb)


func _make_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	_prompt = Label.new()
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_left = -300
	_prompt.offset_right = 300
	_prompt.offset_top = -120
	_prompt.offset_bottom = -90
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 20)
	_prompt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_prompt.add_theme_constant_override("shadow_offset_x", 2)
	_prompt.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(_prompt)
	_hint = Label.new()
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_hint.offset_left = -400
	_hint.offset_right = 400
	_hint.offset_top = 90
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.add_theme_color_override("font_color", Color(0.86, 0.82, 0.74))
	_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_hint.add_theme_constant_override("shadow_offset_x", 2)
	_hint.add_theme_constant_override("shadow_offset_y", 2)
	_hint.modulate.a = 0.0
	layer.add_child(_hint)
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(640, 0)
	_panel.offset_left = -320
	_panel.offset_right = 320
	_panel.offset_top = -230
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color(0.83, 0.79, 0.69, 0.97)
	paper.border_color = Color(0.45, 0.38, 0.3)
	paper.set_border_width_all(2)
	paper.set_content_margin_all(28)
	paper.shadow_color = Color(0, 0, 0, 0.6)
	paper.shadow_size = 16
	_panel.add_theme_stylebox_override("panel", paper)
	_panel.visible = false
	layer.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_panel.add_child(box)
	_panel_title = Label.new()
	_panel_title.add_theme_font_size_override("font_size", 24)
	_panel_title.add_theme_color_override("font_color", Color(0.22, 0.16, 0.12))
	box.add_child(_panel_title)
	_panel_text = Label.new()
	_panel_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_text.add_theme_font_size_override("font_size", 17)
	_panel_text.add_theme_color_override("font_color", Color(0.16, 0.13, 0.11))
	_panel_text.custom_minimum_size = Vector2(584, 0)
	box.add_child(_panel_text)
	var close := Label.new()
	close.text = "E  put it down"
	close.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	close.add_theme_font_size_override("font_size", 14)
	close.add_theme_color_override("font_color", Color(0.35, 0.3, 0.25))
	box.add_child(close)


func show_hint(text: String, seconds := 4.0) -> void:
	_hint.text = text
	_hint_time = seconds


# --- Every frame --------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _lock_exposure:
		_time += delta
	else:
		inside_since = 100.0
	if player == null:
		player = main.get("player") if main else null
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position
	var z := "out"
	if FOOTPRINT.has_point(Vector2(at.x, at.z)) and at.y < 17.0 and at.y > -6.0:
		z = "deep" if at.z > DEEP_Z else "a"
	if z != zone:
		_set_zone(z)
	# the inside's environment goes on whichever camera is drawing
	if cam != _cam_with_env:
		if _cam_with_env and is_instance_valid(_cam_with_env):
			_cam_with_env.environment = null
		_cam_with_env = cam
	cam.environment = _env if zone != "out" else null
	if main and "quality" in main and main.quality != _quality:
		_apply_quality(main.quality)
	if zone != "out":
		inside_since += delta
		_drone.volume_db = move_toward(_drone.volume_db, -8.0 if zone == "deep" else -16.0, delta * 20.0)
		_dust.global_position = cam.global_position
		# the eyes adjust: a step inside is dim, three seconds later you can see
		var adapt := smoothstep(0.0, 3.0, inside_since)
		_env.tonemap_exposure = _sky_exposure * lerpf(1.0, 1.25, adapt)
		_update_flickers()
		_sky_timer -= delta
		if _sky_timer <= 0.0:
			_sky_timer = 0.25
			_follow_sky()
		for s in swingers:
			s.rotation.x = sin(_time * 0.41) * 0.035
			s.rotation.z = sin(_time * 0.29 + 1.0) * 0.025
		for o in _oneshots:
			o[2] -= delta
			if o[2] <= 0.0:
				o[2] = o[1] * randf_range(0.6, 2.2)
				(o[0] as AudioStreamPlayer3D).pitch_scale = randf_range(0.85, 1.12)
				(o[0] as AudioStreamPlayer3D).play()
	else:
		_drone.volume_db = move_toward(_drone.volume_db, -60.0, delta * 30.0)
		if _drone.volume_db <= -59.0 and _drone.playing:
			_drone.stop()
	if _hint_time > 0.0:
		_hint_time -= delta
		_hint.modulate.a = clampf(_hint_time / 0.8, 0.0, 1.0)
	_update_prompt()


func _set_zone(z: String, force := false) -> void:
	var was := zone
	zone = z
	var inside := z != "out"
	var deep := z == "deep"
	if deep_root:
		deep_root.visible = inside
	_moon.visible = deep
	_dust.emitting = inside
	_dust.visible = inside
	if inside and not _drone.playing:
		_drone.play()
	if town:
		for n in ["backdrop_mill"]:
			var shell := town.get_node_or_null(n) as Node3D
			if shell:
				shell.visible = not inside
		town.visible = not deep
	var house := world.get_node_or_null("House") as Node3D
	if house:
		house.visible = not deep
	if main and main.get("moon"):
		(main.moon as DirectionalLight3D).visible = not deep
	var leaves := world.get_node_or_null("FallingLeaves") as Node3D
	if leaves:
		leaves.visible = not inside
		leaves.process_mode = Node.PROCESS_MODE_DISABLED if inside else Node.PROCESS_MODE_INHERIT
	if not inside:
		inside_since = 0.0
	if horror and not force:
		horror.zone_changed(was, z)


func _apply_quality(q: String) -> void:
	_quality = q
	var high := q == "high"
	var src: Environment = main.world_env.environment if main.get("world_env") else null
	_env.volumetric_fog_enabled = high
	_env.fog_enabled = not high
	_env.sdfgi_enabled = high and src != null and src.sdfgi_enabled
	_env.ssr_enabled = high
	_env.ssil_enabled = high
	_base_exposure = 1.8 if high else 1.7
	_sky_timer = 0.0
	for s in _shafts:
		s.visible = not high
	_moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if high else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_dust.amount = 220 if high else 90
	for f in flickers:
		var l := f["light"] as Light3D
		if l is OmniLight3D and f["kind"] in ["bulb", "lamp"]:
			l.shadow_enabled = high


var _base_exposure := 1.8
var _sky_exposure := 1.8           # what _follow_sky asks for; _process adds the eyes' adjustment
var window_lights: Array = []        # [OmniLight3D, night energy, day energy]: daylight through windows (MillWing)
var _sky_timer := 0.0


## The light through the roof follows the time of day outside: cold moonlight
## at night, grey daylight on an overcast day, warm low sun at dawn and dusk.
## The ambient, the glow of the roof glass and the exposure (with the World
## menu's brightness) follow too. Before, it was moonlight at any hour.
func _follow_sky() -> void:
	var presets := main.get_node_or_null("LightingPresets") if main else null
	if presets == null:
		_sky_exposure = _base_exposure
		return
	var p: LightingPreset = presets.call("preset")
	var day := clampf(p.sky_sun_disc * 1.4, 0.0, 1.0)
	var night_key := Color(0.55, 0.66, 1.0)
	_moon.light_color = night_key.lerp(p.key_color, day)
	_moon.light_energy = lerpf(1.8, clampf(p.key_energy * 2.0, 1.2, 3.4), day)
	_env.ambient_light_color = Color(0.13, 0.15, 0.2).lerp(p.ambient_color, day)
	_env.ambient_light_energy = lerpf(0.4, 0.62, day)
	_env.background_color = Color(0.008, 0.01, 0.014).lerp(p.sky_horizon_color * 0.35, day)
	_env.fog_light_color = Color(0.045, 0.05, 0.06).lerp(p.outdoor_distance_fog_color * 0.45, day)
	_sky_exposure = _base_exposure * lerpf(1.0, 0.85, day) * float(presets.get("brightness"))
	for w in window_lights:
		(w[0] as Light3D).light_energy = lerpf(w[1], w[2], day)
	var glass := MillKit.material("glass") as StandardMaterial3D
	glass.emission = Color(0.10, 0.13, 0.18).lerp(Color(0.55, 0.56, 0.54), day)
	glass.emission_energy_multiplier = lerpf(0.55, 1.1, day)
	var win := MillKit.material("window_day") as StandardMaterial3D
	win.emission = Color(0.12, 0.15, 0.22).lerp(Color(0.95, 0.95, 0.92), day)
	win.emission_energy_multiplier = lerpf(0.25, 3.0, day)
	(MillKit.material("curtain") as StandardMaterial3D).emission_energy_multiplier = lerpf(0.0, 0.55, day)


func _update_flickers() -> void:
	for f in flickers:
		var seed: float = f["seed"]
		var level := 1.0
		match f["kind"]:
			"tube":
				var slow := _noise.get_noise_2d(_time * 0.7, seed * 13.0)
				var fast := _noise.get_noise_2d(_time * 30.0, seed * 29.0)
				level = 1.0 - 0.1 * absf(fast)
				if slow > 0.1:
					level = 0.0 if fast > -0.2 else 0.9
				elif slow > 0.0:
					level *= 0.3 + 0.7 * absf(fast)
			"bulb":
				var slow := _noise.get_noise_2d(_time * 1.1, seed * 17.0)
				var fast := _noise.get_noise_2d(_time * 24.0, seed * 31.0)
				level = 1.0 - 0.15 * absf(fast)
				if slow > 0.25:
					level *= 0.2 + 0.8 * absf(fast)
			"lamp":
				level = 1.0 - 0.08 * absf(_noise.get_noise_2d(_time * 6.0, seed * 7.0))
			"pulse":
				level = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(_time * 1.7), 2.0)
		level *= f.get("scale", 1.0)
		(f["light"] as Light3D).light_energy = f["base"] * level
		if f["mat"]:
			(f["mat"] as StandardMaterial3D).emission_energy_multiplier = f["emit"] * level


# --- Interaction ------------------------------------------------------------------------

func _nearest() -> Dictionary:
	if player == null or zone == "out" and player.global_position.z < 133.0:
		return {}
	var chest := player.global_position + Vector3(0, 1.2, 0)
	var best := {}
	var best_d := 1.9
	for d in doors:
		var dist := chest.distance_to(d["centre"])
		if dist < best_d:
			best_d = dist
			best = {"kind": "door", "item": d}
	for n in notes:
		var dist := chest.distance_to(n["pos"])
		if dist < best_d:
			best_d = dist
			best = {"kind": "note", "item": n}
	if radio_pos != Vector3.ZERO and chest.distance_to(radio_pos) < minf(best_d, 1.6):
		best = {"kind": "radio", "item": {}}
	return best


func _update_prompt() -> void:
	if _reading:
		_prompt.text = ""
		return
	if player == null or not player.is_physics_processing():
		_prompt.text = ""
		return
	var n := _nearest()
	match n.get("kind", ""):
		"door":
			_prompt.text = "E  %s %s" % ["Close" if n["item"]["open"] else "Open", (n["item"]["label"] as String).to_lower()]
		"note":
			_prompt.text = "E  Read: %s" % n["item"]["title"]
		"radio":
			_prompt.text = "E  Turn the radio %s" % ("off" if _radio_on else "on")
		_:
			_prompt.text = ""


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if _reading:
		close_note()
		get_viewport().set_input_as_handled()
		return
	if player == null or not player.is_physics_processing():
		return
	var n := _nearest()
	match n.get("kind", ""):
		"door":
			toggle_door(n["item"])
		"note":
			open_note(n["item"])
		"radio":
			_radio_on = not _radio_on
			var r: AudioStreamPlayer3D = sounds.get("radio")
			if r:
				if _radio_on:
					r.play()
				else:
					r.stop()
			play_at("pop", radio_pos, -18.0, 2.0)
		_:
			return
	get_viewport().set_input_as_handled()


func open_note(n: Dictionary) -> void:
	_reading = true
	_panel_title.text = n["title"]
	_panel_text.text = n["text"]
	_panel.visible = true
	if player:
		player.set_physics_process(false)
		player.set_process_unhandled_input(false)
	play_flat("chain", -30.0)
	if horror:
		horror.note_read(n["title"])


func close_note() -> void:
	_reading = false
	_panel.visible = false
	play_flat("chain", -34.0)
	if player:
		player.set_physics_process(true)
		player.set_process_unhandled_input(true)


# --- Checks ------------------------------------------------------------------------------

func _walk(yaw: float, seconds: float, stop: Callable = Callable()) -> void:
	player.face(yaw)
	Input.action_press("move_forward")
	for i in int(seconds * 60.0):
		await get_tree().physics_frame
		if stop.is_valid() and stop.call():
			break
	Input.action_release("move_forward")
	for i in 10:
		await get_tree().physics_frame


func _print_blocker() -> void:
	Input.action_press("move_forward")
	for i in 5:
		await get_tree().physics_frame
	for c in player.get_slide_collision_count():
		var hit := player.get_slide_collision(c)
		var body := hit.get_collider() as Node
		print("TEST   blocked by %s (child of %s) at %s, normal %s" % [body.name, body.get_parent().name, hit.get_position(), hit.get_normal()])
	Input.action_release("move_forward")


func _place(at: Vector3) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	for i in 6:
		await get_tree().physics_frame


## `-- --world=town --mill-selftest`: from the yard up the dock steps, under the
## shutter, through the fire door and the spinning hall into the weaving shed,
## and back out. Prints TEST lines and quits; needs no rendering.
func _self_test() -> void:
	for i in 10:
		await get_tree().physics_frame
	player = main.get("player")
	var ok := true
	await _place(Vector3(3.0, MillBuild.Y_YARD + 0.05, 130.5))
	await _walk(PI, 9.0, func() -> bool: return player.global_position.z > 140.0)
	var p := player.global_position
	var good := p.z > 139.5 and absf(p.y - MillBuild.F) < 0.15
	ok = ok and good
	print("TEST mill: yard -> up the dock steps -> under the shutter: z=%.2f y=%.2f (want z > 139.5, y %.2f), zone %s: %s" % [
		p.z, p.y, MillBuild.F, zone, "PASS" if good else "FAIL"])
	if not good:
		await _print_blocker()
	await _place(Vector3(9.3, MillBuild.F + 0.05, 141.6))
	var blocked_z := 0.0
	await _walk(PI, 1.5)
	blocked_z = player.global_position.z
	var door: Dictionary = doors[0]
	toggle_door(door)
	for i in 120:
		await get_tree().physics_frame
	await _walk(PI, 5.0, func() -> bool: return player.global_position.z > 146.0)
	p = player.global_position
	good = blocked_z < 142.75 and p.z > 145.0
	ok = ok and good
	print("TEST mill: fire door shut held the player at z=%.2f (want < 142.75); opened, walked into the spinning hall to z=%.2f: %s" % [
		blocked_z, p.z, "PASS" if good else "FAIL"])
	await _walk(PI, 9.0, func() -> bool: return player.global_position.z > 155.0)
	await _place(Vector3(4.5, MillBuild.F + 0.05, 154.5))
	await _walk(PI, 8.0, func() -> bool: return player.global_position.z > 162.0)
	p = player.global_position
	good = p.z > 160.0 and zone == "deep" and not town.visible and _moon.visible
	ok = ok and good
	print("TEST mill: through the arch into the weaving shed z=%.2f, zone %s, town hidden %s, inside moon %s: %s" % [
		p.z, zone, not town.visible, _moon.visible, "PASS" if good else "FAIL"])
	await _walk(PI, 20.0, func() -> bool: return player.global_position.z > 176.0)
	p = player.global_position
	print("TEST mill: down the main aisle to z=%.2f (the dress forms stand at 178.6)" % p.z)
	# read the foreman's log
	var log_note: Dictionary = {}
	for n in notes:
		if String(n["title"]).begins_with("Foreman"):
			log_note = n
	await _place(Vector3(33.8, MillBuild.F + 0.05, 178.4))
	var near := _nearest()
	good = near.get("kind", "") == "note" and near["item"] == log_note
	open_note(log_note)
	var held := not player.is_physics_processing()
	close_note()
	ok = ok and good and held
	print("TEST mill: at the desk the prompt offers the foreman's log %s, reading holds the player %s: %s" % [
		good, held, "PASS" if good and held else "FAIL"])
	# back out to the street side
	await _place(Vector3(3.0, MillBuild.F + 0.05, 140.5))
	await _walk(0.0, 8.0, func() -> bool: return player.global_position.z < 133.0)
	for i in 4:
		await get_tree().process_frame
	p = player.global_position
	good = p.z < 133.5 and zone == "out" and town.visible and absf(p.y - MillBuild.Y_YARD) < 0.2
	ok = ok and good
	print("TEST mill: back out down the steps to z=%.2f y=%.2f, zone %s, town shown %s: %s" % [
		p.z, p.y, zone, town.visible, "PASS" if good else "FAIL"])
	print("TEST mill-selftest passed: ", ok)
	get_tree().quit()


## Walks towards a point (x and z), turning to it as it goes; true once there.
func _walk_to(target: Vector3, seconds: float) -> bool:
	Input.action_press("move_forward")
	var arrived := false
	for i in int(seconds * 60.0):
		var d := target - player.global_position
		d.y = 0.0
		if d.length() < 0.35:
			arrived = true
			break
		player.face(atan2(-d.x, -d.z))
		await get_tree().physics_frame
	Input.action_release("move_forward")
	for i in 8:
		await get_tree().physics_frame
	return arrived


## `-- --world=town --wing-selftest`: from the spinning hall through the door
## into the east wing, along the corridor and up the stairs into the training
## room; then back down and out through the vestibule into the weaving shed.
func _wing_test() -> void:
	for i in 30:
		await get_tree().physics_frame
	player = main.get("player")
	var ok := true
	await _place(Vector3(15.0, MillBuild.F + 0.1, 151.9))
	var route := [["the door from the spinning hall", Vector3(21.0, 0, 151.9)], ["the stairwell door", Vector3(33.9, 0, 151.9)],
		["the foot of the stairs", Vector3(34.1, 0, 156.2)], ["onto the bottom step", Vector3(36.2, 0, 156.2)],
		["the top of the stairs", Vector3(36.2, 0, 148.4)], ["the upper corridor", Vector3(31.2, 0, 147.4)],
		["the training room door", Vector3(31.2, 0, 145.6)], ["the training room", Vector3(31.0, 0, 140.2)]]
	for leg: Array in route:
		var got: bool = await _walk_to(leg[1], 20.0)
		var p := player.global_position
		print("TEST wing: to %s %s (at %.1f, %.2f, %.1f)" % [leg[0], "PASS" if got else "FAIL", p.x, p.y, p.z])
		if not got:
			ok = false
			await _print_blocker()
			break
	var up := player.global_position.y
	var upstairs := absf(up - MillWing.U) < 0.25
	print("TEST wing: upstairs at y=%.2f (upper floor %.2f): %s" % [up, MillWing.U, "PASS" if upstairs else "FAIL"])
	ok = ok and upstairs
	# down again, and out the other way
	await _place(Vector3(23.0, MillBuild.F + 0.1, 151.9))
	for leg: Array in [["the vestibule", Vector3(22.8, 0, 155.6)], ["the weaving shed", Vector3(22.8, 0, 159.0)]]:
		var got: bool = await _walk_to(leg[1], 15.0)
		var p := player.global_position
		print("TEST wing: to %s %s (at %.1f, %.2f, %.1f)" % [leg[0], "PASS" if got else "FAIL", p.x, p.y, p.z])
		if not got:
			ok = false
			await _print_blocker()
			break
	# the dressed rooms: up to the reception desk from the hall, and into the
	# ward round its nearest bed and privacy curtain (MillWing)
	for trip: Array in [[Vector3(27.2, MillBuild.F + 0.1, 146.6), [["the reception desk", Vector3(30.3, 0, 143.1)]]],
			[Vector3(27.7, MillBuild.F + 0.1, 152.2), [["the ward door", Vector3(27.7, 0, 153.9)],
				["beside the nearest bed", Vector3(28.36, 0, 155.2)], ["the head of that bed", Vector3(28.4, 0, 155.5)],
				["back to the ward door", Vector3(27.7, 0, 153.9)]]]]:
		await _place(trip[0])
		for leg: Array in trip[1]:
			var got: bool = await _walk_to(leg[1], 12.0)
			var p := player.global_position
			print("TEST wing: to %s %s (at %.1f, %.2f, %.1f)" % [leg[0], "PASS" if got else "FAIL", p.x, p.y, p.z])
			if not got:
				ok = false
				await _print_blocker()
				break
	print("TEST wing-selftest passed: %s" % ok)
	get_tree().quit()


## `-- --world=town --mill-shots`: screenshots of the inside, and quit.
func _shots() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "res://screenshots/mill"
	var frames := 40
	var only: PackedStringArray = []
	for arg in args:
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
		elif arg.begins_with("--frames="):
			frames = int(arg.get_slice("=", 1))
		elif arg.begins_with("--views="):
			only = arg.get_slice("=", 1).split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	for n in ["_hud", "_prompt"]:
		var item = main.get(n)
		if item:
			item.visible = false
	_prompt.visible = false
	player = main.get("player")
	if player:
		player.visible = false
	_lock_exposure = "--lock-exposure" in args
	if "--lit" in args:
		for l in aisle_lamps:
			set_lamp(l, true)
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.05
	add_child(cam)
	cam.make_current()
	if "--flashlight" in args and player and player.get("flashlight"):
		var torch := (player.flashlight as SpotLight3D).duplicate() as SpotLight3D
		torch.visible = true
		cam.add_child(torch)
	for view in VIEWS:
		if not only.is_empty() and not view in only:
			continue
		cam.global_position = VIEWS[view][0]
		cam.look_at(VIEWS[view][1], Vector3.UP)
		for i in frames:
			await get_tree().process_frame
		if "--stats" in args:
			# frame cost at this view: wall time over 30 frames, and what the
			# renderer drew in the last one (comparable between builds even on
			# a software renderer, where the milliseconds are not)
			var t0 := Time.get_ticks_usec()
			for i in 30:
				await RenderingServer.frame_post_draw
			var ms := (Time.get_ticks_usec() - t0) / 30000.0
			print("STATS %s: %.1f ms/frame, %d draw calls, %d objects, %d primitives" % [view, ms,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		await RenderingServer.frame_post_draw
		var path := "%s/%s_%s.png" % [out, view, main.quality]
		get_viewport().get_texture().get_image().save_png(path)
		print("SHOT ", path)
	get_tree().quit()
