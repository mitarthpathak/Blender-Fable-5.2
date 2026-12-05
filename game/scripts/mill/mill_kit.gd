class_name MillKit
extends RefCounted
## A small mesh kit for the inside of the Halden mill: boxes, oriented boxes,
## cylinders, rods and quads, grouped by material into one surface each, with
## UVs projected from world space (so brick courses and floor slabs line up
## across pieces), vertex colours for grime and tint, and tangents for the
## normal maps. Boxes and rods can carry simple collision shapes.
##
## The materials reuse the town's Poly Haven sets (assets/town/textures):
## albedo, OpenGL normal and ARM (occlusion, roughness, metal) maps, so the
## mill sits in the same world as the street outside.
##
##   var kit := MillKit.new()
##   kit.box("brick", Vector3(0, 0, 0), Vector3(10, 4, 0.4), Color.WHITE, true)
##   kit.build(parent, "receiving")      # MeshInstance3D per material + StaticBody3D
##   var mesh := kit.to_mesh()           # or one ArrayMesh (a prop for a MultiMesh)

const TEX := "res://assets/town/textures/"
## key: [albedo, normal, arm, tile (m), base tint]
const SETS := {
	# "@bump": the normal map is read from the photo itself (PhotoTextures); "": no ORM map
	"brick": ["gen/mill_brick_sooty.png", "@bump", "", 2.6, Color(1.0, 0.96, 0.92), 0.88],
	"brick_red": ["red_brick_diff_2k.jpg", "red_brick_nor_gl_2k.jpg", "red_brick_arm_2k.jpg", 2.6, Color(0.72, 0.66, 0.62)],
	"floor": ["gen/concrete_floor_oily.png", "@bump", "", 5.0, Color(0.92, 0.9, 0.86), 0.75],
	"damaged": ["damaged_concrete_floor_diff_1k.jpg", "damaged_concrete_floor_nor_gl_1k.jpg", "damaged_concrete_floor_arm_1k.jpg", 3.5, Color(0.66, 0.64, 0.60)],
	"concrete": ["dirty_concrete_diff_1k.jpg", "dirty_concrete_nor_gl_1k.jpg", "dirty_concrete_arm_1k.jpg", 3.0, Color(0.70, 0.68, 0.64)],
	"iron": ["rusty_metal_02_diff_1k.jpg", "rusty_metal_02_nor_gl_1k.jpg", "rusty_metal_02_arm_1k.jpg", 1.6, Color(0.80, 0.78, 0.76)],
	"painted": ["metal_neutral_diff.jpg", "rusty_painted_metal_nor_gl_1k.jpg", "rusty_painted_metal_arm_1k.jpg", 1.4, Color(0.34, 0.38, 0.35)],
	"plate": ["metal_plate_diff_1k.jpg", "metal_plate_nor_gl_1k.jpg", "metal_plate_arm_1k.jpg", 1.5, Color(0.62, 0.62, 0.60)],
	"tin": ["gen/corrugated_rusty.png", "@bump", "", 2.0, Color(0.92, 0.9, 0.88), 0.8],
	"shutter": ["gen/garage_door.png", "@bump", "", 2.6, Color(1.0, 1.0, 1.0), 0.6],   # the dock's roller shutter
	"wood": ["gen/factory_floorboards.png", "@bump", "", 2.0, Color(1.0, 0.96, 0.92), 0.82],
	"plywood": ["plywood_diff_1k.jpg", "plywood_nor_gl_1k.jpg", "plywood_arm_1k.jpg", 2.0, Color(0.72, 0.66, 0.58)],
	"fabric": ["gen/woven_cloth.png", "@bump", "", 0.8, Color(0.68, 0.64, 0.58), 0.95],
	"plaster": ["room_wall_diff.png", "room_wall_nor.png", "room_wall_orm.png", 2.5, Color(0.58, 0.58, 0.54)],
	"rubber": ["rubber_tiles_diff_1k.jpg", "rubber_tiles_nor_gl_1k.jpg", "rubber_tiles_arm_1k.jpg", 1.0, Color(0.30, 0.30, 0.30)],
	# the east wing (MillWing): polished tile floors, cream walls over a teal dado,
	# black plastic, chrome and pale cloth; the 6th value scales the roughness
	"tile": ["gen/floor_tiles_beige.png", "@bump", "", 2.4, Color(1.0, 1.0, 1.0), 0.38],
	"wall_cream": ["gen/wall_plaster_cream.png", "@bump", "", 2.5, Color(1.0, 1.0, 1.0), 0.9],
	"wall_teal": ["gen/wall_paint_teal.png", "@bump", "", 2.5, Color(1.0, 1.0, 1.0), 0.65],
	"ceiling": ["gen/ceiling_tiles.png", "@bump", "", 2.4, Color(1.0, 1.0, 1.0), 0.92],
	"varnish": ["gen/wood_varnished.png", "@bump", "", 1.6, Color(1.0, 1.0, 1.0), 0.45],
	"machine": ["gen/machine_paint_green.png", "@bump", "", 1.4, Color(1.0, 1.0, 1.0), 0.6],
	"plastic": ["plastic_dark_diff.png", "plastic_dark_nor.png", "plastic_dark_orm.png", 0.6, Color(1.0, 1.0, 1.0), 0.6],
	"chrome": ["chrome_diff.png", "chrome_nor.png", "chrome_orm.png", 0.6, Color(0.9, 0.9, 0.9)],
	"linen": ["gen/woven_cloth.png", "@bump", "", 0.8, Color(1.0, 0.98, 0.94), 0.95],
	"cardboard": ["gen/cardboard_boxes_atlas.png", "@bump", "", 0.9, Color(1.0, 1.0, 1.0), 0.9],
	# only the reception office and the ward (MillWing): the same paints and
	# woods as the wing round them, tuned so each surface answers light in its
	# own way. The 7th value scales the relief.
	"room_cream": ["gen/wall_plaster_cream.png", "@bump", "", 2.5, Color(1.0, 1.0, 1.0), 0.98, 0.8],    # flat emulsion: no sheen
	"room_teal": ["gen/wall_paint_teal.png", "@bump", "", 2.5, Color(1.0, 1.0, 1.0), 0.9, 0.8],        # the dado, matte too
	"laminate": ["gen/wood_varnished.png", "@bump", "", 1.6, Color(1.0, 1.0, 1.0), 0.5, 0.18],         # a satin desk top: smooth, a soft sheen
	"room_metal": ["metal_neutral_diff.jpg", "rusty_painted_metal_nor_gl_1k.jpg", "", 1.4, Color(0.8, 0.8, 0.76), 0.34, 0.45],  # stove enamel on steel
}

