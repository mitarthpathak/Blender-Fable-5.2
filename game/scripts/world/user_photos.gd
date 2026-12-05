class_name UserPhotos
extends RefCounted
## The user's own photos (assets/town/textures/user/) put over the textures
## they were made to replace, once the world is built:
##
## - swap_all(): every material and decal in the scene whose albedo is one of the
##   textures in REPLACE (or has a same-named photo in user/) takes the photo
##   instead; a material's relief is then read from the photo too, so the bumps
##   sit where the photo's cracks and joints are;
## - place(): the photos that have nothing to replace (manholes, drains, a ghost
##   sign, house numbers, doormats...) laid as decals where they belong.
##
## --user-photos=off skips the lot, for before/after captures.

const USER := "res://assets/town/textures/user/"

## old texture file name -> the user's photo that replaces it
const REPLACE := {
	"asphalt_wet.png": "asphalt_aged.png",
	"clapboard_siding.png": "siding_white.png",
	"chainlink_fence.png": "chainlink_rusty.png",
	"garage_door.png": "roller_shutter.png",
	"concrete_floor_oily.png": "factory_floor_oily.png",
	"floor_tiles_beige.png": "linoleum_ward.png",
	"wood_varnished.png": "desk_wood_worn.png",
	"room_wall_diff.png": "wall_peeling_paint.png",
	"puddle.png": "puddle_concrete.png",
	"tyre_marks.png": "tyre_marks_straight.png",
	"mud_ground.png": "lawn_dead.png",
	"steel_door.png": "door_wood_weathered.png",
	"fallen_leaves_ground.png": "leaf_litter.png",
}
## material name -> the user's photo (materials whose texture is not a file of their own)
const BY_MATERIAL := {
	"door": "door_wood_weathered.png", "lawn_dead": "lawn_dead.png",
	"wood_weathered": "pallet_wood.png",
}
## photos whose old texture held other things (an atlas): never swapped by name
const NOT_BY_NAME := ["leaf_atlas.png", "house_numbers.png", "leaf_litter.png"]


static func enabled() -> bool:
	return not ("--user-photos=off" in OS.get_cmdline_user_args())


static var _small := {}
## A decal's copy of a photo, at most 512 wide: decal textures share one atlas,
## and full-size photos made it bigger than the memory there is.
static func small(file: String) -> Texture2D:
	if _small.has(file):
		return _small[file]
	var t := photo(file)
	if t == null:
		return null
	var img := t.get_image()
	if img == null:
		return t
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	if img.has_mipmaps():
		img.clear_mipmaps()
	if img.get_width() > 512:
		img.resize(512, 512 * img.get_height() / img.get_width(), Image.INTERPOLATE_BILINEAR)
	img.generate_mipmaps()
	var out := ImageTexture.create_from_image(img)
	_small[file] = out
	return out


static func photo(file: String) -> Texture2D:
	if not ResourceLoader.exists(USER + file):
		return null
	return load(USER + file)


## The photo that replaces texture `t`, or null.
static func _for(t: Texture2D) -> Texture2D:
	if t == null or t.resource_path == "" or t.resource_path.begins_with(USER):
		return null
	var name := t.resource_path.get_file()
	if REPLACE.has(name):
		return photo(REPLACE[name])
	if name in NOT_BY_NAME:
		return null
	return photo(name)


static func swap_all(root: Node) -> Dictionary:
	var out := {"materials": 0, "decals": 0}
	if not enabled():
		return out
	var seen := {}
	for n in root.find_children("*", "", true, false):
		if n is Decal:
			var d := n as Decal
			var p := _for(d.texture_albedo)
			if p != null:
				d.texture_albedo = small(p.resource_path.get_file())
				d.texture_normal = null
				out["decals"] += 1
		elif n is GeometryInstance3D:
			var lname := String(n.name).to_lower()
			if n is MeshInstance3D and ("drum" in lname or "barrel" in lname):
				(n as MeshInstance3D).material_override = _solid("drum_rusty.png", 0.75)
				out["drums"] = out.get("drums", 0) + 1
				continue
			var mats: Array = []
			var gi := n as GeometryInstance3D
			mats.append(gi.material_override)
			if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
				var mi := n as MeshInstance3D
				for s in mi.mesh.get_surface_count():
					mats.append(mi.get_surface_override_material(s))
					mats.append(mi.mesh.surface_get_material(s))
			elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null and (n as MultiMeshInstance3D).multimesh.mesh != null:
				var mm := (n as MultiMeshInstance3D).multimesh.mesh
				for s in mm.get_surface_count():
					mats.append(mm.surface_get_material(s))
			for m in mats:
				if m is BaseMaterial3D and not seen.has(m):
					seen[m] = true
					if _swap(m):
						out["materials"] += 1
	return out


