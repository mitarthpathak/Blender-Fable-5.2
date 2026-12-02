class_name SmallProps
extends RefCounted
## Small things left lying about: mugs, plates, bottles, tins, books, papers,
## shoes, clothes, tools, medicine, rubbish. Each is a few boxes and turned
## shapes added to a MillKit under the "sp_*" keys; finish() builds the kit and
## gives those keys their own materials (vertex colour tints each object).
##
## Every function takes the point the object stands on (its base centre) and
## a turn about the vertical axis. Sizes are real sizes in metres.
##
## Used by the house, the town, the road, the mill halls and the mill rooms
## (HouseDetail, TownDetail, RoadDetail, MillHallDetail, MillRoomClutter).

const GEN := "res://assets/town/textures/gen/"
const TEX := "res://assets/town/textures/"

static var _mats := {}


## Build `k` under `parent` and dress its sp_* surfaces. Returns the nodes.
## `fade`: past this many metres the small things are not drawn.
static func finish(k: MillKit, parent: Node3D, label: String, shadows := true, fade := 40.0) -> Array[MeshInstance3D]:
	var out := k.build(parent, label, shadows)
	for mi in out:
		var key := String(mi.name).trim_prefix(label + "_")
		if key.begins_with("sp_"):
			mi.material_override = material(key)
			# small things: no shadows from the glass, none at all past a few metres
			if key == "sp_glass":
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = fade
	return out


# --- Putting things down ---------------------------------------------------------------

## The faces of every visible MeshInstance3D under `root`, in world space, for
## drop(). Nodes whose names begin with one of `skip` are left out.
static func surfaces(root: Node3D, skip: Array = []) -> TriangleMesh:
	var faces := PackedVector3Array()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var nm := String(mi.name)
		var left_out := false
		for s: String in skip:
			if nm.begins_with(s):
				left_out = true
				break
		if left_out:
			continue
		var f := mi.mesh.get_faces()
		var x := mi.global_transform
		for i in f.size():
			f[i] = x * f[i]
		faces.append_array(f)
	var tm := TriangleMesh.new()
	tm.create_from_faces(faces)
	return tm


## Where something set down at (x, z) comes to rest on a surface about `y`
## high: the first face met coming down from a little above y, if it is within
## `tol` of y and level. Otherwise a few nearby spots are tried (within
## `wander` m), so things go beside what is already there rather than on it.
## Vector3.INF when there is no room.
static func put(tm: TriangleMesh, x: float, z: float, y: float, tol := 0.06, wander := 0.12, seed := 0) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3(x, y, z)) + seed
	for attempt in 9:
		var dx := 0.0 if attempt == 0 else rng.randf_range(-wander, wander)
		var dz := 0.0 if attempt == 0 else rng.randf_range(-wander, wander)
		var from := Vector3(x + dx, y + 0.35, z + dz)
		var hit := tm.intersect_segment(from, from + Vector3(0, -0.35 - tol - 0.05, 0))
		if hit.is_empty():
			continue
		var at: Vector3 = hit["position"]
		if absf(at.y - y) <= tol and absf((hit["normal"] as Vector3).y) > 0.8:
			return at
	return Vector3.INF