static var _materials := {}       # key -> Material, shared by every kit

var collide_body: StaticBody3D
var _surfaces := {}               # key -> [verts, normals, uvs, colors]
var _shapes: Array = []           # [Shape3D, Transform3D]


# --- Materials -------------------------------------------------------------------

## The shared material for a key: a SETS texture set, or one of the flat ones
## (glass, dark, emissive panes) made here.
static func material(key: String) -> Material:
	if _materials.has(key):
		return _materials[key]
	var mat: Material
	if SETS.has(key):
		var s: Array = SETS[key]
		var m := ORMMaterial3D.new()
		m.resource_name = "mill_" + key
		m.albedo_texture = load(TEX + s[0])
		if key == "linen" and UserPhotos.enabled() and UserPhotos.photo("curtain_hospital.png") != null:
			m.albedo_texture = UserPhotos.photo("curtain_hospital.png")   # the user's photo (world/user_photos.gd)
		m.albedo_color = s[4]
		m.normal_enabled = true
		m.normal_texture = PhotoTextures.bump_normal(m.albedo_texture, 3.0) if s[1] == "@bump" else load(TEX + s[1])
		m.normal_scale = 1.0
		if s[2] != "":
			m.orm_texture = load(TEX + s[2])
		m.vertex_color_use_as_albedo = true
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if key in ["fabric", "linen"]:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if s.size() > 5:
			m.roughness = s[5]
		if s.size() > 6:
			m.normal_scale = s[6]
		match key:
			"room_cream", "room_teal":
				m.metallic_specular = 0.3
			"laminate":
				m.metallic_specular = 0.55
			"room_metal":
				m.metallic_specular = 0.6
		mat = m
	else:
		var m := StandardMaterial3D.new()
		m.resource_name = "mill_" + key
		m.vertex_color_use_as_albedo = true
		match key:
			"dark":                    # the black behind openings
				m.albedo_color = Color(0.02, 0.02, 0.022)
				m.roughness = 1.0
			"glass":                   # skylights and windows seen from inside: grime lit by the night
				m.albedo_texture = load(TEX + "glass_dirty_diff.png")
				m.albedo_color = Color(0.30, 0.34, 0.38)
				m.emission_enabled = true
				m.emission = Color(0.10, 0.13, 0.18)
				m.emission_energy_multiplier = 0.55
				m.emission_texture = load(TEX + "glass_dirty_diff.png")
				m.roughness = 0.35
				m.uv1_scale = Vector3(0.5, 0.5, 0.5)
			"glass_clear":             # the office partition: see-through, smeared
				m.albedo_texture = load(TEX + "glass_dirty_diff.png")
				m.albedo_color = Color(0.55, 0.58, 0.6, 0.28)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.roughness = 0.35
				m.metallic_specular = 0.35
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.uv1_scale = Vector3(0.6, 0.6, 0.6)
			"window_day":              # the east wing's windows: bright with day, dim blue at night (MillInterior._follow_sky)
				m.albedo_texture = load(TEX + "glass_dirty_diff.png")
				m.albedo_color = Color(0.2, 0.22, 0.24)
				m.emission_enabled = true
				m.emission = Color(0.12, 0.15, 0.22)
				m.emission_energy_multiplier = 0.25
				m.emission_texture = load(TEX + "glass_dirty_diff.png")
				m.roughness = 0.3
				m.uv1_scale = Vector3(0.5, 0.5, 0.5)
			"curtain":                 # thin curtains with the day showing through them
				m.albedo_texture = load(TEX + "fabric_diff.png")
				m.albedo_color = Color(0.86, 0.78, 0.62)
				m.emission_enabled = true
				m.emission = Color(1.0, 0.86, 0.66)
				m.emission_energy_multiplier = 0.0
				m.emission_texture = load(TEX + "fabric_diff.png")
				m.roughness = 0.95
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.uv1_scale = Vector3(2.0, 2.0, 2.0)
			"glass_broken":            # a pane with the night behind it
				m.albedo_color = Color(0.06, 0.07, 0.09)
				m.emission_enabled = true
				m.emission = Color(0.16, 0.2, 0.28)
				m.emission_energy_multiplier = 0.8
			"bulb":                    # a lamp that is on: driven by MillLights
				m.albedo_color = Color(1.0, 0.85, 0.6)
				m.emission_enabled = true
				m.emission = Color(1.0, 0.72, 0.42)
				m.emission_energy_multiplier = 6.0
			"red_lamp":
				m.albedo_color = Color(0.5, 0.05, 0.03)
				m.emission_enabled = true
				m.emission = Color(1.0, 0.08, 0.04)
				m.emission_energy_multiplier = 4.0
			"skin":                    # the dress forms: old canvas over plaster
				m.albedo_texture = load(TEX + "fabric_diff.png")
				m.albedo_color = Color(0.78, 0.72, 0.64)
				m.roughness = 0.9
				m.uv1_scale = Vector3(2.0, 2.0, 2.0)
			"log_pages":               # the reception desk's open patient log (MillWing.register)
				m.albedo_texture = log_pages_texture()
				m.roughness = 0.92
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			"phone_plastic":           # the desk phone's moulded ABS: smooth, a soft sheen
				m.roughness = 0.38
				m.metallic_specular = 0.5
			"cotton":                  # the ward's pillows and sheets: white cotton, the weave only in the relief
				m.albedo_color = Color(0.93, 0.93, 0.9)
				m.normal_enabled = true
				m.normal_texture = PhotoTextures.bump_normal(load(TEX + "gen/woven_cloth.png"), 2.0)
				m.roughness = 0.9
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.uv1_scale = Vector3(3.0, 3.0, 3.0)
			"paper":                   # loose sheets in the office: dead matte, a little light through them
				m.roughness = 0.97
				m.metallic_specular = 0.25
				m.backlight_enabled = true
				m.backlight = Color(0.25, 0.24, 0.22)
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			"bare_steel":              # where hands have worn the paint off a rail: dull grey steel
				m.albedo_color = Color(0.56, 0.56, 0.55)
				m.metallic = 0.85
				m.roughness = 0.42
			"worn_brass":              # a pull whose chrome has rubbed through to the brass under it
				m.albedo_color = Color(0.7, 0.55, 0.3)
				m.metallic = 1.0
				m.roughness = 0.3
			"enamel":                  # enamelled steel: a nurse's tray, glossy white over dark rims
				m.roughness = 0.22
				m.metallic_specular = 0.6
			"shadow":                  # the watcher: something that drinks the light
				m.albedo_color = Color(0.012, 0.011, 0.012)
				m.roughness = 0.95
				m.metallic_specular = 0.1
			_:
				m.albedo_color = Color(0.5, 0.5, 0.5)
		mat = m
	_materials[key] = mat
	return mat