static func _swap(m: BaseMaterial3D) -> bool:
	var p := _for(m.albedo_texture)
	if p == null and BY_MATERIAL.has(m.resource_name):
		p = photo(BY_MATERIAL[m.resource_name])
	if p == null:
		return false
	m.albedo_texture = p
	if m.normal_enabled and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		m.normal_texture = PhotoTextures.bump_normal(p, 3.0)
		if m is ORMMaterial3D:
			(m as ORMMaterial3D).orm_texture = null
		else:
			m.roughness_texture = null
	return true


## --dump-materials: every material in the scene, its name and albedo file, once.
static func dump(root: Node) -> void:
	var seen := {}
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as BaseMaterial3D
			if m == null:
				continue
			var key := "%s | %s" % [m.resource_name, m.albedo_texture.resource_path if m.albedo_texture else "-"]
			if not seen.has(key):
				seen[key] = mi.name
	for k in seen:
		print("MAT ", k, " | ", seen[k])


# --- Photos laid where nothing had them -------------------------------------------------------------

## Manhole covers on Ashgrove and Mill Road (x, z).
const MANHOLES := [Vector2(-6.2, 14.9), Vector2(18.4, 13.5), Vector2(3.4, 36.0)]
## The mill's facade above the docks: where the old painted name has faded out.
const GHOST_SIGN := Vector3(1.0, 5.6, 136.95)