static func material(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.resource_name = key
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	match key:
		"sp_ceramic":       # glazed china: shiny
			m.roughness = 0.18
			m.metallic_specular = 0.6
		"sp_glass":         # bottles, jars, tumblers
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(1, 1, 1, 0.45)
			m.roughness = 0.08
			m.metallic_specular = 0.8
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"sp_metal":         # tins, cutlery, tools
			m.metallic = 0.8
			m.roughness = 0.38
		"sp_rust":
			m.albedo_texture = load(GEN + "car_rust.png")
			m.roughness = 0.85
			m.metallic = 0.3
		"sp_paper":
			m.roughness = 0.92
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"sp_cloth":
			m.albedo_texture = load(GEN + "woven_cloth.png")
			m.uv1_scale = Vector3(3, 3, 3)
			m.roughness = 1.0
		"sp_wood":
			m.albedo_texture = load(GEN + "wood_varnished.png")
			m.roughness = 0.55
		"sp_rawwood":
			m.albedo_texture = load(GEN + "porch_boards.png")
			m.roughness = 0.9
		"sp_plastic":
			m.roughness = 0.45
			m.metallic_specular = 0.4
		"sp_rubber":
			m.roughness = 0.95
			m.metallic_specular = 0.2
		"sp_cardboard":
			m.albedo_texture = load(GEN + "cardboard_boxes_atlas.png")
			m.uv1_scale = Vector3(0.5, 0.5, 0.5)
			m.roughness = 0.95
		"sp_leather":
			m.roughness = 0.6
			m.metallic_specular = 0.35
		"sp_wax":
			m.roughness = 0.5
			m.subsurf_scatter_enabled = false
		"sp_brick":
			m.albedo_texture = load(GEN + "house_brick_red.png")
			m.roughness = 0.95
		_:
			m.roughness = 0.7
	_mats[key] = m
	return m


static func _b(yaw: float) -> Basis:
	return Basis(Vector3.UP, yaw)


## A box of `size` standing on p, turned by yaw.
static func block(k: MillKit, key: String, p: Vector3, yaw: float, size: Vector3, color := Color.WHITE) -> void:
	k.obox(key, Transform3D(_b(yaw), p + Vector3(0, size.y * 0.5, 0)), size, color)


# --- Kitchen and table things ------------------------------------------------------

static func mug(k: MillKit, p: Vector3, yaw: float, color := Color(0.85, 0.82, 0.76)) -> void:
	k.lathe("sp_ceramic", p, [Vector2(0, 0), Vector2(0.036, 0.0), Vector2(0.04, 0.005), Vector2(0.041, 0.095),
		Vector2(0.036, 0.095), Vector2(0.034, 0.012), Vector2(0, 0.012)], 12, color)
	k.lathe("sp_ceramic", p + Vector3(0, 0.08, 0), [Vector2(0.034, 0.0), Vector2(0, 0.0)], 10, color.darkened(0.6))  # the coffee ring inside
	var h := _b(yaw) * Vector3(1, 0, 0)
	k.obox("sp_ceramic", Transform3D(_b(yaw), p + h * 0.05 + Vector3(0, 0.07, 0)), Vector3(0.012, 0.012, 0.012), color)
	k.obox("sp_ceramic", Transform3D(_b(yaw), p + h * 0.058 + Vector3(0, 0.05, 0)), Vector3(0.01, 0.045, 0.012), color)
	k.obox("sp_ceramic", Transform3D(_b(yaw), p + h * 0.05 + Vector3(0, 0.028, 0)), Vector3(0.012, 0.012, 0.012), color)


static func plate(k: MillKit, p: Vector3, color := Color(0.92, 0.9, 0.86), r := 0.12) -> void:
	k.lathe("sp_ceramic", p, [Vector2(0, 0.002), Vector2(r * 0.6, 0.0), Vector2(r * 0.65, 0.004), Vector2(r * 0.95, 0.016),
		Vector2(r, 0.02), Vector2(r * 0.93, 0.02), Vector2(r * 0.6, 0.009), Vector2(0, 0.009)], 16, color)


static func bowl(k: MillKit, p: Vector3, color := Color(0.9, 0.88, 0.82), r := 0.075) -> void:
	k.lathe("sp_ceramic", p, [Vector2(0, 0), Vector2(r * 0.5, 0), Vector2(r * 0.85, r * 0.35), Vector2(r, r * 0.7),
		Vector2(r * 0.92, r * 0.7), Vector2(r * 0.45, r * 0.12), Vector2(0, r * 0.12)], 14, color)


static func bottle(k: MillKit, p: Vector3, color := Color(0.25, 0.4, 0.22), h := 0.28, label := Color(0.85, 0.8, 0.66)) -> void:
	var r := h * 0.13
	k.lathe("sp_glass", p, [Vector2(0, 0), Vector2(r, 0), Vector2(r, h * 0.6), Vector2(r * 0.4, h * 0.78),
		Vector2(r * 0.3, h * 0.97), Vector2(r * 0.34, h), Vector2(0, h)], 10, color)
	k.cylinder("sp_paper", p + Vector3(0, h * 0.22, 0), Vector3(0, h * 0.24, 0), r * 1.03, 10, label, false)


static func jar(k: MillKit, p: Vector3, fill := Color(0.55, 0.3, 0.15), h := 0.13) -> void:
	var r := h * 0.36
	k.cylinder("sp_glass", p, Vector3(0, h, 0), r, 12, Color(0.9, 0.92, 0.9))
	k.cylinder("sp_plastic", p + Vector3(0, 0.004, 0), Vector3(0, h * 0.6, 0), r * 0.92, 10, fill)
	k.cylinder("sp_metal", p + Vector3(0, h, 0), Vector3(0, 0.014, 0), r * 1.04, 12, Color(0.7, 0.62, 0.3))


static func tin(k: MillKit, p: Vector3, label := Color(0.7, 0.15, 0.1), h := 0.11, lying := false, yaw := 0.0) -> void:
	var r := 0.037
	if lying:
		var ax := _b(yaw) * Vector3(h, 0, 0)
		k.cylinder("sp_metal", p + Vector3(0, r, 0) - ax * 0.5, ax, r, 12, Color(0.72, 0.72, 0.7))
		k.cylinder("sp_paper", p + Vector3(0, r, 0) - ax * 0.4, ax * 0.8, r * 1.02, 12, label, false)
		return
	k.cylinder("sp_metal", p, Vector3(0, h, 0), r, 12, Color(0.72, 0.72, 0.7))
	k.cylinder("sp_paper", p + Vector3(0, h * 0.1, 0), Vector3(0, h * 0.8, 0), r * 1.02, 12, label, false)


## A drinks can, crushed flat if `crushed`.
static func can(k: MillKit, p: Vector3, yaw: float, color := Color(0.7, 0.1, 0.1), crushed := false) -> void:
	if crushed:
		k.obox("sp_metal", Transform3D(_b(yaw) * Basis(Vector3.FORWARD, 0.2), p + Vector3(0, 0.018, 0)), Vector3(0.1, 0.03, 0.075), color)
		return
	k.cylinder("sp_metal", p, Vector3(0, 0.12, 0), 0.033, 10, color)


static func glass_tumbler(k: MillKit, p: Vector3, fill := -1.0) -> void:
	k.cylinder("sp_glass", p, Vector3(0, 0.1, 0), 0.032, 12, Color(0.92, 0.95, 0.95), true, 0.036)
	if fill > 0.0:
		k.cylinder("sp_glass", p + Vector3(0, 0.004, 0), Vector3(0, 0.1 * fill, 0), 0.029, 10, Color(0.7, 0.55, 0.3))


static func cutlery(k: MillKit, p: Vector3, yaw: float) -> void:
	var b := _b(yaw)
	k.obox("sp_metal", Transform3D(b, p + Vector3(0, 0.003, 0)), Vector3(0.19, 0.004, 0.016), Color(0.8, 0.8, 0.8))
	k.obox("sp_metal", Transform3D(b, p + b * Vector3(0, 0.003, 0.035)), Vector3(0.18, 0.004, 0.014), Color(0.8, 0.8, 0.8))


static func pan(k: MillKit, p: Vector3, yaw: float) -> void:
	k.cylinder("sp_metal", p, Vector3(0, 0.05, 0), 0.12, 16, Color(0.2, 0.2, 0.2), true, 0.135)
	var h := _b(yaw) * Vector3(1, 0, 0)
	k.rod("sp_plastic", p + h * 0.13 + Vector3(0, 0.045, 0), p + h * 0.32 + Vector3(0, 0.06, 0), 0.012, 6, Color(0.08, 0.08, 0.08))


static func kettle(k: MillKit, p: Vector3, yaw: float, color := Color(0.75, 0.74, 0.72)) -> void:
	k.lathe("sp_metal", p, [Vector2(0, 0), Vector2(0.1, 0), Vector2(0.105, 0.08), Vector2(0.08, 0.16), Vector2(0.03, 0.18), Vector2(0, 0.185)], 14, color)
	var b := _b(yaw)
	k.rod("sp_metal", p + b * Vector3(0.09, 0.06, 0), p + b * Vector3(0.17, 0.13, 0), 0.012, 6, color)
	k.rod("sp_plastic", p + b * Vector3(-0.05, 0.17, 0), p + b * Vector3(0.05, 0.17, 0), 0.01, 6, Color(0.1, 0.1, 0.1))
	k.rod("sp_plastic", p + b * Vector3(-0.06, 0.14, 0), p + b * Vector3(-0.05, 0.17, 0), 0.01, 6, Color(0.1, 0.1, 0.1))
	k.rod("sp_plastic", p + b * Vector3(0.06, 0.14, 0), p + b * Vector3(0.05, 0.17, 0), 0.01, 6, Color(0.1, 0.1, 0.1))


static func cereal_box(k: MillKit, p: Vector3, yaw: float, color := Color(0.85, 0.6, 0.15)) -> void:
	block(k, "sp_paper", p, yaw, Vector3(0.19, 0.28, 0.07), color)


static func bread(k: MillKit, p: Vector3, yaw: float) -> void:
	k.obox("sp_paper", Transform3D(_b(yaw), p + Vector3(0, 0.05, 0)), Vector3(0.24, 0.1, 0.11), Color(0.75, 0.55, 0.3))
	k.obox("sp_plastic", Transform3D(_b(yaw), p + Vector3(0, 0.052, 0)), Vector3(0.28, 0.108, 0.118), Color(0.9, 0.9, 0.85, 1))


static func ashtray(k: MillKit, p: Vector3, rng: RandomNumberGenerator) -> void:
	k.lathe("sp_glass", p, [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.065, 0.028), Vector2(0.055, 0.028), Vector2(0.05, 0.01), Vector2(0, 0.01)], 12, Color(0.6, 0.62, 0.6))
	k.cylinder("sp_paper", p + Vector3(0, 0.01, 0), Vector3(0, 0.004, 0), 0.045, 10, Color(0.35, 0.34, 0.32))
	for i in rng.randi_range(3, 6):
		var a := rng.randf() * TAU
		var q := p + Vector3(cos(a) * 0.03, 0.016, sin(a) * 0.03)
		var d := Vector3(cos(a + rng.randf_range(-0.6, 0.6)), 0.15, sin(a + rng.randf_range(-0.6, 0.6))).normalized()
		k.rod("sp_paper", q, q + d * 0.03, 0.004, 5, Color(0.92, 0.9, 0.85))
		k.rod("sp_paper", q - d * 0.012, q, 0.0042, 5, Color(0.8, 0.55, 0.3))