## The open patient log's two pages, drawn here rather than kept as an image
## file: ruled rows under red column rules, blue-ink writing in every cell of
## the left page and the first rows of the right, a gutter shadow down the
## middle and a cup ring. u 0..0.5 is the left page, v 0 the top edge.
static func log_pages_texture() -> ImageTexture:
	var w := 1024
	var h := 704
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1995
	for x in w:
		var g := absf(x - w * 0.5) / (w * 0.5)
		var shade := 0.16 * pow(maxf(0.0, 1.0 - g * 9.0), 1.5) + 0.05 * maxf(0.0, g - 0.9) * 10.0
		img.fill_rect(Rect2i(x, 0, 1, h), Color(0.925, 0.894, 0.808).darkened(shade))
	var cols := [0.0, 0.17, 0.52, 0.74, 1.0]
	for page in 2:
		var x0 := 40 + page * (w / 2)
		var x1 := x0 + w / 2 - 80
		# the title and the column heads: short red strokes where the print is
		img.fill_rect(Rect2i(x0, 26, 200 if page == 0 else 60, 7), Color(0.32, 0.2, 0.2))
		img.fill_rect(Rect2i(x0, 62, x1 - x0, 2), Color(0.67, 0.24, 0.24))
		for i in cols.size():
			var cx := x0 + int(cols[i] * (x1 - x0))
			img.fill_rect(Rect2i(cx, 62, 2 if i in [0, 4] else 1, h - 92), Color(0.75, 0.35, 0.35))
			if i < 4:
				img.fill_rect(Rect2i(cx + 5, 47, 40, 5), Color(0.6, 0.2, 0.2))
		var filled := 23 if page == 0 else 9
		var r := 0
		for y in range(90, h - 30, 26):
			img.fill_rect(Rect2i(x0, y, x1 - x0, 1), Color(0.59, 0.67, 0.78))
			if r < filled:
				for i in 4:
					var a := x0 + int(cols[i] * (x1 - x0)) + 6
					var b := x0 + int(cols[i + 1] * (x1 - x0)) - 6
					_scrawl(img, rng, a, a + int((b - a) * rng.randf_range(0.4, 0.95)), y - 8)
			r += 1
	# a ring left by a cup on the right page
	for k in 720:
		var t := k / 720.0 * TAU
		for rr in range(60, 65):
			img.set_pixel(765 + int(cos(t) * rr), 482 + int(sin(t) * rr), Color(0.67, 0.55, 0.39))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## One run of blue-ink handwriting from x a to b along the line at y.