static func place(wp: WorldPass) -> Dictionary:
	var st := {}
	if not enabled():
		return st
	var rng := RandomNumberGenerator.new()
	rng.seed = 59
	var root := Node3D.new()
	root.name = "UserPhotoDecals"
	wp.add_child(root)
	var re := RoadEdges
	# the road: potholes, patched repairs, sealer runs, puddles, manholes, paint
	for h: Vector3 in re.POTHOLES:
		_ground_decal(wp, root, "pothole.png", h.x, h.y, h.z * 2.6, h.z * 2.6, rng.randf() * TAU, 1.0)
	for r: Rect2 in re.PATCHES:
		var c := r.get_center()
		var ang := 0.0 if r.size.x >= r.size.y else PI * 0.5
		_ground_decal(wp, root, "asphalt_patch.png", c.x, c.y, maxf(r.size.x, r.size.y) * 1.05, minf(r.size.x, r.size.y) * 1.1, ang, 0.95)
	for x: float in re.SEALER_X:
		for z in [11.4, 13.0, 14.6, 16.2]:
			_ground_decal(wp, root, "crack_sealer.png", x + rng.randf_range(-0.2, 0.2), z, 1.7, 1.1, PI * 0.5 + rng.randf_range(-0.2, 0.2), 0.9)
	for p: Vector3 in re.PUDDLES:
		_ground_decal(wp, root, "puddle_concrete.png", p.x, p.y, p.z * 2.4, p.z * 1.6, rng.randf() * TAU, 0.9)
	for m: Vector2 in MANHOLES:
		_ground_decal(wp, root, "manhole_cover.png", m.x, m.y, 0.95, 0.95, rng.randf() * TAU, 1.0)
	var x := -28.0
	while x < 40.0:
		if x < -1.5 or x > 8.5:
			_ground_decal(wp, root, "road_paint_yellow.png", x, re.CENTRE_Z, 2.6, 0.55, 0.0, 0.8)
		x += 2.6
	# the gutters: a drain every so often, leaves and wet between
	var n := 0
	for k: Array in wp._kerb_segments():
		var a: Vector3 = k[0]
		var b: Vector3 = k[1]
		var out: Vector3 = k[2]
		var len := (b - a).length()
		if len < 0.15:
			continue
		var along := (b - a) / len
		# the kerb's face: the user's weathered curb
		var face := (a + b) * 0.5 + Vector3.UP * 0.08
		var kd := _decal(wp, "curb_concrete.png", face, -out, len + 0.05, 0.22, 0.3, Color.WHITE, Vector3.UP, 40.0)
		kd.sorting_offset = 1.0
		if rng.randf() > len / 5.0:
			continue
		var s := len * 0.5
		if true:
			var at := a + along * s + out * 0.35
			var file := "storm_drain.png" if n % 5 == 0 else ("gutter_leaves.png" if n % 2 == 0 else "gutter_wet.png")
			var w := 1.0 if file == "storm_drain.png" else 2.0
			var g := wp.ground_y(at.x, at.z)
			_decal(wp, file, Vector3(at.x, g, at.z), Vector3.DOWN, w, w * 0.6, 0.6, Color.WHITE, out, 45.0)
			n += 1
	st["gutters"] = n
	# the houses: numbers, mats, screens on the doors, mailboxes, paths worn in the lawns
	var plaque := 0
	for p: Dictionary in HouseFronts.PORCHES:
		var span: Vector2 = p["x"]
		var mid := (span.x + span.y) * 0.5
		var wall: float = p["wall"]
		var front: float = p["front"]
		if p["house"] != "House":
			var nd := _decal(wp, "house_numbers.png", Vector3(mid + 0.75, 1.65, wall), Vector3.FORWARD, 0.24, 0.26, 0.2)
			nd.texture_albedo = _plaque([0, 2, 3][plaque % 3])     # 12, 16, 18: 14 is the player's own
			plaque += 1
			_decal(wp, "doormat.png", Vector3(mid, float(p["deck"]) + 0.01, wall + 0.45), Vector3.DOWN, 0.9, 0.6, 0.2)
			_quad(root, "window_screen.png", Vector3(mid, float(p["deck"]) + 1.02, wall + 0.06), Basis.IDENTITY, Vector2(0.9, 2.0))
		_ground_decal(wp, root, "lawn_path.png", mid, front + 2.6, 1.1, 3.4, PI * 0.5, 0.9)
		_mailbox(wp, root, Vector3(span.x - 0.6, 0.0, front + 4.6))
	_mailbox(wp, root, Vector3(0.4, 0.0, 7.9))
	_decal(wp, "doormat.png", Vector3(1.775, 0.03, 0.70), Vector3.DOWN, 0.86, 0.56, 0.2)
	# the mill: its faded name, weeds along the facade, the reversing marks
	_decal(wp, "ghost_sign_mill.png", GHOST_SIGN, Vector3.BACK, 9.0, 6.0, 0.6, Color(1, 1, 1, 0.4), Vector3.UP, 120.0)
	for i in 8:
		var wx := -14.0 + i * 3.4 + rng.randf_range(-0.6, 0.6)
		if absf(wx - MillBay.BAY_X) < 2.6 or absf(wx - 6.0) < 1.6:
			continue
		_quad(root, "yard_edge_weeds.png", Vector3(wx, MillBay.Y_YARD + 0.42, MillBay.APRON_Z - 0.06), Basis(Vector3.UP, PI), Vector2(1.4, 0.93))
	_decal(wp, "tyre_marks_reverse.png", Vector3(2.0, MillBay.Y_YARD, 129.0), Vector3.DOWN, 5.0, 3.3, 0.6, Color(1, 1, 1, 0.7), Vector3(0.4, 0, 1), 60.0)
	for mx in [-12.0, -7.5, 16.5]:
		_decal(wp, "moss_patch.png", Vector3(mx, MillBay.Y_YARD, MillBay.APRON_Z - 0.5), Vector3.DOWN, 0.9, 0.9, 0.4)
	_decal(wp, "oil_stain_patch.png", Vector3(-3.0, MillBay.Y_YARD, 127.0), Vector3.DOWN, 1.6, 1.6, 0.6)
	_tree_bits(wp, root, rng)
	st["decals"] = root.get_child_count()
	return st


static func _ground_decal(wp: WorldPass, root: Node3D, file: String, x: float, z: float, w: float, h: float, ang: float, alpha: float) -> void:
	var g := wp.ground_y(x, z)
	var up := Vector3(sin(ang), 0, -cos(ang))
	var d := _decal(wp, file, Vector3(x, g, z), Vector3.DOWN, w, h, 0.6, Color(1, 1, 1, alpha), up, 50.0)
	d.sorting_offset = 2.0


static var _cuts := {}
static func _cut(path: String) -> StandardMaterial3D:
	if _cuts.has(path):
		return _cuts[path]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	_cuts[path] = m
	return m


## A rusty tin mailbox on a post.
static func _mailbox(wp: WorldPass, root: Node3D, at: Vector3) -> void:
	var g := wp.ground_y(at.x, at.z)
	var post := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.09, 1.05, 0.09)
	post.mesh = pm
	post.position = Vector3(at.x, g + 0.52, at.z)
	post.material_override = _solid("pallet_wood.png", 0.9)
	root.add_child(post)
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.24, 0.24, 0.48)
	box.mesh = bm
	box.position = Vector3(at.x, g + 1.15, at.z)
	box.rotation.y = 0.04
	box.material_override = _solid("mailbox_rusty.png", 0.7)
	root.add_child(box)