# --- Paper, books, small things ----------------------------------------------------

static func book(k: MillKit, p: Vector3, yaw: float, color: Color, size := Vector3(0.16, 0.035, 0.23), standing := false) -> void:
	var b := _b(yaw)
	if standing:
		b = b * Basis(Vector3.FORWARD, PI / 2)
		k.obox("sp_leather", Transform3D(b, p + Vector3(0, size.x * 0.5, 0)), size, color)
		k.obox("sp_paper", Transform3D(b, p + Vector3(0, size.x * 0.5, 0) + _b(yaw) * Vector3(0, 0, 0.004)), size * Vector3(0.94, 0.9, 0.97), Color(0.88, 0.84, 0.74))
		return
	k.obox("sp_leather", Transform3D(b, p + Vector3(0, size.y * 0.5, 0)), size, color)
	k.obox("sp_paper", Transform3D(b, p + Vector3(0, size.y * 0.5, 0) + b * Vector3(0.004, 0, 0)), size * Vector3(0.96, 0.82, 0.94), Color(0.88, 0.84, 0.74))


const BOOK_COLOURS := [Color(0.45, 0.12, 0.1), Color(0.12, 0.2, 0.35), Color(0.2, 0.3, 0.18), Color(0.55, 0.45, 0.25),
	Color(0.12, 0.12, 0.12), Color(0.6, 0.55, 0.45), Color(0.35, 0.18, 0.3)]


