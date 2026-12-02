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
## apply_town() puts them on the town: the roads, the house siding, the tyres.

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


## A tiny ORM map: no occlusion, the given roughness, no metal. ORMMaterial3D
## takes roughness and metallic from its map only, never from its sliders.
static func flat_orm(roughness: float) -> Texture2D:
	var key := "o|%.2f" % roughness
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
	img.fill(Color(1.0, roughness, 0.0))
	var out := ImageTexture.create_from_image(img)
	_cache[key] = out
	return out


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
	return {"materials": done.size()}