static func _scrawl(img: Image, rng: RandomNumberGenerator, a: int, b: int, y: int) -> void:
	var px := float(a)
	var t := 0
	var ink := Color(0.14, 0.18, 0.43)
	while px < b:
		t += 1
		var step := rng.randf_range(2.0, 5.0)
		if rng.randf() < 0.06:
			px += rng.randf_range(4.0, 9.0)        # a gap between words
			continue
		var py := y + sin(t * 1.7 + rng.randf()) * rng.randf_range(2.0, 6.0)
		for k in int(step):
			img.fill_rect(Rect2i(int(px) + k, int(py), 2, 2), ink)
		px += step


# --- Primitives ------------------------------------------------------------------

func _arrays(key: String) -> Array:
	if not _surfaces.has(key):
		_surfaces[key] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray()]
	return _surfaces[key]


## A planar quad a, b, c, d (counter-clockwise seen from its front) with uvs.
func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, color := Color.WHITE) -> void:
	var s := _arrays(key)
	var n := (b - a).cross(c - a).normalized()
	if n == Vector3.ZERO:
		n = (c - a).cross(d - a).normalized()
	# Godot draws clockwise triangles as the front.
	for v in [[a, ua], [c, uc], [b, ub], [a, ua], [d, ud], [c, uc]]:
		s[0].append(v[0])
		s[1].append(n)
		s[2].append(v[1])
		s[3].append(color)


