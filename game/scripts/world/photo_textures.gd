class_name PhotoTextures
extends RefCounted
## The photo textures made for the game (assets/town/textures/gen/) and what
## the engine makes from them at load:
##
## - bump_normal(): a normal map read from a photo's brightness (the mortar and
##   the tile joints sink, the brick and the boards stand up), so a new photo is
##   never lit by an old normal map whose bumps are somewhere else;
## - gray(): a grey copy, for surfaces whose colour comes from their vertex tint
##   (the houses' siding is one material, painted a different colour per house);
## - atlas_card(): a material showing one cell of an atlas (papers, posters).
##
## apply_town() and apply_house() put them on the town and on the player's house;
## card() hangs one on a wall (graffiti, cobwebs, a breaker panel, a door);
## weed_cards() plants clumps of weeds from the weed atlas.

const GEN := "res://assets/town/textures/gen/"

static var _cache := {}


static func tex(file: String) -> Texture2D:
	return load(GEN + file) as Texture2D


## An image from a texture, decompressed, mipmaps dropped, at most `size` wide.
static func _image(t: Texture2D, size: int) -> Image:
	var img := t.get_image()
	if img == null:
		return null
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	if img.has_mipmaps():
		img.clear_mipmaps()
	if img.get_width() > size:
		img.resize(size, size * img.get_height() / img.get_width(), Image.INTERPOLATE_BILINEAR)
	return img


static func bump_normal(t: Texture2D, strength := 3.0, size := 1024) -> Texture2D:
	if t == null:
		return null
	var key := "n|%s|%s" % [t.resource_path, strength]
	if _cache.has(key):
		return _cache[key]
	var img := _image(t, size)
	if img == null:
		return null
	img.convert(Image.FORMAT_L8)
	img.convert(Image.FORMAT_RGBA8)
	img.bump_map_to_normal_map(strength)
	img.generate_mipmaps()
	var out := ImageTexture.create_from_image(img)
	_cache[key] = out
	return out


static func gray(t: Texture2D, size := 2048) -> Texture2D:
	var key := "g|%s" % t.resource_path
	if _cache.has(key):
		return _cache[key]
	var img := _image(t, size)
	img.convert(Image.FORMAT_L8)
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	var out := ImageTexture.create_from_image(img)
	_cache[key] = out
	return out


## A material showing cell `cell` of a `grid` x `grid` atlas; alpha-cut if `cutout`.
static func atlas_card(file: String, grid: int, cell: int, cutout: bool) -> StandardMaterial3D:
	var key := "a|%s|%d|%d" % [file, grid, cell]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(file)
	m.uv1_scale = Vector3(1.0 / grid, 1.0 / grid, 1.0)
	m.uv1_offset = Vector3(float(cell % grid) / grid, float(cell / grid) / grid, 0.0)
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if cutout:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m


## The town's own materials, with the new photos: wet asphalt on the roads,
## clapboards on the houses (grey, so each house keeps its paint colour).
static func apply_town(town: Node3D) -> Dictionary:
	var done := {}
	var asphalt := tex("asphalt_wet.png")
	var siding := tex("clapboard_siding.png")
	if UserPhotos.enabled() and UserPhotos.photo("siding_white.png") != null:
		siding = UserPhotos.photo("siding_white.png")   # the user's photo (user_photos.gd)
	for mi in town.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s) as BaseMaterial3D
			if m == null or done.has(m):
				continue
			match m.resource_name:
				"road":
					m.albedo_texture = asphalt
					m.normal_texture = bump_normal(asphalt, 3.0)
					done[m] = "road"
				"siding":
					m.albedo_texture = gray(siding)
					m.normal_texture = bump_normal(siding, 4.0)
					done[m] = "siding"
				_:
					if TOWN_SWAPS.has(m.resource_name):
						var sw: Array = TOWN_SWAPS[m.resource_name]
						swap(m, sw[0], sw[1])
						done[m] = m.resource_name
	return {"materials": done.size()}


## Town materials taking a photo: material -> [photo, roughness].
const TOWN_SWAPS := {
	"roof_shingle": ["roof_shingles.png", 0.85], "brick": ["house_brick_red.png", 0.85],
	"porch_deck": ["porch_boards.png", 0.8], "sidewalk": ["sidewalk_slabs.png", 0.85],
	"chainlink": ["chainlink_fence.png", 0.6],
}
## The player's house, inside and out: material -> [photo, roughness].
const HOUSE_SWAPS := {
	"m_wall_living": ["wallpaper_floral.png", 0.9], "m_wall_hall": ["wallpaper_floral.png", 0.9],
	"m_wall_bedroom": ["wallpaper_stripes.png", 0.9], "m_wall_landing": ["wallpaper_stripes.png", 0.9],
	"m_floor_living": ["hardwood_floor.png", 0.5], "m_floor_hall": ["hardwood_floor.png", 0.5],
	"m_floor_bedroom": ["carpet_worn.png", 0.95], "m_floor_landing": ["carpet_worn.png", 0.95],
	"m_floor_kitchen": ["kitchen_lino.png", 0.45], "m_floor_bathroom": ["bathroom_tiles.png", 0.4],
	"m_tile_bathroom": ["bathroom_tiles.png", 0.35], "m_ceiling": ["ceiling_plaster.png", 0.92],
	"m_ext_clapboard": ["clapboard_siding.png", 0.85], "m_roof": ["roof_shingles.png", 0.85],
	"m_porch_boards": ["porch_boards.png", 0.8], "m_ext_brick": ["house_brick_red.png", 0.85],
	"m_ground_road": ["asphalt_wet.png", 0.6], "m_ground_dirt": ["mud_ground.png", 0.9],
}


