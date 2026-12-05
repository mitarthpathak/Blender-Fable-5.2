class_name HouseFronts
extends RefCounted
## The Ashgrove house fronts the player walks up to (WorldPass.build calls
## attach() after WindowAtlas):
##
## - the window kit: the neighbours' sash windows lose their flat photo card.
##   The model's own glass, set back in its casing, gets a clean reflective
##   finish; behind it hang real curtains (pairs drawn to different widths,
##   one pulled aside, tied back, nets, a roller blind part way down) in each
##   house's own fabric, with a dark room behind them, or a lamp-lit one;
## - the kit houses' sills and window heads stand further off the wall, so
##   each window throws a shadow line under its sill and its cap;
## - the porches: shade on the wall and the boards under each porch roof,
##   apart from the sunlit siding beside it, and a stepped plinth at the foot
##   of each post;
## - 14 Ashgrove, the player's house: a painted number board by the door,
##   numbers on the porch fascia, a mat, and two clipped box plants in pots
##   either side of the steps.
##
## Everything here is built at load from the town's own meshes and plan
## (projects/03-town/plan.py), so a re-exported town keeps it.

## Houses whose glazed windows get the window kit (not the hospital: it has
## ribbon windows and blinds of its own; not the shops' wide display windows).
const KIT := ["house_L2", "house_L3", "house_L4", "house_L6", "house_L8", "house_L9", "house_L10"]
## Built by house_kit.sash_window: the casings the new sills and heads fit.
const SASH := ["house_L2", "house_L3", "house_L6", "house_L8"]
const MAX_KIT_WIDTH := 1.7
const F := 0.055                 # sash stile and rail: the glass stops this far inside the opening
const GLASS_TO_WALL := 0.033     # the upper sash's glass is this far behind the wall face
const REVEAL := 0.12             # how deep the reveal runs into the wall
const TEX := "res://assets/town/textures/"

## Faded period fabrics (albedo, sRGB).
const FABRICS := [
	Color(0.62, 0.42, 0.38), Color(0.66, 0.54, 0.30), Color(0.46, 0.47, 0.32), Color(0.78, 0.73, 0.62),
	Color(0.42, 0.50, 0.58), Color(0.48, 0.34, 0.26), Color(0.56, 0.30, 0.28), Color(0.70, 0.64, 0.50),
]
const NETS := Color(0.86, 0.85, 0.80)

## The porches on Ashgrove, in Godot axes, from plan.py and house_kit.porch
## (projects/01-house-interior/hb/exterior.py for the player's own):
## x span, the wall's z, the deck's front edge z, roof height at the front
## and at the wall, the posts' x, their z and half width, the deck's top, how
## far the last post has sunk.
const PORCHES := [
	{"house": "house_L3", "x": Vector2(14.85, 24.35), "wall": -0.2, "front": 2.1, "roof": Vector2(2.8, 3.0),
		"posts": [14.93, 17.265, 19.6, 21.935, 24.27], "post_z": 2.0, "half": 0.06, "deck": -0.02, "sag": 0.0},
	{"house": "house_L2", "x": Vector2(-16.3, -13.55), "wall": 0.6, "front": 2.3, "roof": Vector2(2.8, 3.0),
		"posts": [-16.22, -13.63], "post_z": 2.2, "half": 0.06, "deck": -0.02, "sag": 0.045},
	{"house": "house_L8", "x": Vector2(-29.1, -26.35), "wall": 0.8, "front": 2.5, "roof": Vector2(2.8, 3.0),
		"posts": [-29.02, -26.43], "post_z": 2.4, "half": 0.06, "deck": -0.02, "sag": 0.0475},
	{"house": "House", "x": Vector2(0.3, 3.7), "wall": 0.3, "front": 2.3, "roof": Vector2(2.74, 3.2),
		"posts": [0.36, 1.03, 2.52, 3.64], "post_z": 2.215, "half": 0.055, "deck": -0.005, "sag": 0.0},
]

## Windows WindowAtlas leaves to the kit: [MeshInstance3D, quad, "day" or "lit"].
static var windows: Array = []
static var _mats := {}

var wp: WorldPass
var rng := RandomNumberGenerator.new()
var stats := {"windows": 0, "lit": 0, "sills": 0, "porches": 0, "plinths": 0}


static func wants(mi: MeshInstance3D, size: Vector2) -> bool:
	return String(mi.name) in KIT and size.x <= MAX_KIT_WIDTH


static func attach(world_pass: WorldPass) -> Dictionary:
	if world_pass.town == null:
		return {}
	var h := HouseFronts.new()
	h.wp = world_pass
	return h.build()