static func book_stack(k: MillKit, p: Vector3, yaw: float, n: int, rng: RandomNumberGenerator) -> void:
	var y := 0.0
	for i in n:
		var s := Vector3(rng.randf_range(0.13, 0.2), rng.randf_range(0.02, 0.05), rng.randf_range(0.19, 0.27))
		book(k, p + Vector3(rng.randf_range(-0.015, 0.015), y, rng.randf_range(-0.015, 0.015)), yaw + rng.randf_range(-0.25, 0.25),
			BOOK_COLOURS[rng.randi() % BOOK_COLOURS.size()], s)
		y += s.y


## A sheet (or a few) of paper lying flat, a little curled.
static func papers(k: MillKit, p: Vector3, yaw: float, rng: RandomNumberGenerator, n := 1, size := Vector2(0.21, 0.297)) -> void:
	for i in n:
		var b := _b(yaw + rng.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, rng.randf_range(-0.03, 0.03))
		var c := p + Vector3(rng.randf_range(-0.05, 0.05), 0.002 + i * 0.0015, rng.randf_range(-0.05, 0.05))
		var tone := rng.randf_range(0.72, 0.95)
		k.obox("sp_paper", Transform3D(b, c), Vector3(size.x, 0.0015, size.y), Color(tone, tone * 0.97, tone * 0.88))


static func newspaper(k: MillKit, p: Vector3, yaw: float) -> void:
	var b := _b(yaw)
	k.obox("sp_paper", Transform3D(b, p + Vector3(0, 0.006, 0)), Vector3(0.3, 0.012, 0.4), Color(0.78, 0.76, 0.7))
	k.obox("sp_paper", Transform3D(b, p + Vector3(0, 0.0125, 0) + b * Vector3(0.02, 0, -0.08)), Vector3(0.22, 0.001, 0.05), Color(0.2, 0.2, 0.2))
	k.obox("sp_paper", Transform3D(b, p + Vector3(0, 0.0125, 0) + b * Vector3(-0.06, 0, 0.06)), Vector3(0.12, 0.001, 0.14), Color(0.45, 0.44, 0.42))


static func envelope(k: MillKit, p: Vector3, yaw: float, color := Color(0.9, 0.86, 0.75)) -> void:
	block(k, "sp_paper", p, yaw, Vector3(0.22, 0.003, 0.11), color)


static func candle(k: MillKit, p: Vector3, h := 0.08) -> void:
	k.cylinder("sp_metal", p, Vector3(0, 0.012, 0), 0.045, 12, Color(0.5, 0.45, 0.35))
	k.cylinder("sp_wax", p + Vector3(0, 0.012, 0), Vector3(0, h, 0), 0.018, 10, Color(0.92, 0.88, 0.78))
	k.lathe("sp_wax", p + Vector3(0, 0.012 + h * 0.3, 0), [Vector2(0.022, 0), Vector2(0.019, h * 0.4), Vector2(0, h * 0.4)], 8, Color(0.92, 0.88, 0.78))
	k.rod("sp_paper", p + Vector3(0, 0.012 + h, 0), p + Vector3(0.002, 0.024 + h, 0), 0.0015, 4, Color(0.05, 0.05, 0.05))


static func pill_bottle(k: MillKit, p: Vector3, color := Color(0.85, 0.5, 0.15)) -> void:
	k.cylinder("sp_glass", p, Vector3(0, 0.07, 0), 0.018, 10, color)
	k.cylinder("sp_plastic", p + Vector3(0, 0.07, 0), Vector3(0, 0.014, 0), 0.02, 10, Color(0.95, 0.95, 0.93))
	k.cylinder("sp_paper", p + Vector3(0, 0.02, 0), Vector3(0, 0.035, 0), 0.0185, 10, Color(0.95, 0.94, 0.9), false)


static func pills(k: MillKit, p: Vector3, rng: RandomNumberGenerator, n := 5) -> void:
	for i in n:
		var q := p + Vector3(rng.randf_range(-0.05, 0.05), 0.003, rng.randf_range(-0.05, 0.05))
		k.cylinder("sp_plastic", q, Vector3(0, 0.004, 0), 0.0045, 6, Color(0.95, 0.95, 0.92))


static func clock_alarm(k: MillKit, p: Vector3, yaw: float) -> void:
	var b := _b(yaw)
	k.cylinder("sp_metal", p + Vector3(0, 0.055, 0) - b * Vector3(0, 0, 0.02), b * Vector3(0, 0, 0.04), 0.05, 14, Color(0.6, 0.15, 0.12))
	k.cylinder("sp_paper", p + Vector3(0, 0.055, 0) + b * Vector3(0, 0, 0.02), b * Vector3(0, 0, 0.002), 0.044, 14, Color(0.92, 0.9, 0.84))
	for s: float in [-1.0, 1.0]:
		k.rod("sp_metal", p + b * Vector3(s * 0.03, 0.03, 0), p + b * Vector3(s * 0.04, 0.0, 0), 0.004, 4, Color(0.4, 0.4, 0.4))
		k.cylinder("sp_metal", p + b * Vector3(s * 0.03, 0.1, 0), Vector3(0, 0.012, 0), 0.016, 8, Color(0.7, 0.7, 0.68))


