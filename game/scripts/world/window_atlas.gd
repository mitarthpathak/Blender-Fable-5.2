class_name WindowAtlas
extends RefCounted
## The town houses' windows, from the window photos (assets/town/textures/gen/):
##
## - the lit windows (the panes next to the town's "lit_window*" lights): a curtain, a blind or lace lit from
##   inside, one cell of lit_windows_atlas.png at random;
## - the other panes: curtains and blinds, a cracked pane or a bare dark room,
##   from house_windows_day_atlas.png;
## - the ground-floor windows of the shut shops (the buildings with a "closed"
##   sign), wide ones: a dusty display, papered glass or a pulled blind, from
##   shop_windows_atlas.png;
## - window-sized plywood boards on the houses: boarded_window.png.
##
## The sash windows of the Ashgrove houses near the player (HouseFronts.KIT)
## get no card: house_fronts.gd hangs real curtains behind their glass.
##
## The atlases show whole windows, frame and siding included; only the pane
## inside the frame (or the board inside it) goes on the model's pane, which
## has its own frame. Each pane gets a card a few millimetres in front of it,
## made from the pane's own corners; the model is left as it was.

const GEN := "res://assets/town/textures/gen/"
## The pane inside one cell of the two window atlases (cell-local, 0..1).
const PANE := Rect2(0.29, 0.12, 0.43, 0.68)
## The display window inside one cell of shop_windows_atlas.png, and the cells
## to use (the third has its own CLOSED sign; the shops have theirs).
const SHOP := Rect2(0.06, 0.2, 0.88, 0.56)
const SHOP_CELLS := [0, 1, 3]
## The boards inside the frame of boarded_window.png.
const BOARDS := Rect2(0.13, 0.1, 0.75, 0.83)

static var _mats := {}