func build() -> Dictionary:
	var t0 := Time.get_ticks_msec()
	rng.seed = 1414
	var by_house := {}
	for w: Array in windows:
		var mi := w[0] as MeshInstance3D
		if not is_instance_valid(mi):
			continue
		if not by_house.has(mi):
			by_house[mi] = []
		(by_house[mi] as Array).append(w)
	for mi: MeshInstance3D in by_house:
		_glass(mi)
		_house_windows(mi, by_house[mi])
	for p: Dictionary in PORCHES:
		_porch(p)
	_home()
	windows.clear()
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


# --- The window kit ------------------------------------------------------------------------------

## The model's panes on a kit house: clean glass with a sharp reflection
## (its own grime and ripple kept), so the curtains read behind it.
func _glass(mi: MeshInstance3D) -> void:
	for s in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(s)
		if m == null or m.resource_name != "window_glass" or not m is BaseMaterial3D:
			continue
		var g := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
		g.resource_name = "window_glass_kit"
		g.albedo_color = Color(0.72, 0.76, 0.78, 0.42)
		g.roughness_texture = null
		g.roughness = 0.07
		g.metallic = 0.0
		g.metallic_specular = 0.75
		g.normal_scale = 0.35
		mi.set_surface_override_material(s, g)


func _house_windows(mi: MeshInstance3D, list: Array) -> void:
	var house_rng := RandomNumberGenerator.new()
	house_rng.seed = hash(String(mi.name))
	# one or two fabrics a house: the downstairs and the upstairs
	var fabric_a: Color = FABRICS[house_rng.randi() % FABRICS.size()]
	var fabric_b: Color = FABRICS[house_rng.randi() % FABRICS.size()]
	var sash := String(mi.name) in SASH
	var trim := _surface(mi, "trim")
	var g := Geo.new()
	var styles := ["pair", "one", "tied", "nets", "blind", "pair", "closed", "tied", "nets", "one"]
	var k := house_rng.randi() % styles.size()
	for w: Array in list:
		var q: Array = w[1]
		var lit: bool = w[2] == "lit"
		var c: Vector3 = q[0]
		var fabric := fabric_a if c.y < 2.8 else fabric_b
		var style: String = "lit" if lit else styles[k % styles.size()]
		k += 1 + house_rng.randi() % 2
		_window(g, q, style, fabric, sash, house_rng)
		stats["windows"] += 1
		if lit:
			stats["lit"] += 1
		if sash and trim >= 0:
			_sill_and_head(g, mi, q, trim)
			stats["sills"] += 1
	g.commit(mi, "WindowKit")


func _window(g: Geo, q: Array, style: String, fabric: Color, sash: bool, r: RandomNumberGenerator) -> void:
	var s: Vector2 = q[3]
	var hw := s.x * 0.5 + F
	var v0 := -s.y * 0.5 - F
	var v1 := s.y * 0.5 + F
	var wall := GLASS_TO_WALL if sash else 0.02
	var d_back := wall - REVEAL - 0.006 if sash else -0.075
	var d_cur := wall - 0.10 if sash else -0.05
	var lit := style == "lit"
	# the room: dark, or lit by a lamp somewhere inside
	var room := _mat("room_lit") if lit else _mat("room_dark")
	g.quad(room, q, -hw - 0.03, v0 - 0.03, hw + 0.03, v1 + 0.03, d_back, Color.WHITE, Vector4(0, 1, 1, 0))
	var cloth := _mat("curtain_lit") if lit else _mat("curtain")
	var top := v1 + 0.02
	var bottom := v0 - 0.02
	var width := 2.0 * hw
	match style:
		"pair", "closed", "lit":
			var gap := r.randf_range(0.12, 0.55) * width
			if style == "closed":
				gap = r.randf_range(0.0, 0.05) * width
			elif lit:
				gap = r.randf_range(0.22, 0.4) * width
			var pw := (width - gap) * 0.5 + 0.04
			g.curtain(cloth, q, -hw - 0.04, -hw - 0.04 + pw, bottom, top, d_cur, fabric, r, 0.0)
			g.curtain(cloth, q, hw + 0.04 - pw, hw + 0.04, bottom, top, d_cur, fabric, r, 0.0)
		"one":
			var pw := width * r.randf_range(0.38, 0.62)
			if r.randf() < 0.5:
				g.curtain(cloth, q, -hw - 0.04, -hw + pw, bottom, top, d_cur, fabric, r, 0.0)
			else:
				g.curtain(cloth, q, hw - pw, hw + 0.04, bottom, top, d_cur, fabric, r, 0.0)
		"tied":
			# held back at sill height plus a third: hourglass panels
			var pw := width * r.randf_range(0.3, 0.42)
			var tie := v0 + (v1 - v0) * r.randf_range(0.3, 0.45)
			g.curtain(cloth, q, -hw - 0.04, -hw + pw, bottom, top, d_cur, fabric, r, -1.0, tie)
			g.curtain(cloth, q, hw - pw, hw + 0.04, bottom, top, d_cur, fabric, r, 1.0, tie)
		"nets":
			g.curtain(_mat("nets"), q, -hw - 0.02, hw + 0.02, bottom, top, d_cur + 0.02, NETS, r, 0.0, 0.0, 0.006)
			var pw := width * 0.2
			g.curtain(cloth, q, -hw - 0.04, -hw + pw, bottom, top, d_cur - 0.01, fabric, r, 0.0)
			g.curtain(cloth, q, hw - pw, hw + 0.04, bottom, top, d_cur - 0.01, fabric, r, 0.0)
		"blind":
			var drop := (v1 - v0) * r.randf_range(0.3, 0.8)
			var blind_col := Color(0.82, 0.78, 0.64) if r.randf() < 0.6 else Color(0.44, 0.52, 0.42)
			var y0 := v1 - drop
			g.quad(_mat("blind"), q, -hw + 0.01, y0, hw - 0.01, v1, d_cur + 0.03, blind_col, Vector4(0, 0, 1, 1))
			g.box(_mat("blind"), q, -hw + 0.005, hw - 0.005, y0 - 0.025, y0, d_cur + 0.024, d_cur + 0.038,
					blind_col * 0.7)
			g.box(_mat("blind"), q, -0.006, 0.006, y0 - 0.22, y0 - 0.025, d_cur + 0.03, d_cur + 0.033,
					Color(0.9, 0.88, 0.8))
			# a pair of curtains open behind it
			g.curtain(cloth, q, -hw - 0.04, -hw + width * 0.16, bottom, top, d_cur - 0.01, fabric, r, 0.0)
			g.curtain(cloth, q, hw - width * 0.16, hw + 0.04, bottom, top, d_cur - 0.01, fabric, r, 0.0)


