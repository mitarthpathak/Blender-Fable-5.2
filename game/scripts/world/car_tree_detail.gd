class_name CarTreeDetail
extends Node3D
## Close-up detail on the cars and the trees, built in code at load
## (WorldPass.build calls attach). Shaders are in scripts/world/shaders/.
##
## Cars: paint that has stood out through the autumn (car_paint.gdshader):
## metallic paint under a clear coat, the tops sun-bleached and chalky, rust
## from the sills and arches up with blistered paint round it, dust on the
## tops and wash lines down the sides, mud thrown up the lower body, rain
## beads where the coat still sheds water. Windows with a grime film and rain
## running down them; mud-caked, sun-greyed tyres; a soft contact shadow under
## each car so it sits on the road instead of floating over it; mud sprayed up
## round the wheels.
##
## Trees: bark with moss on the damp side and at the foot, lichen crusts, wet
## dark crevices and a finer grain (bark.gdshader); the crowns, twigs and the
## last dead leaves moving in the wind; bracket fungus on the trunks; fallen
## branches and a ring of leaf litter under each tree.
##
## Photo textures (bark, moss, lichen, rust, grime, mud spray, dead leaves,
## twigs) are in assets/town/textures/gen/; the fbm noise and the rain-bead
## normal map are generated here.

const SH := "res://scripts/world/shaders/"
const TEX := "res://assets/town/textures/"
const GEN := "res://assets/town/textures/gen/"      # photo textures made for this pass
## How long each car has stood: 0 looked after .. 1 left for years.
const AGE := {"car_sedan": 0.55, "car_wagon": 0.75, "car_west": 0.9, "car_mill_dispatch": 0.7, "car_mill_delivery": 0.85}
const DAMP_DIR := Vector3(-0.35, 0.0, -1.0)

var wp: WorldPass
var town: Node3D
var rng := RandomNumberGenerator.new()
var noise: Texture2D
var drops: Texture2D
var stats := {}
var _tree_info := {}                 # Mesh -> {tips, axis, radius}


static func attach(world_pass: WorldPass) -> CarTreeDetail:
	var d := CarTreeDetail.new()
	d.name = "CarTreeDetail"
	world_pass.add_child(d)
	d.wp = world_pass
	d.town = world_pass.town
	d.build()
	return d


func build() -> void:
	var t0 := Time.get_ticks_msec()
	rng.seed = 5150
	noise = _noise_texture()
	drops = _drops_texture()
	cars()
	trees()
	stats["ms"] = Time.get_ticks_msec() - t0
	wp.stats["cars_trees"] = stats


func _shader(file: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + file)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


# --- Generated textures --------------------------------------------------------------------------

## Seamless fbm noise, 512 px, one channel.
func _noise_texture() -> Texture2D:
	var fn := FastNoiseLite.new()
	fn.seed = 77
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.012
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.fractal_octaves = 5
	var img := fn.get_seamless_image(512, 512, false, false, 0.1, true)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Rain beads: RG the slope of each dome, B how much of the pixel is water.
