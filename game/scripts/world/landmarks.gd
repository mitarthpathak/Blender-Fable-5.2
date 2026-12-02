class_name Landmarks
extends RefCounted
## Things standing on the far hills, above the dead wood, so the land round
## the town reads as a valley in a real county (WorldSurround calls build()):
##
## - a guyed radio mast on the north-west hill, 70 m of lattice, its red
##   warning lights blinking slowly;
## - the county water tower on the hill south-east of the town, its tank
##   rusted and streaked;
## - a line of power pylons marching along the east hills, the wires sagging
##   between them.
##
## All of it stands on WorldSurround's terrain and is drawn at any distance;
## the haze and fog take it as they take the hills.

const MAST_AT := Vector2(-150.0, 205.0)
const TOWER_AT := Vector2(115.0, -95.0)
const PYLONS := [Vector2(150.0, -250.0), Vector2(160.0, -165.0), Vector2(166.0, -80.0), Vector2(168.0, 5.0),
	Vector2(165.0, 90.0), Vector2(158.0, 175.0), Vector2(148.0, 260.0), Vector2(136.0, 345.0), Vector2(122.0, 430.0)]

var s: WorldSurround
var rng := RandomNumberGenerator.new()
var _steel := SurfaceTool.new()      # lattice and wires
var _lights: Array[Vector3] = []
var stats := {}


func _init(surround: WorldSurround) -> void:
	s = surround
	rng.seed = 7311


func build() -> Dictionary:
	var t0 := Time.get_ticks_msec()
	_steel.begin(Mesh.PRIMITIVE_TRIANGLES)
	_mast()
	var tank := _water_tower()
	_pylons()
	_steel.generate_normals()
	var mesh := _steel.commit()
	var iron := MillKit.material("iron")
	mesh.surface_set_material(0, iron)
	_add(mesh, "landmark_steel")
	_add(tank, "landmark_water_tower")
	_add(_light_mesh(), "landmark_lights").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x, s.terrain_y(p.x, p.y), p.y)