## The sill stands 13 cm off the wall and slopes off; the head gets a bed
## moulding and a cap. Painted as the house's trim (its colour read from the
## model's own sill), grimier on top.
func _sill_and_head(g: Geo, mi: MeshInstance3D, q: Array, trim_surface: int) -> void:
	var s: Vector2 = q[3]
	var hw := s.x * 0.5 + F
	var v0 := -s.y * 0.5 - F
	var v1 := s.y * 0.5 + F
	var wall := GLASS_TO_WALL
	var c: Vector3 = q[0]
	var n: Vector3 = q[2]
	var col := _vertex_colour(mi, trim_surface, c + Vector3.UP * (v0 - 0.02) + n * (wall + 0.09)) / 0.92
	col.a = 1.0
	var m := mi.get_active_material(trim_surface)
	var ext := hw + 0.10
	# the sill: nose, then a slope back to the sash
	g.box(m, q, -ext - 0.05, ext + 0.05, v0 - 0.06, v0 - 0.004, wall, wall + 0.13, col * 0.96, true)
	g.slope(m, q, -ext - 0.05, ext + 0.05, v0 - 0.004, v0 + 0.008, wall + 0.13, wall + 0.0, col * 0.86)
	# a moulding under the nose throws the line of shadow
	g.box(m, q, -ext - 0.02, ext + 0.02, v0 - 0.085, v0 - 0.06, wall, wall + 0.07, col * 0.9, true)
	# the head: bed moulding over the casing, a cap that sheds the rain
	g.box(m, q, -ext - 0.03, ext + 0.03, v1 + 0.10, v1 + 0.13, wall, wall + 0.08, col * 0.95, true)
	g.box(m, q, -ext - 0.06, ext + 0.06, v1 + 0.13, v1 + 0.165, wall, wall + 0.105, col, true)


# --- Porches ------------------------------------------------------------------------------------

func _porch(p: Dictionary) -> void:
	var host := wp.world.get_node_or_null(p["house"]) if p["house"] == "House" else wp.town.get_node_or_null(p["house"])
	if host == null:
		return
	var x: Vector2 = p["x"]
	var wall: float = p["wall"]
	var front: float = p["front"]
	var roof: Vector2 = p["roof"]
	var deck: float = p["deck"]
	var root := Node3D.new()
	root.name = "PorchShade_" + String(p["house"])
	wp.add_child(root)
	# the wall under the roof: deepest where the roof meets it, lifting towards the deck
	var wd := Decal.new()
	wd.texture_albedo = _shade_texture(PackedFloat32Array([0.82, 0.72, 0.62, 0.54, 0.5, 0.56]))
	wd.size = Vector3(x.y - x.x + 0.3, 0.7, roof.y - deck + 0.05)
	wd.transform = Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3((x.x + x.y) * 0.5, (roof.y + deck) * 0.5, wall))
	_decal_common(wd)
	root.add_child(wd)
	# the boards: darkest against the wall, opening up towards the front edge
	var fd := Decal.new()
	fd.texture_albedo = _shade_texture(PackedFloat32Array([0.72, 0.6, 0.46, 0.32, 0.2, 0.08]))
	fd.size = Vector3(x.y - x.x + 0.1, 0.9, front - wall)
	fd.transform = Transform3D(Basis(Vector3.RIGHT, Vector3.UP, Vector3.BACK), Vector3((x.x + x.y) * 0.5, deck + 0.2, (wall + front) * 0.5))
	_decal_common(fd)
	fd.normal_fade = 0.5
	root.add_child(fd)
	stats["porches"] += 1
	# post plinths
	var g := Geo.new()
	var m := _post_material(host)
	var col := Color(0.74, 0.72, 0.66) if p["house"] == "House" else Color(0.58, 0.55, 0.47)
	var posts: Array = p["posts"]
	var half: float = p["half"]
	for i in posts.size():
		var px: float = posts[i]
		var y := deck - (float(p["sag"]) if i == posts.size() - 1 else 0.0)
		var at := Vector3(px, y, float(p["post_z"]))
		g.plinth(m, at, half, col)
		stats["plinths"] += 1
	g.commit(root, "PostPlinths")