## A material's colour and relief from a photo; its old roughness map goes
## (its pattern would no longer match), a flat roughness instead.
static func swap(m: BaseMaterial3D, file: String, roughness: float) -> void:
	var t := tex(file)
	if t == null:
		return
	m.albedo_texture = t
	m.normal_enabled = true
	m.normal_texture = bump_normal(t, 3.0)
	if m is ORMMaterial3D:
		(m as ORMMaterial3D).orm_texture = null
	else:
		m.roughness_texture = null
		m.metallic_texture = null
	m.roughness = roughness
	m.metallic = 0.0


static func apply_house(house: Node) -> int:
	var done := {}
	if house == null:
		return 0
	for mi in house.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var m := (mi as MeshInstance3D).get_active_material(s) as BaseMaterial3D
			if m == null or done.has(m) or not HOUSE_SWAPS.has(m.resource_name):
				continue
			var sw: Array = HOUSE_SWAPS[m.resource_name]
			swap(m, sw[0], sw[1])
			done[m] = true
	return done.size()


## A photo (or one cell of an atlas) on a flat card, facing +z of `basis`.
static func card(parent: Node3D, file: String, at: Vector3, basis: Basis, size: Vector2, grid := 1, cell := 0, cutout := true) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	var m := atlas_card(file, grid, cell, cutout)
	mi.material_override = m
	mi.transform = Transform3D(basis, at)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Cobwebs in the top corners of a room (x0, z0, x1, z1 at floor y, ceiling top):
## a card flat on one wall, its web in the corner it touches.
static func cobwebs(parent: Node3D, x0: float, z0: float, x1: float, z1: float, top: float, rng: RandomNumberGenerator, count := 2) -> void:
	var corners := [Vector3(x0, top, z0), Vector3(x1, top, z0), Vector3(x0, top, z1), Vector3(x1, top, z1)]
	corners.shuffle()
	for i in mini(count, 4):
		var c: Vector3 = corners[i]
		var on_x := rng.randf() < 0.5          # which of the two walls the card lies on
		var n := Vector3(1 if c.x == x0 else -1, 0, 0) if on_x else Vector3(0, 0, 1 if c.z == z0 else -1)
		var along := Vector3(0, 0, 1 if c.z == z0 else -1) if on_x else Vector3(1 if c.x == x0 else -1, 0, 0)
		var s := rng.randf_range(0.7, 1.1)
		var b := Basis(Vector3.UP, atan2(n.x, n.z))
		var right := b * Vector3.RIGHT
		var web_left := along.dot(right) > 0.0       # the room opens to the card's right: the web is on its left
		card(parent, "cobwebs_atlas.png", c + along * (s * 0.5) + Vector3(0, -s * 0.5, 0) + n * 0.012, b, Vector2(s, s), 2, 0 if web_left else 1)


static var _weed_mesh: ArrayMesh


## Clumps of weeds from the weed atlas, on crossed cards, at `xforms` (their
## origins; size and turn are chosen here).
static func weed_cards(parent: Node3D, points: Array, rng: RandomNumberGenerator, label: String, size := 0.55) -> int:
	if points.is_empty():
		return 0
	if _weed_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q in 2:
			var a := Vector3(-0.5, 0, 0) if q == 0 else Vector3(0, 0, -0.5)
			var b := -a
			var up := Vector3(0, 1, 0)
			var pts := [a, b, b + up, a + up]
			var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3(0, 0, 1) if q == 0 else Vector3(1, 0, 0))
				st.set_uv(uvs[k])
				st.add_vertex(pts[k])
		_weed_mesh = st.commit()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _weed_mesh
	mm.instance_count = points.size()
	for i in points.size():
		var p: Vector3 = points[i] if points[i] is Vector3 else (points[i] as Transform3D).origin
		var sc := size * rng.randf_range(0.7, 1.35)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), p - Vector3(0, 0.02, 0)))
		mm.set_instance_custom_data(i, Color(float(rng.randi_range(0, 15)) / 16.0, rng.randf(), rng.randf(), 0))
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/world/shaders/atlas_weed.gdshader")
	mat.set_shader_parameter("weed_tex", tex("weeds_atlas.png"))
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 55.0
	parent.add_child(node)
	return points.size()