func _add(mesh: Mesh, nm: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = nm
	node.mesh = mesh
	s.add_child(node)
	return node


# --- The radio mast ---------------------------------------------------------------

func _mast() -> void:
	var base := _ground(MAST_AT)
	var height := 70.0
	var side := 2.2
	var legs: Array[Vector3] = []
	for k in 3:
		var a := k * TAU / 3.0
		legs.append(Vector3(cos(a), 0, sin(a)) * side * 0.577)
	_lattice(base, legs, legs, height, 2.5, 0.2, 0.09)
	# guy wires from three heights out to anchors 45 m away
	for level: float in [0.3, 0.6, 0.92]:
		for k in 3:
			var a := k * TAU / 3.0 + 0.5
			var anchor := _ground(MAST_AT + Vector2(cos(a), sin(a)) * 45.0)
			var at := base + Vector3(0, height * level, 0) + legs[k]
			_wire(at, anchor, 1.2, 0.04)
	# the aerials up top, and the warning lights
	WorldSurround.tube(_steel, [base + Vector3(0, height, 0), base + Vector3(0, height + 8.0, 0)], [0.12, 0.05], 6)
	for level: float in [0.33, 0.66, 1.0]:
		_lights.append(base + Vector3(0, height * level + 0.4, 0) + legs[0] * 1.1)
		_lights.append(base + Vector3(0, height * level + 0.4, 0) + legs[2] * 1.1)
	_lights.append(base + Vector3(0, height + 8.2, 0))
	stats["mast"] = base


## A lattice from `bottom` legs to `top` legs (offsets from base), `height`
## tall, braced in zigzags every `bay` metres.
func _lattice(base: Vector3, bottom: Array, top: Array, height: float, bay: float, leg_r: float, brace_r: float) -> void:
	var n := maxi(int(height / bay), 1)
	var at := func(k: int, t: float) -> Vector3:
		return base + (bottom[k] as Vector3).lerp(top[k], t) + Vector3(0, height * t, 0)
	for k in bottom.size():
		WorldSurround.tube(_steel, [at.call(k, 0.0), at.call(k, 1.0)], [leg_r, leg_r * 0.8], 4)
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		for k in bottom.size():
			var j := (k + 1) % bottom.size()
			var a: Vector3 = at.call(k, t0)
			var b: Vector3 = at.call(j, t1) if i % 2 == 0 else at.call(j, t0)
			var c: Vector3 = at.call(k, t1) if i % 2 == 0 else at.call(k, t1)
			WorldSurround.tube(_steel, [a, b], [brace_r, brace_r], 3)
			WorldSurround.tube(_steel, [at.call(k, t1), at.call(j, t1)], [brace_r, brace_r], 3)
			if i % 2 == 1:
				WorldSurround.tube(_steel, [at.call(j, t0), c], [brace_r, brace_r], 3)


## A wire from a to b, sagging `sag` metres in the middle.
func _wire(a: Vector3, b: Vector3, sag: float, r: float) -> void:
	var pts: Array[Vector3] = []
	var radii: Array = []
	for i in 9:
		var t := i / 8.0
		pts.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
		radii.append(r)
	WorldSurround.tube(_steel, pts, radii, 3)


func _light_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sphere := SphereMesh.new()
	sphere.radius = 0.7
	sphere.height = 1.4
	sphere.radial_segments = 8
	sphere.rings = 4
	for p in _lights:
		st.append_from(sphere, 0, Transform3D(Basis(), p))
	var mesh := st.commit()
	var sh := Shader.new()
	# aviation red, a slow blink: on a second, off a second, the mast's
	# lights out of step with each other by height
	sh.code = """shader_type spatial;
render_mode unshaded, fog_disabled;
void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float on = step(0.5, fract(TIME * 0.5 + w.y * 0.004));
	ALBEDO = vec3(1.0, 0.08, 0.04) * mix(0.15, 4.0, on);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	mesh.surface_set_material(0, m)
	stats["lights"] = _lights.size()
	return mesh


# --- The water tower --------------------------------------------------------------

func _water_tower() -> Mesh:
	var base := _ground(TOWER_AT)
	var leg_h := 22.0
	var spread := 4.2
	var bottom: Array = []
	var top: Array = []
	for k in 4:
		var a := k * TAU / 4.0 + PI / 4.0
		bottom.append(Vector3(cos(a), 0, sin(a)) * spread)
		top.append(Vector3(cos(a), 0, sin(a)) * spread * 0.62)
	_lattice(base, bottom, top, leg_h, 5.5, 0.35, 0.14)
	# a ladder up one leg, a catwalk ring under the tank
	var ring: Array[Vector3] = []
	for i in 21:
		var a := i * TAU / 20.0
		ring.append(base + Vector3(cos(a) * 4.6, leg_h + 0.2, sin(a) * 4.6))
	var radii: Array = []
	for i in ring.size():
		radii.append(0.06)
	WorldSurround.tube(_steel, ring, radii, 4)
	var kit := MillKit.new()
	var tank := base + Vector3(0, leg_h, 0)
	kit.lathe("painted", tank, [Vector2(0, -1.4), Vector2(2.5, -1.0), Vector2(4.4, 0.4), Vector2(4.5, 1.0),
		Vector2(4.5, 6.0), Vector2(4.3, 6.3), Vector2(2.2, 7.6), Vector2(0.4, 8.3), Vector2(0, 8.5)], 24, Color(0.62, 0.6, 0.55))
	# the outlet pipe down the middle
	kit.lathe("iron", base, [Vector2(0.35, 0), Vector2(0.35, leg_h - 0.8), Vector2(0, leg_h - 0.8)], 10, Color(0.7, 0.6, 0.5))
	stats["water_tower"] = base
	return kit.to_mesh()


# --- The pylons -----------------------------------------------------------------

func _pylons() -> void:
	var arms_prev: Array = []
	var n := 0
	for p: Vector2 in PYLONS:
		var base := _ground(p)
		var h := 30.0
		var bottom: Array = []
		var top: Array = []
		for k in 4:
			var a := k * TAU / 4.0 + PI / 4.0
			bottom.append(Vector3(cos(a), 0, sin(a)) * 3.2)
			top.append(Vector3(cos(a), 0, sin(a)) * 0.7)
		_lattice(base, bottom, top, h, 3.0, 0.22, 0.1)
		# the line runs north-south: arms reach out east and west
		var arms: Array = []
		for level: float in [0.62, 0.8]:
			var y := base.y + h * level
			var reach := 5.5 if level < 0.7 else 4.2
			WorldSurround.tube(_steel, [Vector3(p.x - reach, y, p.y), Vector3(p.x + reach, y, p.y)], [0.25, 0.25], 4)
			WorldSurround.tube(_steel, [Vector3(p.x - reach, y, p.y), Vector3(p.x - 0.8, y + 2.2, p.y)], [0.05, 0.05], 3)
			WorldSurround.tube(_steel, [Vector3(p.x + reach, y, p.y), Vector3(p.x + 0.8, y + 2.2, p.y)], [0.05, 0.05], 3)
			for side: float in [-1.0, 1.0]:
				var tip := Vector3(p.x + side * (reach - 0.3), y, p.y)
				var hang := tip - Vector3(0, 2.0, 0)       # the insulator string
				WorldSurround.tube(_steel, [tip, hang], [0.09, 0.09], 5)
				arms.append(hang)
		# the earth wire on the peak
		arms.append(base + Vector3(0, h + 0.3, 0))
		if not arms_prev.is_empty():
			for i in arms.size():
				_wire(arms_prev[i], arms[i], 4.5, 0.06)
		arms_prev = arms
		n += 1
	stats["pylons"] = n