## 256 px tiles at 2.6 to 3.2 tiles a metre: beads of 2 to 8 mm.
func _drops_texture() -> Texture2D:
	var s := 256
	var data := PackedByteArray()
	data.resize(s * s * 4)
	for i in s * s:
		data[i * 4] = 128
		data[i * 4 + 1] = 128
		data[i * 4 + 2] = 0
		data[i * 4 + 3] = 255
	var r := RandomNumberGenerator.new()
	r.seed = 31
	for k in 420:
		var cx := r.randi_range(0, s - 1)
		var cy := r.randi_range(0, s - 1)
		var rad := r.randf_range(1.3, 5.5)
		var reach := int(ceil(rad))
		for dy in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				var d2 := float(dx * dx + dy * dy) / (rad * rad)
				if d2 >= 1.0:
					continue
				var i := (wrapi(cy + dy, 0, s) * s + wrapi(cx + dx, 0, s)) * 4
				data[i] = int(clampf(dx / rad * 0.5 + 0.5, 0.0, 1.0) * 255.0)
				data[i + 1] = int(clampf(dy / rad * 0.5 + 0.5, 0.0, 1.0) * 255.0)
				data[i + 2] = maxi(data[i + 2], int(clampf(sqrt(1.0 - d2) * 1.6, 0.0, 1.0) * 255.0))
	var img := Image.create_from_data(s, s, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# --- Cars ----------------------------------------------------------------------------------------

func cars() -> void:
	var paint: ShaderMaterial
	var glass: ShaderMaterial
	var tyre: ShaderMaterial
	for car in town.get_children():
		if not (car is MeshInstance3D and String(car.name).begins_with("car_")):
			continue
		var mi := car as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if m == null:
				continue
			match m.resource_name:
				"car_paint":
					if paint == null:
						paint = _shader("car_paint.gdshader", {"paint_tex": m.albedo_texture, "paint_nrm": m.normal_texture,
							"rust_tex": load(TEX + "rusty_metal_02_diff_1k.jpg"), "rust_nrm": load(TEX + "rusty_metal_02_nor_gl_1k.jpg"),
							"noise_tex": noise, "drops_tex": drops, "rust_photo": load(GEN + "car_rust.png"),
							"grime_tex": load(GEN + "grime_mask.png")})
					mi.set_surface_override_material(s, paint)
				"car_glass":
					if glass == null:
						glass = _shader("car_glass.gdshader", {"glass_tex": m.albedo_texture, "noise_tex": noise, "drops_tex": drops})
					mi.set_surface_override_material(s, glass)
				"tyre":
					if tyre == null:
						var rubber := PhotoTextures.tex("tyre_rubber.png")
						tyre = _shader("car_tyre.gdshader", {"tyre_tex": rubber, "tyre_nrm": PhotoTextures.bump_normal(rubber, 4.0), "noise_tex": noise})
					mi.set_surface_override_material(s, tyre)
		var box := mi.global_transform * mi.get_aabb()
		mi.set_instance_shader_parameter("ground_y", box.position.y)
		mi.set_instance_shader_parameter("seed", float(absi(hash(String(car.name))) % 1000) / 37.0)
		mi.set_instance_shader_parameter("age", AGE.get(String(car.name), 0.7))
		_contact_shadow(mi)
		_mud_spray(mi)
		stats["cars"] = stats.get("cars", 0) + 1


var _shadow_tex: Texture2D


## A soft dark pad under the car: the road it has kept dry and out of the light.
func _contact_shadow(mi: MeshInstance3D) -> void:
	if _shadow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0.9))
		g.set_color(1, Color(0, 0, 0, 0))
		g.add_point(0.5, Color(0, 0, 0, 0.7))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_SQUARE
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 128
		gt.height = 128
		_shadow_tex = gt
	var t := mi.global_transform
	var box := mi.get_aabb()
	var scale := t.basis.get_scale()
	var centre := t * box.get_center()
	var ground := (t * mi.get_aabb()).position.y
	var d := Decal.new()
	d.texture_albedo = _shadow_tex
	d.size = Vector3(box.size.x * scale.x + 0.6, 0.5, box.size.z * scale.z + 0.6)
	d.upper_fade = 0.4
	d.lower_fade = 0.4
	d.normal_fade = 0.5
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 60.0
	d.distance_fade_length = 12.0
	add_child(d)
	d.global_transform = Transform3D(Basis(Vector3.UP, t.basis.get_euler().y), Vector3(centre.x, ground + 0.05, centre.z))


## Mud thrown up behind and in front of each wheel, on both sides.
func _mud_spray(mi: MeshInstance3D) -> void:
	var t := mi.global_transform
	var box := mi.get_aabb()
	var scale := t.basis.get_scale()
	var centre := t * box.get_center()
	var ground := (t * box).position.y
	var along := t.basis.x.normalized()
	var side := t.basis.z.normalized()
	var length := box.size.x * scale.x
	var width := box.size.z * scale.z
	if box.size.z * scale.z > box.size.x * scale.x:     # a car modelled along z
		along = t.basis.z.normalized()
		side = t.basis.x.normalized()
		length = box.size.z * scale.z
		width = box.size.x * scale.x
	for sgn: float in [-1.0, 1.0]:
		for wheel: float in [-0.3, 0.3]:
			for k in 2:
				var at := centre + side * (width * 0.5 * sgn) + along * (length * wheel + rng.randf_range(-0.5, 0.5))
				at.y = ground + rng.randf_range(0.28, 0.4)
				var d := wp.decal(GEN + "mud_splatter.png", at, -side * sgn, rng.randf_range(0.8, 1.3), rng.randf_range(0.55, 0.8), width * 0.4,
					Color(0.75, 0.68, 0.6, 0.85), Vector3.UP, 35.0)
				d.normal_fade = 0.35
				d.upper_fade = 0.1
				d.lower_fade = 0.1


# --- Trees ---------------------------------------------------------------------------------------