static func remote(k: MillKit, p: Vector3, yaw: float) -> void:
	block(k, "sp_plastic", p, yaw, Vector3(0.05, 0.018, 0.18), Color(0.1, 0.1, 0.1))
	for i in 3:
		block(k, "sp_plastic", p + _b(yaw) * Vector3(0, 0.018, -0.05 + i * 0.03), yaw, Vector3(0.03, 0.003, 0.012), Color(0.55, 0.12, 0.1) if i == 0 else Color(0.4, 0.4, 0.4))


static func glasses(k: MillKit, p: Vector3, yaw: float) -> void:
	var b := _b(yaw)
	for s: float in [-1.0, 1.0]:
		k.cylinder("sp_glass", p + b * Vector3(s * 0.032, 0.02, 0), b * Vector3(0, 0, 0.003), 0.024, 10, Color(0.85, 0.9, 0.9))
		k.rod("sp_metal", p + b * Vector3(s * 0.058, 0.02, 0), p + b * Vector3(s * 0.06, 0.004, 0.12), 0.0018, 4, Color(0.3, 0.25, 0.2))
	k.rod("sp_metal", p + b * Vector3(-0.009, 0.026, 0), p + b * Vector3(0.009, 0.026, 0), 0.002, 4, Color(0.3, 0.25, 0.2))


static func keys(k: MillKit, p: Vector3, yaw: float) -> void:
	k.cylinder("sp_metal", p + Vector3(0, 0.002, 0), Vector3(0, 0.003, 0), 0.015, 10, Color(0.7, 0.65, 0.4))
	for i in 3:
		var b := _b(yaw + i * 0.7)
		block(k, "sp_metal", p + b * Vector3(0.035, 0, 0), yaw + i * 0.7, Vector3(0.05, 0.003, 0.012), Color(0.75, 0.72, 0.6) if i else Color(0.6, 0.45, 0.25))


static func cigarettes(k: MillKit, p: Vector3, yaw: float) -> void:
	block(k, "sp_paper", p, yaw, Vector3(0.055, 0.022, 0.088), Color(0.85, 0.82, 0.78))
	block(k, "sp_paper", p + _b(yaw) * Vector3(0, 0.022, 0.03), yaw, Vector3(0.056, 0.0015, 0.03), Color(0.6, 0.12, 0.1))


static func photo_frame(k: MillKit, p: Vector3, yaw: float, fallen := false) -> void:
	var b := _b(yaw)
	if fallen:
		k.obox("sp_wood", Transform3D(b, p + Vector3(0, 0.006, 0)), Vector3(0.15, 0.012, 0.2), Color(0.4, 0.28, 0.18))
		return
	b = b * Basis(Vector3.RIGHT, -0.25)
	k.obox("sp_wood", Transform3D(b, p + Vector3(0, 0.095, 0)), Vector3(0.15, 0.2, 0.014), Color(0.4, 0.28, 0.18))
	k.obox("sp_paper", Transform3D(b, p + Vector3(0, 0.095, 0) + b * Vector3(0, 0, 0.008)), Vector3(0.11, 0.15, 0.002), Color(0.5, 0.45, 0.38))
	k.rod("sp_wood", p + _b(yaw) * Vector3(0, 0.1, -0.02), p + _b(yaw) * Vector3(0, 0, -0.08), 0.005, 4, Color(0.35, 0.25, 0.15))


static func radio(k: MillKit, p: Vector3, yaw: float) -> void:
	var b := _b(yaw)
	block(k, "sp_wood", p, yaw, Vector3(0.3, 0.18, 0.12), Color(0.45, 0.3, 0.18))
	k.obox("sp_cloth", Transform3D(b, p + Vector3(0, 0.09, 0) + b * Vector3(-0.05, 0, 0.061)), Vector3(0.15, 0.13, 0.002), Color(0.55, 0.48, 0.36))
	k.cylinder("sp_plastic", p + Vector3(0, 0.12, 0) + b * Vector3(0.09, 0, 0.06), b * Vector3(0, 0, 0.015), 0.018, 10, Color(0.85, 0.8, 0.65))
	k.cylinder("sp_plastic", p + Vector3(0, 0.06, 0) + b * Vector3(0.09, 0, 0.06), b * Vector3(0, 0, 0.015), 0.014, 10, Color(0.85, 0.8, 0.65))


static func vhs(k: MillKit, p: Vector3, yaw: float, n := 3, rng: RandomNumberGenerator = null) -> void:
	for i in n:
		var t := yaw + (rng.randf_range(-0.2, 0.2) if rng else 0.0)
		block(k, "sp_plastic", p + Vector3(0, i * 0.026, 0), t, Vector3(0.19, 0.025, 0.105), Color(0.08, 0.08, 0.08))
		block(k, "sp_paper", p + Vector3(0, i * 0.026 + 0.008, 0) + _b(t) * Vector3(0, 0, 0.053), t, Vector3(0.17, 0.012, 0.002), Color(0.9, 0.88, 0.8))


# --- Clothes and shoes ---------------------------------------------------------------