## A quad with uvs projected from world space along its normal (tile from SETS).
func wall_quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color := Color.WHITE) -> void:
	var n := (b - a).cross(c - a).normalized()
	var t := _tile(key)
	quad(key, a, b, c, d, _proj(a, n, t), _proj(b, n, t), _proj(c, n, t), _proj(d, n, t), color)


func _tile(key: String) -> float:
	return (SETS[key][3] as float) if SETS.has(key) else 1.0


## World-space uv for a point on a face with normal n: walls read across and
## down, floors and ceilings across and along.
static func _proj(p: Vector3, n: Vector3, tile: float) -> Vector2:
	var ax := absf(n.x)
	var ay := absf(n.y)
	var az := absf(n.z)
	if ay >= ax and ay >= az:
		return Vector2(p.x, p.z * signf(n.y)) / tile
	if ax >= az:
		return Vector2(-p.z * signf(n.x), -p.y) / tile
	return Vector2(p.x * signf(n.z), -p.y) / tile


## An axis-aligned box from lo to hi. `skip`: faces left out ("+x-y..."), for
## faces against a wall or the floor. `grime`: darken towards the bottom.
func box(key: String, lo: Vector3, hi: Vector3, color := Color.WHITE, collide := false,
		skip := "", grime := 0.0) -> void:
	var p := [Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(lo.x, hi.y, lo.z),
		Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z)]
	var faces := {
		"+x": [1, 2, 6, 5], "-x": [4, 7, 3, 0], "+y": [3, 7, 6, 2], "-y": [4, 0, 1, 5],
		"+z": [5, 6, 7, 4], "-z": [0, 3, 2, 1],
	}
	var h := maxf(hi.y - lo.y, 0.001)
	for f in faces:
		if skip.contains(f):
			continue
		var idx: Array = faces[f]
		var cols: Array[Color] = []
		for i in idx:
			var v: Vector3 = p[i]
			var g := 1.0 - grime * clampf(1.0 - (v.y - lo.y) / minf(h, 1.6), 0.0, 1.0)
			cols.append(Color(color.r * g, color.g * g, color.b * g, color.a))
		var t := _tile(key)
		var n: Vector3 = ((p[idx[1]] as Vector3) - (p[idx[0]] as Vector3)).cross((p[idx[2]] as Vector3) - (p[idx[0]] as Vector3)).normalized()
		var s := _arrays(key)
		var tri := [0, 2, 1, 0, 3, 2]
		for k in tri:
			var v: Vector3 = p[idx[k]]
			s[0].append(v)
			s[1].append(n)
			s[2].append(_proj(v, n, t))
			s[3].append(cols[k])
	if collide:
		var shape := BoxShape3D.new()
		shape.size = (hi - lo).abs()
		_shapes.append([shape, Transform3D(Basis.IDENTITY, (lo + hi) / 2.0)])


## A smooth surface through a grid of points: `rows` is an Array of
## PackedVector3Array, all the same length (row r, column c). Normals are
## averaged at each point so cloth and cushions shade round, not faceted; uvs
## run along the grid, `uv_size` metres to one texture repeat. `flip` turns
## the front face over. Seen from both sides when the key's material is
## double-sided (fabric, linen).
func sheet(key: String, rows: Array, uv_size: Vector2, color := Color.WHITE, flip := false) -> void:
	var nr := rows.size()
	var nc := (rows[0] as PackedVector3Array).size()
	var normals := PackedVector3Array()
	normals.resize(nr * nc)
	for r in nr - 1:
		for c in nc - 1:
			var a: Vector3 = rows[r][c]
			var b: Vector3 = rows[r][c + 1]
			var d: Vector3 = rows[r + 1][c]
			var n := (b - a).cross(d - a)
			for rc: Vector2i in [Vector2i(r, c), Vector2i(r, c + 1), Vector2i(r + 1, c), Vector2i(r + 1, c + 1)]:
				normals[rc.x * nc + rc.y] += n
	# uvs: distance along each row and down each column
	var us := []
	for r in nr:
		var u := PackedFloat32Array([0.0])
		for c in range(1, nc):
			u.append(u[c - 1] + (rows[r][c] as Vector3).distance_to(rows[r][c - 1]))
		us.append(u)
	var s := _arrays(key)
	for r in nr - 1:
		for c in nc - 1:
			var quad_ids := [Vector2i(r, c), Vector2i(r, c + 1), Vector2i(r + 1, c + 1), Vector2i(r + 1, c)]
			var tri := [0, 2, 1, 0, 3, 2] if not flip else [0, 1, 2, 0, 2, 3]
			for k in tri:
				var id: Vector2i = quad_ids[k]
				var n: Vector3 = normals[id.x * nc + id.y].normalized()
				s[0].append(rows[id.x][id.y])
				s[1].append(-n if flip else n)
				var v := 0.0
				for rr in id.x:
					v += (rows[rr + 1][id.y] as Vector3).distance_to(rows[rr][id.y])
				s[2].append(Vector2(us[id.x][id.y] / uv_size.x, v / uv_size.y))
				s[3].append(color)