func _decal_common(d: Decal) -> void:
	d.upper_fade = 0.05
	d.lower_fade = 0.05
	d.normal_fade = 0.3
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 70.0
	d.distance_fade_length = 15.0


## A black decal whose alpha runs down its height through `stops`.
static func _shade_texture(stops: PackedFloat32Array) -> Texture2D:
	var key := "shade_%s" % [stops]
	if _mats.has(key):
		return _mats[key]
	var img := Image.create(16, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		var t := float(y) / 63.0 * (stops.size() - 1)
		var i := mini(int(t), stops.size() - 2)
		var a := lerpf(stops[i], stops[i + 1], t - i)
		for x in 16:
			var edge := minf(minf(x, 15 - x) / 3.0, 1.0)     # soft at the ends
			img.set_pixel(x, y, Color(0.02, 0.018, 0.015, a * lerpf(0.55, 1.0, edge)))
	var tex := ImageTexture.create_from_image(img)
	_mats[key] = tex
	return tex


func _post_material(host: Node) -> Material:
	for mi in host.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			if mat and mat.resource_name in ["trim", "ext_trim"]:
				return mat
	return _mat("paint")


# --- 14 Ashgrove ---------------------------------------------------------------------------------

## The player's house, told from its neighbours from the junction and from
## the gate: brass numbers on a painted board by the door, white ones on the
## fascia over the steps, a coir mat, and box plants in pots by the steps.
func _home() -> void:
	var house := wp.world.get_node_or_null("House") as Node3D
	if house == null:
		return
	var root := Node3D.new()
	root.name = "HomeEntrance"
	wp.add_child(root)
	var k := MillKit.new()
	var wall := 0.30 + 0.012     # the front wall's outer face, over the clapboard laps
	# the number board right of the door, under the porch lamp
	var green := Color(0.10, 0.2, 0.14)
	k.box("painted", Vector3(2.92, 1.44, wall), Vector3(3.3, 1.66, wall + 0.022), green)
	k.box("painted", Vector3(2.9, 1.42, wall), Vector3(3.32, 1.44, wall + 0.026), green * 0.8)
	k.box("painted", Vector3(2.9, 1.66, wall), Vector3(3.32, 1.68, wall + 0.026), green * 0.8)
	_number(root, "14", Vector3(3.11, 1.55, wall + 0.024), 0.15, Color(0.86, 0.66, 0.32))
	# on the fascia over the steps (2.57 out from the wall line, 2.64..2.79 high)
	_number(root, "14", Vector3(1.775, 2.715, 2.574 + 0.004), 0.12, Color(0.92, 0.9, 0.84))
	# the mat on the boards in front of the door
	k.box("fabric", Vector3(1.33, -0.005, 0.42), Vector3(2.22, 0.01, 0.98), Color(0.5, 0.36, 0.2))
	k.box("fabric", Vector3(1.37, 0.01, 0.46), Vector3(2.18, 0.014, 0.94), Color(0.56, 0.42, 0.24))
	# pots either side of the steps (1.05..2.5), on the deck's front boards
	for px: float in [0.72, 2.84]:
		var base := Vector3(px, -0.005, 1.98)
		k.lathe("plaster", base, [Vector2(0.13, 0.0), Vector2(0.17, 0.30), Vector2(0.19, 0.31), Vector2(0.19, 0.36),
				Vector2(0.165, 0.36), Vector2(0.155, 0.29)], 16, Color(1.0, 0.56, 0.4))
		k.cylinder("concrete", base + Vector3(0, 0.30, 0), Vector3(0, 0.02, 0), 0.155, 14, Color(0.22, 0.16, 0.11))
		_box_plant(root, base + Vector3(0, 0.55, 0), 0.25)
	# a fern in a hanging basket in each bay beside the steps, on the beam
	# (2.58 high, its middle 2.215 out): what marks the porch from the junction
	for bx: float in [0.7, 3.08]:
		var hook := Vector3(bx, 2.58, 2.215)
		var rim := hook + Vector3(0, -0.42, 0)
		for i in 3:
			var a := TAU * i / 3.0 + 0.4
			k.rod("iron", hook, rim + Vector3(cos(a), 0, sin(a)) * 0.16, 0.004, 4, Color(0.25, 0.24, 0.22))
		k.lathe("fabric", rim + Vector3(0, -0.16, 0), [Vector2(0.0, 0.0), Vector2(0.09, 0.02), Vector2(0.14, 0.07),
				Vector2(0.165, 0.13), Vector2(0.17, 0.16)], 14, Color(0.42, 0.3, 0.17))
		_fern(root, rim + Vector3(0, -0.01, 0))
	k.build(root, "home_entrance")


func _number(parent: Node3D, text: String, at: Vector3, height: float, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = height / 70.0
	l.modulate = col
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = at
	l.name = "number_" + text
	parent.add_child(l)


## A Boston fern: fronds arching up out of the basket and over its rim.
func _fern(parent: Node3D, at: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fronds := 22
	for f in fronds:
		var a := TAU * f / fronds + rng.randf_range(-0.12, 0.12)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		var reach := rng.randf_range(0.28, 0.46)
		var lift := rng.randf_range(0.08, 0.2)
		var segs := 6
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		for i in segs + 1:
			var t := float(i) / segs
			# up out of the pot, then over and down
			var p := at + out * (0.05 + reach * t) + Vector3.UP * (lift * sin(t * PI * 0.8) - 0.35 * t * t)
			var w := 0.055 * (1.0 - t * 0.85)
			var l := p - side * w
			var r := p + side * w
			if i > 0:
				var n := (r - l).cross(p - (prev_l + prev_r) * 0.5).normalized()
				if n.y < 0.0:
					n = -n
				var shade := 0.7 + 0.3 * t
				for v: Vector3 in [prev_l, l, r, prev_l, r, prev_r]:
					st.set_normal(n)
					st.set_color(Color(shade, shade, shade))
					st.set_uv(Vector2(v.x + v.z, v.y) * 4.0)
					st.add_vertex(v)
			prev_l = l
			prev_r = r
	var mi := MeshInstance3D.new()
	mi.name = "fern"
	mi.mesh = st.commit()
	mi.material_override = _mat("fern")
	parent.add_child(mi)


## A clipped box ball: a lumpy sphere of small leaves (noise in its colour).
func _box_plant(parent: Node3D, at: Vector3, radius: float) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 1.8
	sphere.radial_segments = 20
	sphere.rings = 12
	var arrays := sphere.get_mesh_arrays()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 6.0
	for i in v.size():
		var d := v[i].normalized()
		v[i] += d * noise.get_noise_3dv(d) * radius * 0.12
	arrays[Mesh.ARRAY_VERTEX] = v
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _mat("box_leaves"))
	var mi := MeshInstance3D.new()
	mi.name = "box_plant"
	mi.mesh = mesh
	mi.position = at
	parent.add_child(mi)


# --- Helpers ----------------------------------------------------------------------------------

static func _surface(mi: MeshInstance3D, mat_name: String) -> int:
	for s in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(s)
		if m and m.resource_name == mat_name:
			return s
	return -1


## The vertex colour of the surface nearest to p (local to the mesh).
static func _vertex_colour(mi: MeshInstance3D, surface: int, p: Vector3) -> Color:
	var arrays := mi.mesh.surface_get_arrays(surface)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols = arrays[Mesh.ARRAY_COLOR]
	if cols == null or (cols as PackedColorArray).is_empty():
		return Color(0.62, 0.58, 0.48)
	var best := INF
	var out := Color.WHITE
	for i in v.size():
		var d := v[i].distance_squared_to(p)
		if d < best:
			best = d
			out = (cols as PackedColorArray)[i]
	return out


static func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.resource_name = "kit_" + key
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	match key:
		"curtain", "curtain_lit":
			m.albedo_texture = load(TEX + "gen/woven_cloth.png")
			m.uv1_scale = Vector3(1.6, 1.6, 1.0)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.95
			m.metallic_specular = 0.2
			m.backlight_enabled = true
			m.backlight = Color(0.35, 0.3, 0.24)
			if key == "curtain_lit":
				# named so the lighting presets dim it by day with the other lit windows
				m.resource_name = "window_lit_curtain"
				m.emission_enabled = true
				m.emission = Color(1.0, 0.72, 0.42)
				m.emission_texture = m.albedo_texture
				m.emission_energy_multiplier = 0.38
		"nets":
			m.albedo_texture = load(TEX + "gen/woven_cloth.png")
			m.uv1_scale = Vector3(4.0, 4.0, 1.0)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(1, 1, 1, 0.62)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.9
			m.backlight_enabled = true
			m.backlight = Color(0.4, 0.4, 0.38)
		"blind":
			m.roughness = 0.85
			m.metallic_specular = 0.25
			m.backlight_enabled = true
			m.backlight = Color(0.3, 0.28, 0.22)
		"room_dark":
			m.albedo_texture = _room_texture(false)
			m.roughness = 1.0
			m.metallic_specular = 0.0
		"room_lit":
			m.resource_name = "window_lit_room"
			m.albedo_texture = _room_texture(true)
			m.albedo_color = Color(0.3, 0.3, 0.3)
			m.emission_enabled = true
			m.emission_texture = m.albedo_texture
			m.emission = Color(1.0, 0.86, 0.66)
			m.emission_energy_multiplier = 1.3
			m.roughness = 1.0
		"box_leaves":
			m.vertex_color_use_as_albedo = false
			var nt := NoiseTexture2D.new()
			var nz := FastNoiseLite.new()
			nz.frequency = 0.09
			nt.noise = nz
			nt.width = 256
			nt.height = 256
			nt.seamless = true
			var grad := Gradient.new()
			grad.set_color(0, Color(0.05, 0.09, 0.03))
			grad.set_color(1, Color(0.22, 0.3, 0.1))
			nt.color_ramp = grad
			m.albedo_texture = nt
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(3, 3, 3)
			m.normal_enabled = true
			var nn := NoiseTexture2D.new()
			nn.noise = nz
			nn.as_normal_map = true
			nn.bump_strength = 6.0
			nn.seamless = true
			m.normal_texture = nn
			m.roughness = 0.75
		"fern":
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.albedo_texture = (_mat("box_leaves") as StandardMaterial3D).albedo_texture
			m.albedo_color = Color(1.35, 1.6, 1.1)
			m.roughness = 0.8
			m.backlight_enabled = true
			m.backlight = Color(0.2, 0.3, 0.08)
		"paint":
			m.roughness = 0.7
	_mats[key] = m
	return m


## Behind the curtains: a room's dark, or the glow of a lamp off to one side
## and above, falling away to the floor.
static func _room_texture(lit: bool) -> Texture2D:
	var img := Image.create(32, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 32:
			var u := x / 31.0
			var v := y / 63.0
			var c: Color
			if lit:
				var glow := exp(-pow((u - 0.68) / 0.45, 2.0) - pow((v - 0.3) / 0.5, 2.0))
				c = Color(0.25, 0.16, 0.08).lerp(Color(1.0, 0.82, 0.55), glow)
			else:
				var k := 0.03 + 0.03 * (1.0 - v) + 0.015 * sin(u * 9.0)
				c = Color(k, k * 0.96, k * 0.9)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


## Triangles grouped by material, in a window's frame or in world space.
class Geo:
	var sts := {}

	func _st(m: Material) -> SurfaceTool:
		if not sts.has(m):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			sts[m] = st
		return sts[m]

	## A point in a window's frame: across, up, out of the wall.
	static func at(q: Array, u: float, v: float, d: float) -> Vector3:
		return (q[0] as Vector3) + (q[1] as Vector3) * u + Vector3.UP * v + (q[2] as Vector3) * d

	## Four corners counter-clockwise seen from the front, with their normals, colours and uvs.
	func face(m: Material, p: Array, nrm: Array, cols: Array, uvs: Array) -> void:
		var st := _st(m)
		for i: int in [0, 2, 1, 0, 3, 2]:
			st.set_normal(nrm[i])
			st.set_color(cols[i])
			st.set_uv(uvs[i])
			st.add_vertex(p[i])

	## A flat quad in a window's frame, facing out; uv: (u0, v0, u1, v1).
	func quad(m: Material, q: Array, u0: float, v0: float, u1: float, v1: float, d: float, col: Color,
			uv := Vector4(0, 1, 1, 0)) -> void:
		var n: Vector3 = q[2]
		face(m, [at(q, u0, v0, d), at(q, u1, v0, d), at(q, u1, v1, d), at(q, u0, v1, d)], [n, n, n, n],
				[col, col, col, col], [Vector2(uv.x, uv.y), Vector2(uv.z, uv.y), Vector2(uv.z, uv.w), Vector2(uv.x, uv.w)])

	## A box in a window's frame (u across, v up, d out of the wall), without
	## its back; `shade_under`: the underside darker, as it is in the shade.
	func box(m: Material, q: Array, u0: float, u1: float, v0: float, v1: float, d0: float, d1: float, col: Color,
			shade_under := false) -> void:
		var r: Vector3 = q[1]
		var n: Vector3 = q[2]
		var under := col * (0.7 if shade_under else 0.85)
		under.a = 1.0
		var t := 1.8
		var sides := [
			[[at(q, u0, v0, d1), at(q, u1, v0, d1), at(q, u1, v1, d1), at(q, u0, v1, d1)], n, col,
				[Vector2(u0, -v0), Vector2(u1, -v0), Vector2(u1, -v1), Vector2(u0, -v1)]],
			[[at(q, u0, v1, d1), at(q, u1, v1, d1), at(q, u1, v1, d0), at(q, u0, v1, d0)], Vector3.UP, col,
				[Vector2(u0, d1), Vector2(u1, d1), Vector2(u1, d0), Vector2(u0, d0)]],
			[[at(q, u0, v0, d0), at(q, u1, v0, d0), at(q, u1, v0, d1), at(q, u0, v0, d1)], Vector3.DOWN, under,
				[Vector2(u0, d0), Vector2(u1, d0), Vector2(u1, d1), Vector2(u0, d1)]],
			[[at(q, u1, v0, d1), at(q, u1, v0, d0), at(q, u1, v1, d0), at(q, u1, v1, d1)], r, col * 0.92,
				[Vector2(d1, -v0), Vector2(d0, -v0), Vector2(d0, -v1), Vector2(d1, -v1)]],
			[[at(q, u0, v0, d0), at(q, u0, v0, d1), at(q, u0, v1, d1), at(q, u0, v1, d0)], -r, col * 0.92,
				[Vector2(d0, -v0), Vector2(d1, -v0), Vector2(d1, -v1), Vector2(d0, -v1)]],
		]
		for sd: Array in sides:
			var c: Color = sd[2]
			c.a = 1.0
			var uvs: Array = []
			for uv: Vector2 in sd[3]:
				uvs.append(uv / t)
			face(m, sd[0], [sd[1], sd[1], sd[1], sd[1]], [c, c, c, c], uvs)

	## The sloped top of a sill: from height v_front at d_front up to v_back at d_back.
	func slope(m: Material, q: Array, u0: float, u1: float, v_front: float, v_back: float, d_front: float,
			d_back: float, col: Color) -> void:
		var n: Vector3 = q[2]
		var nrm := (Vector3.UP * (d_front - d_back) + n * (v_back - v_front)).normalized()
		var a := at(q, u0, v_front, d_front)
		var b := at(q, u1, v_front, d_front)
		var c := at(q, u1, v_back, d_back)
		var d := at(q, u0, v_back, d_back)
		col.a = 1.0
		face(m, [a, b, c, d], [nrm, nrm, nrm, nrm], [col, col, col, col],
				[Vector2(u0, 0) / 1.8, Vector2(u1, 0) / 1.8, Vector2(u1, 0.1) / 1.8, Vector2(u0, 0.1) / 1.8])
		# its ends
		var e := at(q, u0, v_front - 0.001, d_back)
		var f := at(q, u1, v_front - 0.001, d_back)
		face(m, [e, a, d, d], [-(q[1] as Vector3), -(q[1] as Vector3), -(q[1] as Vector3), -(q[1] as Vector3)],
				[col, col, col, col], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.01), Vector2(0, 0.01)])
		face(m, [b, f, c, c], [q[1], q[1], q[1], q[1]],
				[col, col, col, col], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.01), Vector2(0, 0.01)])

	## A curtain panel from u0 to u1 hanging in folds at depth d. `tie`: the
	## side it is held back to (-1 left, 1 right, 0 none) at height tie_v.
	func curtain(m: Material, q: Array, u0: float, u1: float, v0: float, v1: float, d: float, col: Color,
			r: RandomNumberGenerator, tie_side := 0.0, tie_v := 0.0, amp := 0.014) -> void:
		var width := u1 - u0
		var folds := maxf(2.0, round(width / 0.11))
		var cols_n := int(folds * 4.0)
		var phase := r.randf() * TAU
		var rows: Array[float] = [v1, v0]
		if tie_side != 0.0:
			rows = [v1, lerpf(tie_v, v1, 0.5), tie_v, lerpf(v0, tie_v, 0.5), v0]
		var nq: Vector3 = q[2]
		var rq: Vector3 = q[1]
		var shade := r.randf_range(0.9, 1.05)
		var grid := []     # rows of [point, normal, colour, uv]
		for v: float in rows:
			# a tied panel pinches in towards its side at the tie
			var a0 := u0
			var a1 := u1
			if tie_side != 0.0:
				var pinch := 1.0 - 0.62 * (1.0 - clampf(absf(v - tie_v) / maxf(v1 - tie_v, 0.01), 0.0, 1.0))
				if v < tie_v:
					pinch = 1.0 - 0.62 * (1.0 - clampf((tie_v - v) / maxf(tie_v - v0, 0.01), 0.0, 1.0)) * 0.7
				if tie_side < 0.0:
					a1 = u0 + width * pinch
				else:
					a0 = u1 - width * pinch
			var row := []
			for i in cols_n + 1:
				var t := float(i) / cols_n
				var u := lerpf(a0, a1, t)
				var bunch := width / maxf(a1 - a0, 0.05)       # gathered tighter where it is pinched
				var w := sin(phase + t * folds * TAU)
				var dd := d + w * amp * minf(bunch, 2.2)
				var slope := cos(phase + t * folds * TAU) * folds * TAU / maxf(a1 - a0, 0.05) * amp * minf(bunch, 2.2)
				var nrm := (nq - rq * slope).normalized()
				var k := (0.74 + 0.26 * (0.5 + 0.5 * w)) * shade
				if v <= v0 + 0.001:
					k *= 0.9     # the hem, and dust
				var c := Color(col.r * k, col.g * k, col.b * k, col.a)
				row.append([at(q, u, v, dd), nrm, c, Vector2(u, -v)])
			grid.append(row)
		for j in grid.size() - 1:
			var top: Array = grid[j]
			var bot: Array = grid[j + 1]
			for i in cols_n:
				var cs := [bot[i], bot[i + 1], top[i + 1], top[i]]
				face(m, [cs[0][0], cs[1][0], cs[2][0], cs[3][0]], [cs[0][1], cs[1][1], cs[2][1], cs[3][1]],
						[cs[0][2], cs[1][2], cs[2][2], cs[3][2]], [cs[0][3], cs[1][3], cs[2][3], cs[3][3]])

	## A stepped plinth at a porch post's foot (world space): a base block, the
	## block round the post, a chamfered cap; scuffed dark at the bottom.
	func plinth(m: Material, at_p: Vector3, half: float, col: Color) -> void:
		var hb := half + 0.045
		var hm := half + 0.035
		var hc := half + 0.008
		_wbox(m, at_p + Vector3(-hb, 0, -hb), at_p + Vector3(hb, 0.05, hb), col * 0.62, col * 0.7)
		_wbox(m, at_p + Vector3(-hm, 0.05, -hm), at_p + Vector3(hm, 0.2, hm), col * 0.78, col * 0.9)
		# the cap: hm at 0.2 up to hc at 0.235
		var lo := [Vector3(-hm, 0, -hm), Vector3(hm, 0, -hm), Vector3(hm, 0, hm), Vector3(-hm, 0, hm)]
		var hi := [Vector3(-hc, 0, -hc), Vector3(hc, 0, -hc), Vector3(hc, 0, hc), Vector3(-hc, 0, hc)]
		var c := col * 0.95
		c.a = 1.0
		for i in 4:
			var j := (i + 1) % 4
			var a: Vector3 = at_p + lo[i] + Vector3(0, 0.2, 0)
			var b: Vector3 = at_p + lo[j] + Vector3(0, 0.2, 0)
			var cc: Vector3 = at_p + hi[j] + Vector3(0, 0.235, 0)
			var dd: Vector3 = at_p + hi[i] + Vector3(0, 0.235, 0)
			var mid := ((lo[i] as Vector3) + (lo[j] as Vector3)).normalized()
			var nrm := (mid + Vector3.UP).normalized()
			# corners clockwise round from -z: these run b,a seen from outside
			face(m, [b, a, dd, cc], [nrm, nrm, nrm, nrm], [c, c, c, c],
					[Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 0.02), Vector2(0, 0.02)])

	## An axis-aligned box in world space without its bottom, colour bottom to top.
	func _wbox(m: Material, lo: Vector3, hi: Vector3, c0: Color, c1: Color) -> void:
		c0.a = 1.0
		c1.a = 1.0
		var p := [Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(lo.x, hi.y, lo.z),
			Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z)]
		var faces := {Vector3.RIGHT: [5, 1, 2, 6], Vector3.LEFT: [0, 4, 7, 3], Vector3.UP: [7, 6, 2, 3],
			Vector3.BACK: [4, 5, 6, 7], Vector3.FORWARD: [1, 0, 3, 2]}
		for nrm: Vector3 in faces:
			var idx: Array = faces[nrm]
			var pts := []
			var cols := []
			var uvs := []
			for i: int in idx:
				var v: Vector3 = p[i]
				pts.append(v)
				cols.append(c1 if v.y >= hi.y - 0.001 else c0)
				uvs.append(Vector2(v.x + v.z, -v.y) / 1.8 if absf(nrm.y) < 0.5 else Vector2(v.x, v.z) / 1.8)
			face(m, pts, [nrm, nrm, nrm, nrm], cols, uvs)

	func commit(parent: Node3D, label: String) -> void:
		if sts.is_empty():
			return
		var mesh := ArrayMesh.new()
		for m: Material in sts:
			var st: SurfaceTool = sts[m]
			mesh = st.commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, m)
		var mi := MeshInstance3D.new()
		mi.name = label
		mi.mesh = mesh
		parent.add_child(mi)