## A shoe; a pair with pair().
static func shoe(k: MillKit, p: Vector3, yaw: float, color := Color(0.18, 0.12, 0.08), tipped := false) -> void:
	var b := _b(yaw)
	if tipped:
		b = b * Basis(Vector3.RIGHT, PI / 2.2)
	var up := b * Vector3.UP
	k.obox("sp_rubber", Transform3D(b, p + up * 0.01), Vector3(0.095, 0.02, 0.28), Color(0.1, 0.09, 0.08))
	k.obox("sp_leather", Transform3D(b, p + up * 0.045 + b * Vector3(0, 0, 0.03)), Vector3(0.09, 0.05, 0.2), color)
	k.obox("sp_leather", Transform3D(b * Basis(Vector3.RIGHT, 0.5), p + up * 0.04 + b * Vector3(0, 0, -0.09)), Vector3(0.085, 0.04, 0.08), color)
	k.obox("sp_leather", Transform3D(b, p + up * 0.085 + b * Vector3(0, 0, 0.08)), Vector3(0.085, 0.05, 0.08), color)


static func pair(k: MillKit, p: Vector3, yaw: float, color := Color(0.18, 0.12, 0.08), rng: RandomNumberGenerator = null) -> void:
	var b := _b(yaw)
	var mess := rng.randf_range(-0.4, 0.4) if rng else 0.1
	shoe(k, p + b * Vector3(-0.06, 0, 0), yaw, color)
	shoe(k, p + b * Vector3(0.07, 0, 0.03), yaw + mess, color, rng != null and rng.randf() < 0.3)


## A garment dropped in a heap: a few soft folds of cloth.
static func clothes(k: MillKit, p: Vector3, yaw: float, color: Color, rng: RandomNumberGenerator, size := 0.4) -> void:
	for i in rng.randi_range(3, 5):
		var b := _b(yaw + rng.randf_range(-0.8, 0.8)) * Basis(Vector3.RIGHT, rng.randf_range(-0.18, 0.18)) * Basis(Vector3.FORWARD, rng.randf_range(-0.18, 0.18))
		var s := Vector3(size * rng.randf_range(0.5, 0.9), 0.025, size * rng.randf_range(0.35, 0.7))
		var c := p + Vector3(rng.randf_range(-0.1, 0.1) * size * 2.0, 0.012 + i * 0.016, rng.randf_range(-0.1, 0.1) * size * 2.0)
		k.obox("sp_cloth", Transform3D(b, c), s, color.darkened(rng.randf_range(0.0, 0.2)))


static func towel(k: MillKit, p: Vector3, yaw: float, color := Color(0.75, 0.72, 0.62)) -> void:
	block(k, "sp_cloth", p, yaw, Vector3(0.3, 0.05, 0.22), color)


# --- Tools, workshop and rubbish ----------------------------------------------------

static func bucket(k: MillKit, p: Vector3, yaw: float, color := Color(0.5, 0.52, 0.5), tipped := false) -> void:
	if tipped:
		var ax := _b(yaw) * Vector3(0.28, 0, 0)
		k.cylinder("sp_metal", p + Vector3(0, 0.12, 0) - ax * 0.5, ax, 0.11, 14, color, false, 0.14)
		return
	k.cylinder("sp_metal", p, Vector3(0, 0.28, 0), 0.11, 14, color, false, 0.14)
	k.cylinder("sp_metal", p + Vector3(0, 0.002, 0), Vector3(0, 0.002, 0), 0.11, 14, color.darkened(0.4))
	var b := _b(yaw)
	k.rod("sp_metal", p + b * Vector3(-0.14, 0.27, 0), p + b * Vector3(0, 0.38, 0), 0.004, 4, Color(0.4, 0.4, 0.4))
	k.rod("sp_metal", p + b * Vector3(0.14, 0.27, 0), p + b * Vector3(0, 0.38, 0), 0.004, 4, Color(0.4, 0.4, 0.4))


static func mop(k: MillKit, p: Vector3, lean_to: Vector3) -> void:
	k.rod("sp_wood", p + Vector3(0, 0.12, 0), lean_to, 0.013, 6, Color(0.6, 0.5, 0.35))
	k.lathe("sp_cloth", p, [Vector2(0.11, 0), Vector2(0.09, 0.08), Vector2(0.03, 0.14), Vector2(0, 0.15)], 10, Color(0.6, 0.58, 0.5))


static func screwdriver(k: MillKit, p: Vector3, yaw: float) -> void:
	var b := _b(yaw)
	k.rod("sp_plastic", p + b * Vector3(-0.1, 0.014, 0), p + b * Vector3(0, 0.014, 0), 0.013, 8, Color(0.75, 0.15, 0.1))
	k.rod("sp_metal", p + b * Vector3(0, 0.014, 0), p + b * Vector3(0.12, 0.014, 0), 0.004, 5, Color(0.7, 0.7, 0.7))


static func wrench(k: MillKit, p: Vector3, yaw: float) -> void:
	var b := _b(yaw)
	block(k, "sp_metal", p, yaw, Vector3(0.22, 0.008, 0.022), Color(0.55, 0.55, 0.55))
	block(k, "sp_metal", p + b * Vector3(0.12, 0, 0), yaw + 0.3, Vector3(0.04, 0.009, 0.045), Color(0.55, 0.55, 0.55))


static func hammer(k: MillKit, p: Vector3, yaw: float) -> void:
	var b := _b(yaw)
	k.rod("sp_wood", p + b * Vector3(-0.15, 0.016, 0), p + b * Vector3(0.12, 0.016, 0), 0.013, 6, Color(0.7, 0.55, 0.35))
	k.obox("sp_metal", Transform3D(b, p + b * Vector3(0.14, 0.018, 0)), Vector3(0.03, 0.03, 0.11), Color(0.3, 0.3, 0.32))