## A box of `size` placed by `xform` (centre and turn), uvs from its own axes.
func obox(key: String, xform: Transform3D, size: Vector3, color := Color.WHITE, collide := false) -> void:
	var h := size / 2.0
	var lp := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var faces := [[1, 2, 6, 5], [4, 7, 3, 0], [3, 7, 6, 2], [4, 0, 1, 5], [5, 6, 7, 4], [0, 3, 2, 1]]
	var t := _tile(key)
	for idx in faces:
		var ln: Vector3 = ((lp[idx[1]] as Vector3) - (lp[idx[0]] as Vector3)).cross((lp[idx[2]] as Vector3) - (lp[idx[0]] as Vector3)).normalized()
		var w: Array[Vector3] = []
		var uv: Array[Vector2] = []
		for i in idx:
			w.append(xform * (lp[i] as Vector3))
			uv.append(_proj(lp[i] as Vector3, ln, t))
		quad(key, w[0], w[1], w[2], w[3], uv[0], uv[1], uv[2], uv[3], color)
	if collide:
		var shape := BoxShape3D.new()
		shape.size = size
		_shapes.append([shape, xform])


## A cylinder from `base` along `axis` (its length is the height).
func cylinder(key: String, base: Vector3, axis: Vector3, radius: float, segments := 10,
		color := Color.WHITE, caps := true, radius_top := -1.0, collide := false) -> void:
	if radius_top < 0.0:
		radius_top = radius
	var length := axis.length()
	var up := axis / length
	var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	var fwd := up.cross(side).normalized()
	var t := _tile(key)
	var circ := TAU * radius
	for i in segments:
		var a0 := TAU * i / segments
		var a1 := TAU * (i + 1) / segments
		var d0 := side * cos(a0) + fwd * sin(a0)
		var d1 := side * cos(a1) + fwd * sin(a1)
		var p0 := base + d0 * radius
		var p1 := base + d1 * radius
		var q0 := base + axis + d0 * radius_top
		var q1 := base + axis + d1 * radius_top
		var u0 := circ * i / segments / t
		var u1 := circ * (i + 1) / segments / t
		# outward faces: p0, p1, q1, q0 is counter-clockwise seen from outside
		quad(key, p0, p1, q1, q0, Vector2(u0, length / t), Vector2(u1, length / t), Vector2(u1, 0.0), Vector2(u0, 0.0), color)
		if caps:
			var top := base + axis
			quad(key, top, q0, q1, top, Vector2(0.5, 0.5), Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5),
				Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5), Vector2(0.5, 0.5), color)
			quad(key, base, p1, p0, base, Vector2(0.5, 0.5), Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5),
				Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5), Vector2(0.5, 0.5), color)
	if collide:
		var shape := CylinderShape3D.new()
		shape.radius = maxf(radius, radius_top)
		shape.height = length
		_shapes.append([shape, Transform3D(Basis(Quaternion(Vector3.UP, up)), base + axis / 2.0)])