static func apply(town: Node3D) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7311
	var got := {"lit": 0, "day": 0, "boarded": 0, "shop": 0, "kit": 0}
	HouseFronts.windows.clear()
	var lamps: Array[Vector3] = []
	for l in town.find_children("lit_window*", "Light3D", true, false):
		lamps.append((l as Node3D).global_position if l.is_inside_tree() else (l as Node3D).position)
	for node in town.find_children("house_*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var cards := {}   # kind -> SurfaceTool
		var shop := false
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m and m.resource_name == "sign_closed_store":
				shop = true
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			var kind := ""
			match m.resource_name if m else "":
				"window_glass": kind = "day"
				"plywood": kind = "boarded"
				"glass_dirty": kind = "shop" if shop else ""   # only a shut shop's display glass
			if kind == "":
				continue
			var quads := _quads(mi.mesh.surface_get_arrays(s))
			# the panes of one window (its two sashes), or the planks over it, as one
			quads = _gather(quads)
			for q: Array in quads:
				var size: Vector2 = q[3]
				if not _fits(kind, size):
					continue
				var here := kind
				if kind != "boarded":
					# a wide pane low on a shut shop is its display window; a pane by
					# a lit window's lamp is lit; the rest are plain windows
					var at: Vector3 = mi.global_transform * (q[0] as Vector3) if mi.is_inside_tree() else q[0]
					here = "day"
					if shop and size.x >= 1.8 and (q[0] as Vector3).y < 3.0:
						here = "shop"
					elif kind == "shop":
						continue
					else:
						for lp in lamps:
							if lp.distance_to(at) < 2.6:
								here = "lit"
				if here in ["day", "lit"] and HouseFronts.wants(mi, size):
					# Ashgrove's houses: real curtains behind the glass instead (house_fronts.gd)
					HouseFronts.windows.append([mi, q, here])
					got["kit"] += 1
					continue
				if not cards.has(here):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					cards[here] = st
				var uv := BOARDS
				if here == "shop":
					var cell: int = SHOP_CELLS[rng.randi() % SHOP_CELLS.size()]
					uv = Rect2((SHOP.position + Vector2(cell % 2, cell / 2)) * 0.5, SHOP.size * 0.5)
				elif here != "boarded":
					uv = Rect2((PANE.position + Vector2(rng.randi_range(0, 1), rng.randi_range(0, 1))) * 0.5, PANE.size * 0.5)
				_card(cards[here], q, uv, 0.012 if here == "boarded" else 0.004)
				got[here] += 1
		for kind: String in cards:
			var card := MeshInstance3D.new()
			card.name = "WindowPhotos_" + kind
			card.mesh = (cards[kind] as SurfaceTool).commit()
			card.material_override = _material(kind)
			card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(card)
	return got


## Faces that touch, side by side in one wall (a window's two sashes, the
## planks nailed over it), gathered into one face the size of all of them, in
## front of the frontmost: one photo covers the whole window.
static func _gather(quads: Array) -> Array:
	var groups := []   # [n, right, plane, lo, hi]
	for q: Array in quads:
		var n: Vector3 = q[2]
		var r: Vector3 = q[1]
		var c: Vector3 = q[0]
		var half: Vector2 = q[3] * 0.5
		var at := Vector2(c.dot(r), c.y)
		var plane := c.dot(n)
		var into = null
		for g: Array in groups:
			if (g[0] as Vector3).dot(n) > 0.95 and absf(float(g[2]) - plane) < 0.12 \
					and at.x + half.x > g[3].x - 0.15 and at.x - half.x < g[4].x + 0.15 \
					and at.y + half.y > g[3].y - 0.15 and at.y - half.y < g[4].y + 0.15:
				into = g
				break
		if into == null:
			groups.append([n, r, plane, at - half, at + half])
		else:
			into[2] = maxf(float(into[2]), plane)
			into[3] = (into[3] as Vector2).min(at - half)
			into[4] = (into[4] as Vector2).max(at + half)
	var out := []
	for g: Array in groups:
		var c2: Vector2 = (g[3] + g[4]) * 0.5
		out.append([(g[1] as Vector3) * c2.x + Vector3.UP * c2.y + (g[0] as Vector3) * float(g[2]), g[1], g[0], g[4] - g[3]])
	return out


## Only window-sized, upright faces: no sills, no thin edges, no porch skirting.
static func _fits(kind: String, size: Vector2) -> bool:
	if kind == "boarded":
		return size.x > 0.55 and size.x < 3.0 and size.y > 0.7 and size.y < 2.4 and size.x / size.y > 0.4 and size.x / size.y < 2.6
	return size.x > 0.25 and size.x < 3.2 and size.y > 0.3 and size.y < 2.6


## The upright quads of a surface: [centre, right, normal, size (width, height)].
## Triangles that come in coplanar pairs sharing an edge, as exported quads do.
static func _quads(arrays: Array) -> Array:
	var out := []
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if idx.is_empty():
		for i in v.size():
			idx.append(i)
	var t := 0
	while t + 5 < idx.size():
		var a := [idx[t], idx[t + 1], idx[t + 2]]
		var b := [idx[t + 3], idx[t + 4], idx[t + 5]]
		var shared := 0
		for i: int in b:
			if a.has(i) or _near(v, a, i):
				shared += 1
		if shared != 2:
			t += 3
			continue
		var n := nrm[a[0]] if not nrm.is_empty() else (v[a[1]] - v[a[0]]).cross(v[a[2]] - v[a[0]]).normalized()
		n = n.normalized()
		t += 6
		if absf(n.y) > 0.25:
			continue
		n.y = 0.0
		n = n.normalized()
		var right := Vector3.UP.cross(n).normalized()
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		var pts: Array = a + b
		var plane := 0.0
		for i: int in pts:
			var p := Vector2(v[i].dot(right), v[i].y)
			lo = lo.min(p)
			hi = hi.max(p)
			plane += v[i].dot(n) / 6.0
		var c := (lo + hi) * 0.5
		out.append([right * c.x + Vector3.UP * c.y + n * plane, right, n, hi - lo])
	return out


static func _near(v: PackedVector3Array, tri: Array, i: int) -> bool:
	for j: int in tri:
		if v[j].distance_squared_to(v[i]) < 1e-8:
			return true
	return false


## `out`: how far in front of the face.
static func _card(st: SurfaceTool, q: Array, uv: Rect2, out := 0.004) -> void:
	var c: Vector3 = q[0] + (q[2] as Vector3) * out
	var r: Vector3 = (q[1] as Vector3) * ((q[3] as Vector2).x * 0.5)
	var u := Vector3.UP * ((q[3] as Vector2).y * 0.5)
	var corners := [c - r - u, c + r - u, c + r + u, c - r + u]
	var uvs := [uv.position + Vector2(0, uv.size.y), uv.end, uv.position + Vector2(uv.size.x, 0), uv.position]
	for k: int in [0, 2, 1, 0, 3, 2]:   # clockwise, as Godot faces front
		st.set_normal(q[2])
		st.set_uv(uvs[k])
		st.add_vertex(corners[k])


static func _material(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var m := StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	match kind:
		"lit":
			# named so the lighting presets scale its glow with the other lit windows
			m.resource_name = "window_lit_photo"
			var t := load(GEN + "lit_windows_atlas.png") as Texture2D
			# mostly its own glow (the presets dim it by day, when the dim photo
			# shows); the window's lamp hangs a few cm outside the pane
			m.albedo_texture = t
			m.albedo_color = Color(0.3, 0.3, 0.3)
			m.metallic_specular = 0.0
			m.emission_enabled = true
			m.emission_texture = t
			m.emission = Color(1.0, 0.94, 0.86)   # the photo holds the lamp's colour
			m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY   # (ADD would wash it white)
			m.emission_energy_multiplier = 1.6
			m.roughness = 1.0
		"day":
			m.resource_name = "window_day_photo"
			m.albedo_texture = load(GEN + "house_windows_day_atlas.png")
			m.albedo_color = Color(0.82, 0.82, 0.82)
			m.roughness = 0.42
			m.metallic_specular = 0.35
		"shop":
			m.resource_name = "shop_window_photo"
			m.albedo_texture = load(GEN + "shop_windows_atlas.png")
			m.albedo_color = Color(0.85, 0.85, 0.85)
			m.roughness = 0.5
			m.metallic_specular = 0.35
		"boarded":
			m.resource_name = "boarded_photo"
			var t := load(GEN + "boarded_window.png") as Texture2D
			m.albedo_texture = t
			m.normal_enabled = true
			m.normal_texture = PhotoTextures.bump_normal(t, 4.0)
			m.roughness = 0.9
	_mats[kind] = m
	return m