func trees() -> void:
	var bark: ShaderMaterial
	var twig: ShaderMaterial
	var done := {}
	var town_trees: Array = []          # [Transform3D, Mesh]
	for mmi in wp.world.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := (mmi as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null:
			continue
		var mesh := mm.mesh
		var mname := String(mesh.resource_name)
		if not (mname.begins_with("town_kit_tree_") or mname.begins_with("town_kit_valley_tree_")):
			continue
		if not done.has(mesh):
			done[mesh] = true
			for s in mesh.get_surface_count():
				var m := mesh.surface_get_material(s) as BaseMaterial3D
				if m == null:
					continue
				if m.resource_name == "bark":
					if bark == null:
						bark = _shader("bark.gdshader", {"noise_tex": noise, "damp_dir": DAMP_DIR,
							"oak_tex": load(GEN + "bark_oak.png"), "moss_tex": load(GEN + "moss.png"),
							"lichen_tex": load(GEN + "lichen.png")})
					mesh.surface_set_material(s, bark)
				elif m.resource_name == "twig_card":
					if twig == null:
						# gen/twigs_atlas.png has the old atlas's layout (2x2, base at the
						# bottom of each cell), so the cards' UVs fit it as they are
						twig = _shader("twig.gdshader", {"twig_tex": load(GEN + "twigs_atlas.png")})
					mesh.surface_set_material(s, twig)
		if mname.begins_with("town_kit_tree_"):
			for i in mm.instance_count:
				town_trees.append([(mmi as Node3D).global_transform * mm.get_instance_transform(i), mesh])
	stats["tree_meshes"] = done.size()
	stats["town_trees"] = town_trees.size()
	if bark == null:
		return
	_dead_leaves(town_trees)
	_fungus(town_trees)
	_fallen(town_trees, bark)
	for tree: Array in town_trees:
		var at: Vector3 = (tree[0] as Transform3D).origin
		wp.decal(PhotoTextures.GEN + "fallen_leaves_ground.png", at + Vector3(0, 0.2, 0), Vector3.DOWN, rng.randf_range(3.0, 4.2), rng.randf_range(3.0, 4.2), 1.0,
			Color(0.9, 0.84, 0.78), Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), 45.0)


## Twig tips, the trunk's axis and its radius by height, in the tree mesh's space.
func _info(mesh: Mesh) -> Dictionary:
	if _tree_info.has(mesh):
		return _tree_info[mesh]
	var tips := PackedVector3Array()
	var low := PackedVector3Array()
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var mat := mesh.surface_get_material(s)
		var is_twig := mat is ShaderMaterial and (mat as ShaderMaterial).shader.resource_path.ends_with("twig.gdshader")
		for p in v:
			if is_twig and p.y > 2.5:
				tips.append(p)
			elif not is_twig and p.y < 2.4:
				low.append(p)
	var axis := Vector2.ZERO
	var n := 0
	for p in low:
		if p.y < 0.6:
			axis += Vector2(p.x, p.z)
			n += 1
	axis /= maxf(n, 1)
	var radius := PackedFloat32Array()          # every 0.2 m from 0 to 2.4
	for band in 12:
		var sum := 0.0
		var cnt := 0
		for p in low:
			if p.y >= band * 0.2 and p.y < band * 0.2 + 0.2:
				var d := Vector2(p.x, p.z).distance_to(axis)
				if d < 0.9:
					sum += d
					cnt += 1
		radius.append(sum / cnt if cnt > 0 else 0.2)
	var info := {"tips": tips, "axis": axis, "radius": radius}
	_tree_info[mesh] = info
	return info


## The last dead leaves hanging on at the twig tips.
func _dead_leaves(town_trees: Array) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.center_offset = Vector3(0, -0.5, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	var xforms: Array[Transform3D] = []
	var custom: Array[Color] = []
	for tree: Array in town_trees:
		var t: Transform3D = tree[0]
		var tips: PackedVector3Array = _info(tree[1])["tips"]
		if tips.is_empty():
			continue
		for k in rng.randi_range(45, 90):
			var p := t * tips[rng.randi_range(0, tips.size() - 1)]
			var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5))
			var sc := rng.randf_range(0.13, 0.2)            # the leaf fills about 60% of its cell
			xforms.append(Transform3D(b.scaled(Vector3.ONE * sc), p))
			custom.append(Color(t.origin.x, t.origin.y, t.origin.z, float(rng.randi_range(0, 15)) + rng.randf() * 0.99))
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_custom_data(i, custom[i])
	var node := MultiMeshInstance3D.new()
	node.name = "dead_leaves"
	node.multimesh = mm
	node.material_override = _shader("dead_leaf.gdshader", {"leaf_tex": load(GEN + "dead_leaves_atlas.png")})
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 70.0
	add_child(node)
	stats["dead_leaves"] = xforms.size()