## A turned shape: `profile` is (radius, height) pairs from the bottom up,
## swept round the vertical axis through `centre`. A radius of 0 closes it.
## `squash` scales the section (x, z) for oval shapes such as a torso.
func lathe(key: String, centre: Vector3, profile: Array, segments := 12, color := Color.WHITE,
		squash := Vector2.ONE) -> void:
	var t := _tile(key)
	var rings: Array = []
	for p in profile:
		var ring: Array[Vector3] = []
		for i in segments + 1:
			var a := TAU * i / segments
			ring.append(centre + Vector3(cos(a) * p.x * squash.x, p.y, sin(a) * p.x * squash.y))
		rings.append(ring)
	var height := 0.0
	for k in profile.size() - 1:
		var p0: Vector2 = profile[k]
		var p1: Vector2 = profile[k + 1]
		var v0 := height / t
		height += Vector2(p1.x - p0.x, p1.y - p0.y).length()
		var v1 := height / t
		for i in segments:
			var circ := TAU * maxf(p0.x, 0.05) / t
			var u0 := circ * i / segments
			var u1 := circ * (i + 1) / segments
			var a: Vector3 = rings[k][i]
			var b: Vector3 = rings[k][i + 1]
			var c: Vector3 = rings[k + 1][i + 1]
			var d: Vector3 = rings[k + 1][i]
			# rings go anticlockwise seen from above: b, a, d, c faces outwards
			quad(key, b, a, d, c, Vector2(u1, -v0), Vector2(u0, -v0), Vector2(u0, -v1), Vector2(u1, -v1), color)


## A collision box only, nothing drawn.
func collider_box(xform: Transform3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_shapes.append([shape, xform])


## A rod from a to b.
func rod(key: String, a: Vector3, b: Vector3, radius: float, segments := 6, color := Color.WHITE) -> void:
	cylinder(key, a, b - a, radius, segments, color, false)


## Add another kit's surfaces, moved by `xform` (props assembled from parts).
func merge(other: MillKit, xform := Transform3D.IDENTITY) -> void:
	var nb := xform.basis.inverse().transposed()
	for key in other._surfaces:
		var src: Array = other._surfaces[key]
		var dst := _arrays(key)
		for i in (src[0] as PackedVector3Array).size():
			dst[0].append(xform * (src[0][i] as Vector3))
			dst[1].append((nb * (src[1][i] as Vector3)).normalized())
			dst[2].append(src[2][i])
			dst[3].append(src[3][i])
	for s in other._shapes:
		_shapes.append([s[0], xform * (s[1] as Transform3D)])


func has_geometry() -> bool:
	return not _surfaces.is_empty()


func triangle_count() -> int:
	var n := 0
	for key in _surfaces:
		n += (_surfaces[key][0] as PackedVector3Array).size() / 3
	return n


# --- Output ----------------------------------------------------------------------

func _surface_arrays(key: String) -> Array:
	var s: Array = _surfaces[key]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = s[0]
	arrays[Mesh.ARRAY_NORMAL] = s[1]
	arrays[Mesh.ARRAY_TEX_UV] = s[2]
	arrays[Mesh.ARRAY_COLOR] = s[3]
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.index()
	st.generate_tangents()
	return st.commit_to_arrays()


## One ArrayMesh, one surface per material.
func to_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for key in _surfaces:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _surface_arrays(key))
		mesh.surface_set_material(mesh.get_surface_count() - 1, material(key))
	return mesh


## A MeshInstance3D per material under `parent`, and the collision shapes in
## one StaticBody3D. Returns the mesh nodes.
func build(parent: Node3D, label: String, shadows := true) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for key in _surfaces:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _surface_arrays(key))
		mesh.surface_set_material(0, material(key))
		var mi := MeshInstance3D.new()
		mi.name = "%s_%s" % [label, key]
		mi.mesh = mesh
		mi.layers = MillInterior.LAYER
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		if not shadows or key in ["glass", "glass_clear", "glass_broken", "window_day", "bulb", "red_lamp", "dark"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			# both faces: the wing's ceilings and the walls are single sheets facing
			# into the rooms, and from above the mill's moon saw only their backs,
			# which a shadow map skips: moonlight fell through them onto the floors
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		parent.add_child(mi)
		out.append(mi)
	if not _shapes.is_empty():
		collide_body = StaticBody3D.new()
		collide_body.name = label + "_collision"
		collide_body.collision_layer = 1
		for s in _shapes:
			var cs := CollisionShape3D.new()
			cs.shape = s[0]
			cs.transform = s[1]
			collide_body.add_child(cs)
		parent.add_child(collide_body)
	return out