static func toolbox(k: MillKit, p: Vector3, yaw: float, color := Color(0.6, 0.12, 0.08)) -> void:
	var b := _b(yaw)
	block(k, "sp_metal", p, yaw, Vector3(0.45, 0.18, 0.2), color)
	block(k, "sp_metal", p + Vector3(0, 0.18, 0), yaw, Vector3(0.46, 0.01, 0.21), color.darkened(0.2))
	for s: float in [-1.0, 1.0]:
		k.rod("sp_metal", p + b * Vector3(s * 0.12, 0.19, 0), p + b * Vector3(s * 0.12, 0.25, 0), 0.007, 5, Color(0.2, 0.2, 0.2))
	k.rod("sp_metal", p + b * Vector3(-0.12, 0.25, 0), p + b * Vector3(0.12, 0.25, 0), 0.009, 6, Color(0.2, 0.2, 0.2))


static func rag(k: MillKit, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	clothes(k, p, yaw, Color(0.45, 0.4, 0.33), rng, 0.22)


static func oil_can(k: MillKit, p: Vector3, yaw: float) -> void:
	k.lathe("sp_metal", p, [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.06, 0.07), Vector2(0.02, 0.11), Vector2(0, 0.11)], 12, Color(0.55, 0.45, 0.2))
	k.rod("sp_metal", p + Vector3(0, 0.1, 0), p + Vector3(0, 0.1, 0) + _b(yaw) * Vector3(0.14, 0.12, 0), 0.005, 5, Color(0.5, 0.45, 0.3))


static func brick(k: MillKit, p: Vector3, yaw: float, broken := false) -> void:
	var s := Vector3(0.21, 0.065, 0.1) if not broken else Vector3(0.11, 0.065, 0.1)
	block(k, "sp_brick", p, yaw, s, Color(0.85, 0.7, 0.62))


static func plank(k: MillKit, p: Vector3, yaw: float, length := 1.2, tilt := 0.0) -> void:
	var b := _b(yaw) * Basis(Vector3.FORWARD, tilt)
	k.obox("sp_rawwood", Transform3D(b, p + Vector3(0, 0.012 + absf(sin(tilt)) * length * 0.5, 0)), Vector3(length, 0.024, 0.14), Color(0.75, 0.68, 0.58))


## Bits of broken glass scattered on a floor.
static func shards(k: MillKit, p: Vector3, rng: RandomNumberGenerator, n := 12, spread := 0.35) -> void:
	for i in n:
		var q := p + Vector3(rng.randf_range(-spread, spread), 0.002, rng.randf_range(-spread, spread))
		var b := _b(rng.randf() * TAU)
		var s := rng.randf_range(0.015, 0.06)
		k.obox("sp_glass", Transform3D(b, q), Vector3(s, 0.002, s * rng.randf_range(0.4, 1.0)), Color(0.85, 0.92, 0.9))


static func cardboard_box(k: MillKit, p: Vector3, yaw: float, size := Vector3(0.4, 0.3, 0.3), open := false) -> void:
	block(k, "sp_cardboard", p, yaw, size, Color(0.9, 0.85, 0.75))
	if open:
		var b := _b(yaw)
		for s: float in [-1.0, 1.0]:
			k.obox("sp_cardboard", Transform3D(b * Basis(Vector3.FORWARD, s * 1.1), p + b * Vector3(s * (size.x * 0.5 + 0.06), size.y + 0.02, 0)),
				Vector3(0.14, 0.004, size.z * 0.95), Color(0.85, 0.8, 0.7))


## Litter: a crisp packet, a sweet wrapper, a cigarette end.
static func litter(k: MillKit, p: Vector3, rng: RandomNumberGenerator, n := 6, spread := 1.0) -> void:
	for i in n:
		var q := p + Vector3(rng.randf_range(-spread, spread), 0.0, rng.randf_range(-spread, spread))
		var yaw := rng.randf() * TAU
		match rng.randi() % 5:
			0:
				block(k, "sp_plastic", q, yaw, Vector3(0.12, 0.012, 0.17), Color.from_hsv(rng.randf(), 0.7, 0.7))
			1:
				block(k, "sp_paper", q, yaw, Vector3(0.06, 0.004, 0.03), Color.from_hsv(rng.randf(), 0.5, 0.8))
			2:
				k.rod("sp_paper", q + Vector3(0, 0.004, 0), q + Vector3(0, 0.004, 0) + _b(yaw) * Vector3(0.03, 0, 0), 0.004, 4, Color(0.85, 0.82, 0.75))
			3:
				can(k, q, yaw, Color.from_hsv(rng.randf(), 0.6, 0.6), true)
			4:
				papers(k, q, yaw, rng, 1, Vector2(0.12, 0.15))


# --- Hospital and office ---------------------------------------------------------------