## Bracket fungus in little stacks on the damp side of the trunks.
func _fungus(town_trees: Array) -> void:
	var shelf := SphereMesh.new()
	shelf.radius = 1.0
	shelf.height = 0.35
	shelf.radial_segments = 16
	shelf.rings = 6
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.62, 0.53, 0.4)
	mat.roughness = 0.85
	mat.albedo_texture = noise
	mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
	shelf.material = mat
	var xforms: Array = []
	var colors: Array[Color] = []
	for tree: Array in town_trees:
		if rng.randf() > 0.55:
			continue
		var t: Transform3D = tree[0]
		var info := _info(tree[1])
		var axis: Vector2 = info["axis"]
		var radius: PackedFloat32Array = info["radius"]
		var local_damp := (t.basis.inverse() * DAMP_DIR).normalized()
		for cluster in rng.randi_range(1, 2):
			var yaw := atan2(local_damp.x, local_damp.z) + rng.randf_range(-1.1, 1.1)
			var dir := Vector3(sin(yaw), 0, cos(yaw))
			var h0 := rng.randf_range(0.35, 1.7)
			for k in rng.randi_range(2, 4):
				var h := h0 + k * rng.randf_range(0.07, 0.11)
				var r: float = radius[clampi(int(h / 0.2), 0, radius.size() - 1)]
				var size := rng.randf_range(0.06, 0.13) * (1.0 - k * 0.12)
				var local := Vector3(axis.x, h, axis.y) + dir * (r * 0.92)
				var world := t * local
				var wdir := (t.basis * dir).normalized()
				var b := Basis(Vector3.UP, atan2(wdir.x, wdir.z)).scaled(Vector3(size, size * 0.9, size))
				xforms.append(Transform3D(b, world))
				var tone := rng.randf_range(0.8, 1.1)
				colors.append(Color(tone, tone * rng.randf_range(0.92, 1.0), tone * rng.randf_range(0.85, 0.95)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = shelf
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.name = "bracket_fungus"
	node.multimesh = mm
	node.visibility_range_end = 40.0
	add_child(node)
	stats["fungus"] = xforms.size()


## Branches the wind has brought down, lying round each tree (never on the road).
func _fallen(town_trees: Array, bark: ShaderMaterial) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var limb := CylinderMesh.new()
	limb.top_radius = 0.022
	limb.bottom_radius = 0.04
	limb.height = 1.0
	limb.radial_segments = 7
	limb.rings = 1
	var twig := CylinderMesh.new()
	twig.top_radius = 0.008
	twig.bottom_radius = 0.018
	twig.height = 0.45
	twig.radial_segments = 5
	twig.rings = 1
	# the limb lies along x; two side twigs branch off it
	st.append_from(limb, 0, Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3.ZERO))
	st.append_from(twig, 0, Transform3D(Basis(Vector3.BACK, -PI / 2 + 0.7) * Basis(Vector3.UP, 0.3), Vector3(0.15, 0.0, 0.08)))
	st.append_from(twig, 0, Transform3D(Basis(Vector3.BACK, -PI / 2 - 0.5) * Basis(Vector3.UP, -0.4), Vector3(-0.1, 0.0, -0.06)))
	var mesh := st.commit()
	var still := bark.duplicate() as ShaderMaterial
	still.set_shader_parameter("wind", 0.0)
	still.set_shader_parameter("moss_amount", 0.0)     # lying on the ground they read as all foot
	mesh.surface_set_material(0, still)
	var xforms: Array = []
	for tree: Array in town_trees:
		var at := (tree[0] as Transform3D).origin
		for k in rng.randi_range(3, 6):
			var a := rng.randf() * TAU
			var d := rng.randf_range(0.8, 4.5)
			var x := at.x + cos(a) * d
			var z := at.z + sin(a) * d
			var hit := wp._surface(x, z)
			if hit.is_empty() or not (hit[0] in ["ground_lawns", "ground_paths", "ground_beyond"]):
				continue
			var sc := rng.randf_range(0.6, 1.6)
			var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.06, 0.06))
			xforms.append(Transform3D(b.scaled(Vector3(sc, 0.7 + sc * 0.3, 0.7 + sc * 0.3)), Vector3(x, float(hit[1]) + 0.025 * sc, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = "fallen_branches"
	node.multimesh = mm
	node.visibility_range_end = 45.0
	add_child(node)
	stats["fallen_branches"] = xforms.size()