static func _solid(file: String, rough: float) -> StandardMaterial3D:
	var key := "s|" + file
	if _cuts.has(key):
		return _cuts[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(USER + file)
	m.roughness = rough
	m.normal_enabled = true
	m.normal_texture = PhotoTextures.bump_normal(m.albedo_texture, 2.0)
	_cuts[key] = m
	return m


static func _quad(root: Node3D, file: String, at: Vector3, basis: Basis, size: Vector2) -> void:
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _cut(USER + file)
	mi.transform = Transform3D(basis, at)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## The fallen tree's stump: the user's ring-cut top, bracket fungus, and leaves
## blown round the street; bare trees standing back along the mill road.
static func _tree_bits(wp: WorldPass, root: Node3D, rng: RandomNumberGenerator) -> void:
	var stump := wp.town.find_child("fallen_tree_stump", true, false) as Node3D
	if stump != null:
		var s0 := stump.global_position
		var top := Vector3(s0.x, -0.45 - 0.1 + 0.9, s0.z)
		_decal(wp, "stump_top.png", top + Vector3.UP * 0.05, Vector3.DOWN, 0.72, 0.72, 0.3)
		for i in 3:
			var a := rng.randf() * TAU
			var dir := Vector3(cos(a), 0, sin(a))
			_quad(root, "bracket_fungus.png", Vector3(s0.x, rng.randf_range(-0.3, 0.1), s0.z) + dir * 0.36,
					Basis.looking_at(-dir), Vector2(0.26, 0.26))
	# leaves from the atlas (2 x 2) scattered on the sidewalks and porches
	var leaf_mat := []
	for c in 4:
		var m := _cut(USER + "leaf_atlas.png").duplicate() as StandardMaterial3D
		m.uv1_scale = Vector3(0.5, 0.5, 1)
		m.uv1_offset = Vector3((c % 2) * 0.5, (c / 2) * 0.5, 0)
		leaf_mat.append(m)
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	q.orientation = PlaneMesh.FACE_Y
	for i in 160:
		var x := rng.randf_range(-30.0, 40.0)
		var z := rng.randf_range(0.0, 30.0)
		var y := wp.ground_y(x, z)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = leaf_mat[i % 4]
		mi.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25)), Vector3(x, y + 0.012, z))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	# bare trees back from the mill road, both sides
	for i in 10:
		var side := -1.0 if i % 2 == 0 else 1.0
		var z := 52.0 + i * 6.5 + rng.randf_range(-2, 2)
		var x := 4.0 + side * rng.randf_range(14.0, 22.0)
		var y := wp.ground_y(x, z)
		var h := rng.randf_range(8.0, 11.0)
		_quad(root, "bare_branches.png", Vector3(x, y + h * 0.5 - 0.2, z), Basis(Vector3.UP, PI * 0.5 * side), Vector2(h / 1.5, h))


static func _decal(wp: WorldPass, file: String, at: Vector3, into: Vector3, w: float, h: float, depth := 0.5,
		tint := Color.WHITE, up := Vector3.UP, fade := 60.0) -> Decal:
	var d := wp.decal(USER + file, at, into, w, h, depth, tint, up, fade)
	d.texture_albedo = small(file)
	return d


## One plaque of the four in house_numbers.png (12, 14, 16, 18, left to right).
static func _plaque(i: int) -> Texture2D:
	var key := "plaque_%d" % i
	if _small.has(key):
		return _small[key]
	var src := photo("house_numbers.png")
	if src == null:
		return null
	var img := src.get_image().duplicate() as Image
	if img.is_compressed():
		img.decompress()
	if img.has_mipmaps():
		img.clear_mipmaps()
	var w := img.get_width()
	var h := img.get_height()
	var x0 := int(w * 0.015)
	var cw := int((w * 0.97) / 4.0)
	var region := img.get_region(Rect2i(x0 + cw * i, int(h * 0.28), cw, int(h * 0.45)))
	if region.get_width() > 256:
		region.resize(256, 256 * region.get_height() / region.get_width(), Image.INTERPOLATE_BILINEAR)
	region.generate_mipmaps()
	var t := ImageTexture.create_from_image(region)
	_small[key] = t
	return t