static func clipboard(k: MillKit, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	block(k, "sp_rawwood", p, yaw, Vector3(0.23, 0.005, 0.32), Color(0.6, 0.45, 0.3))
	block(k, "sp_metal", p + _b(yaw) * Vector3(0, 0.005, -0.14), yaw, Vector3(0.09, 0.012, 0.03), Color(0.7, 0.7, 0.7))
	papers(k, p + Vector3(0, 0.005, 0) + _b(yaw) * Vector3(0, 0, 0.01), yaw, rng, 2, Vector2(0.2, 0.28))


static func folder(k: MillKit, p: Vector3, yaw: float, color := Color(0.75, 0.6, 0.35)) -> void:
	block(k, "sp_paper", p, yaw, Vector3(0.24, 0.02, 0.32), color)
	block(k, "sp_paper", p + _b(yaw) * Vector3(0.006, 0.002, 0.004), yaw, Vector3(0.23, 0.016, 0.31), Color(0.9, 0.88, 0.82))


static func binder(k: MillKit, p: Vector3, yaw: float, color := Color(0.15, 0.25, 0.45), standing := true) -> void:
	book(k, p, yaw, color, Vector3(0.3, 0.07, 0.27), standing)


static func kidney_dish(k: MillKit, p: Vector3, yaw: float) -> void:
	var b := _b(yaw)
	for i in 3:
		k.cylinder("sp_metal", p + b * Vector3(-0.06 + i * 0.06, 0, 0), Vector3(0, 0.03, 0), 0.05, 10, Color(0.75, 0.75, 0.74), true, 0.055)


static func syringe(k: MillKit, p: Vector3, yaw: float) -> void:
	var b := _b(yaw)
	k.rod("sp_glass", p + b * Vector3(-0.05, 0.008, 0), p + b * Vector3(0.04, 0.008, 0), 0.007, 8, Color(0.92, 0.95, 0.95))
	k.rod("sp_metal", p + b * Vector3(0.04, 0.008, 0), p + b * Vector3(0.08, 0.008, 0), 0.0012, 4, Color(0.8, 0.8, 0.8))
	k.rod("sp_plastic", p + b * Vector3(-0.08, 0.008, 0), p + b * Vector3(-0.05, 0.008, 0), 0.003, 4, Color(0.95, 0.95, 0.95))


static func bandage(k: MillKit, p: Vector3, yaw: float) -> void:
	k.cylinder("sp_cloth", p + Vector3(0, 0.025, 0) - _b(yaw) * Vector3(0, 0, 0.03), _b(yaw) * Vector3(0, 0, 0.06), 0.025, 10, Color(0.92, 0.9, 0.85))
	block(k, "sp_cloth", p + _b(yaw) * Vector3(0.1, 0, 0), yaw + 0.3, Vector3(0.16, 0.002, 0.055), Color(0.9, 0.88, 0.82))


static func medicine_bottles(k: MillKit, p: Vector3, yaw: float, rng: RandomNumberGenerator, n := 4) -> void:
	for i in n:
		var q := p + _b(yaw) * Vector3(i * 0.06 - n * 0.03, 0, rng.randf_range(-0.02, 0.02))
		if rng.randf() < 0.5:
			pill_bottle(k, q, Color(0.55, 0.3, 0.12) if rng.randf() < 0.6 else Color(0.85, 0.85, 0.82))
		else:
			bottle(k, q, Color(0.4, 0.22, 0.1), rng.randf_range(0.12, 0.18), Color(0.95, 0.94, 0.9))


static func typewriter(k: MillKit, p: Vector3, yaw: float) -> void:
	var b := _b(yaw)
	block(k, "sp_metal", p, yaw, Vector3(0.42, 0.09, 0.36), Color(0.16, 0.17, 0.16))
	k.obox("sp_metal", Transform3D(b * Basis(Vector3.RIGHT, -0.35), p + b * Vector3(0, 0.12, -0.02)), Vector3(0.4, 0.06, 0.2), Color(0.16, 0.17, 0.16))
	k.rod("sp_rubber", p + b * Vector3(-0.24, 0.17, -0.12), p + b * Vector3(0.24, 0.17, -0.12), 0.026, 10, Color(0.08, 0.08, 0.08))
	k.obox("sp_paper", Transform3D(b * Basis(Vector3.RIGHT, -0.2), p + b * Vector3(0, 0.27, -0.15)), Vector3(0.21, 0.2, 0.002), Color(0.92, 0.9, 0.84))
	for row in 4:
		for col in 10:
			k.cylinder("sp_plastic", p + b * Vector3(-0.15 + col * 0.033, 0.09 + row * 0.012, 0.13 - row * 0.03), Vector3(0, 0.008, 0), 0.009, 6, Color(0.9, 0.88, 0.8))


static func phone(k: MillKit, p: Vector3, yaw: float, color := Color(0.1, 0.1, 0.1)) -> void:
	var b := _b(yaw)
	k.obox("sp_plastic", Transform3D(b * Basis(Vector3.RIGHT, -0.2), p + Vector3(0, 0.045, 0)), Vector3(0.2, 0.08, 0.2), color)
	k.cylinder("sp_plastic", p + Vector3(0, 0.08, 0) + b * Vector3(0, 0, 0.03), b * Vector3(0, 0.006, 0.004), 0.06, 14, Color(0.85, 0.85, 0.8))
	k.rod("sp_plastic", p + b * Vector3(-0.1, 0.1, -0.04), p + b * Vector3(0.1, 0.1, -0.04), 0.022, 8, color)


static func roll(k: MillKit, p: Vector3) -> void:
	k.cylinder("sp_paper", p, Vector3(0, 0.1, 0), 0.055, 14, Color(0.95, 0.94, 0.9))
	k.cylinder("sp_cardboard", p + Vector3(0, 0.0005, 0), Vector3(0, 0.1, 0), 0.02, 10, Color(0.7, 0.6, 0.45))
