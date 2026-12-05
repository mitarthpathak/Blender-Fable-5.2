class_name WorldPass
extends Node3D
## A detail pass over the town world, built in code when the town loads
## (town.gd calls WorldPass.attach(self) after the mill is set up):
##
## - the mill from outside: the yard's slab cracked, stained, puddled and
##   grown over; the facade and the far blocks streaked with grime and rain,
##   moss along their feet; weeds in every joint; broken brick heaped against
##   the walls; ivy climbing the facade (mill_outside);
## - the cars: leaves on their tops, glass round the crashed ones, a roof load
##   (cars); paint, glass, tyres and the trees close up in CarTreeDetail;
## - Mill Road opened: the barricade at its south end taken away, so the street
##   runs on into the county road and down to the mill (open_mill_road);
## - more of the town: litter, cracks, puddles and leaves along the streets,
##   weeds at the kerbs (town_details).
##
## Nothing here changes town.gltf: meshes are added beside it, and where a
## piece of it has to go (the barricade) it is removed at load.

const Y_YARD := -3.185
const TEX := "res://assets/town/textures/"

var town: Node3D
var world: Node3D
var rng := RandomNumberGenerator.new()
var _weed_mesh: Mesh
var _grass_mesh: Mesh
var _ivy_tex: Texture2D
var stats := {}


static func attach(world_root: Node3D) -> WorldPass:
	var w := WorldPass.new()
	w.name = "WorldPass"
	world_root.add_child(w)
	w.world = world_root
	w.town = world_root.get_node_or_null("Town")
	w.build()
	return w


## The county road down to the mill had one lamp, a failing one, for 60 m, and
## the gate stood in the dark. Two more heads go on the mill poles that had
## none: the first pole past the town and the gate pole. Called by town.gd
## before it sets up its lights, so they are street lights like the others
## (sodium colour, shadows, halo, day and night from the presets).
const MILL_LAMP_POLES := {"M9": "millpole_0", "M10": "millpole_4"}


static func add_mill_lamps(town_node: Node3D) -> void:
	var head := town_node.get_node_or_null("streetlamp_M8") as Node3D
	var lamp := town_node.get_node_or_null("street_sodium_M8_flicker") as OmniLight3D
	var pole8 := town_node.get_node_or_null("millpole_2") as Node3D
	if head == null or lamp == null or pole8 == null:
		return
	for id: String in MILL_LAMP_POLES:
		var pole := town_node.get_node_or_null(MILL_LAMP_POLES[id]) as Node3D
		if pole == null:
			continue
		var shift := pole.position - pole8.position
		var h := head.duplicate() as Node3D
		h.name = "streetlamp_" + id
		h.position = head.position + shift
		town_node.add_child(h)
		var l := lamp.duplicate() as OmniLight3D
		l.name = "street_sodium_" + id
		l.position = lamp.position + shift
		town_node.add_child(l)


func build() -> void:
	if town == null:
		return
	var t0 := Time.get_ticks_msec()
	rng.seed = 2026
	_find_meshes()
	stats["photo_textures"] = PhotoTextures.apply_town(town)   # wet asphalt, clapboard siding (photo_textures.gd)
	stats["window_photos"] = WindowAtlas.apply(town)            # curtains, blinds, boarded windows (window_atlas.gd)
	stats["house_fronts"] = HouseFronts.attach(self)   # curtains behind the glass, sills, porch shade, 14's door (house_fronts.gd)
	open_mill_road()
	CountyRoad.attach(self)             # the road down to the mill: fixed and filled in (county_road.gd)
	mill_outside()
	mill_lights()
	cars()
	CarTreeDetail.attach(self)          # car paint, glass, tyres; bark, moss, wind, leaves (car_tree_detail.gd)
	town_details()
	stats["road_edges"] = RoadEdges.attach(self)   # leaf drifts, wet gutters, worn paint, 14's gate (road_edges.gd)
	stats["fallen_tree"] = FallenTree.attach(self)   # how the east-end tree came down, and what it hit (fallen_tree.gd)
	stats["mill_bay"] = MillBay.attach(self)   # the mill's receiving facade: dock 05, tyre marks, the way in (mill_bay.gd)
	stats["town_props"] = TownDetail.attach(self)   # cans, bin bags, crates, tyres in 3D (town_detail.gd)
	stats["surround"] = WorldSurround.attach(self)   # land, hills and a dead wood round the map (world_surround.gd)
	stats["overgrown"] = OvergrownYards.attach(self)   # weeds along walls and fences, wild shrubs (overgrown_yards.gd)
	stats["roofs"] = RoofDetail.attach(self)        # TV aerials, dishes and vents on the roofs (roof_detail.gd)
	stats["crows"] = Crows.attach(self)              # crows on the wires and circling over the wood (crows.gd)
	stats["flyers"] = PoleFlyers.attach(self)        # old notices and staples on the utility poles (pole_flyers.gd)
	stats["yard_plant"] = MillYardPlant.attach(self)  # a dead forklift and a full skip in the mill yard (mill_yard_plant.gd)
	stats["porch_webs"] = PorchWebs.attach(self)      # cobwebs and drifted leaves under the porch roofs (porch_webs.gd)
	stats["fence_wear"] = FenceWear.attach(self)   # damp feet, grime, loose and fallen boards on the fences (fence_wear.gd)
	stats["wind_litter"] = WindLitter.attach(self)   # paper blown along the streets, bags flapping on the fences (wind_litter.gd)
	stats["user_photos"] = UserPhotos.swap_all(world)   # the user's own photos over the old textures (user_photos.gd)
	stats["user_photo_decals"] = UserPhotos.place(self)
	if "--dump-materials" in OS.get_cmdline_user_args():
		UserPhotos.dump(world)
	PhysicsProps.attach(self)
	print("world pass in %d ms: %s" % [Time.get_ticks_msec() - t0, stats])


## The town's own weed and grass meshes (instanced as MultiMeshes by town.gd).
func _find_meshes() -> void:
	for mm in town.find_children("mm_*", "MultiMeshInstance3D", true, false):
		var n := String(mm.name)
		var mesh := (mm as MultiMeshInstance3D).multimesh.mesh
		if _weed_mesh == null and n.begins_with("mm_weed"):
			_weed_mesh = mesh
		elif _grass_mesh == null and n.begins_with("mm_grass_t"):
			_grass_mesh = mesh


# --- Helpers -------------------------------------------------------------------------------

func decal(tex: String, at: Vector3, into: Vector3, w: float, h: float, depth := 0.5, tint := Color.WHITE,
		up := Vector3.UP, fade := 60.0) -> Decal:
	var d := MillBuild.decal(self, tex if tex.begins_with("res://") else TEX + tex, at, into, w, h, depth, tint, up)
	d.distance_fade_begin = fade
	d.distance_fade_length = 12.0
	stats["decals"] = stats.get("decals", 0) + 1
	return d


## The height of whatever the player could stand on at (x, z). The town's
## invisible edge walls are 4 m tall and stand on the verges: a drop that hit
## one used to put the county road's rusty drum on top of it, floating in the
## sky over the mill road. They are passed through.
func ground_y(x: float, z: float, from := 20.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from, z), Vector3(x, -30.0, z))
	q.collision_mask = 1
	var skip: Array[RID] = []
	for i in 4:
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return NAN
		if not String((hit["collider"] as Node).name).begins_with("edge_wall"):
			return (hit["position"] as Vector3).y
		skip.append(hit["rid"])
		q.exclude = skip
	return NAN


func scatter(mesh: Mesh, xforms: Array, label: String) -> void:
	if mesh == null or xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 70.0
	add_child(node)
	stats[label] = xforms.size()


func plant(at: Vector3, scale := 1.0) -> Transform3D:
	var s := scale * rng.randf_range(0.7, 1.4)
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), at)


# --- 1. The mill from outside ---------------------------------------------------------------------

func mill_outside() -> void:
	# the yard's slab came out nearly black (dark vertex tint on a dark texture):
	# lift it to weathered concrete
	var yard := town.get_node_or_null("ground_mill_yard") as MeshInstance3D
	if yard:
		for i in yard.mesh.get_surface_count():
			var m := yard.mesh.surface_get_material(i) as BaseMaterial3D
			if m and m.resource_name == "concrete_yard":
				m.albedo_color = m.albedo_color * Color(1.55, 1.5, 1.45)
				m.roughness = 0.92
	# the receiving yard (x -9..19, z 121..137): cracks, stains, puddles, moss, leaves
	for i in 34:
		var p := Vector3(rng.randf_range(-8.5, 18.5), Y_YARD, rng.randf_range(121.5, 134.8))
		var kind: String = ["crack.png", "crack.png", "oil_stain.png", "leaf_litter.png", "water_streaks.png", "litter.png"][i % 6]
		var s := rng.randf_range(1.2, 3.2)
		decal(kind, p, Vector3.DOWN, s, s * rng.randf_range(0.7, 1.3), 0.4, Color(1, 1, 1, 0.9),
			Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), 45.0)
	for i in 7:
		var p := Vector3(rng.randf_range(-6.0, 17.0), Y_YARD, rng.randf_range(124.0, 134.0))
		decal("puddle.png", p, Vector3.DOWN, rng.randf_range(1.8, 3.6), rng.randf_range(1.2, 2.6), 0.3, Color.WHITE,
			Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), 45.0)
	# the dock facade (its face at z 136.95, looking north): rain and grime run down
	# from the sills and the cornice, moss and damp along its foot
	var x := -11.0
	while x < 21.5:
		var tall := rng.randf_range(3.0, 7.0)
		decal("water_streaks.png", Vector3(x, 4.6 - tall / 2.0, 136.95), Vector3(0, 0, 1), rng.randf_range(1.2, 2.6), tall, 0.4,
			Color(0.55, 0.55, 0.55, 1.0), Vector3.UP, 70.0)
		if rng.randf() < 0.6:
			decal("grime_streaks.png", Vector3(x + 0.8, Y_YARD + 1.2, 136.95), Vector3(0, 0, 1), 2.4, 2.2, 0.4,
				Color(1, 1, 1, 0.8), Vector3.UP, 60.0)
		x += rng.randf_range(1.8, 3.2)
	for k in 9:
		decal("moss_strip.png", Vector3(-11.0 + k * 3.8, Y_YARD + 0.45, 136.94), Vector3(0, 0, 1), 3.6, 0.9, 0.3,
			Color.WHITE, Vector3.UP, 50.0)
	# the far blocks: long rain stains down the spinning block (z 143, above the shed)
	# and the weaving shed's north wall (z 157), seen from the road in clear weather
	for i in 9:
		var bx := -10.0 + i * 3.6 + rng.randf_range(-0.6, 0.6)
		decal("water_streaks.png", Vector3(bx, 8.5, 142.96), Vector3(0, 0, 1), rng.randf_range(2.0, 3.4), 12.0, 0.5,
			Color(1, 1, 1, 0.8), Vector3.UP, 140.0)
	for i in 14:
		var bx := -42.0 + i * 5.8 + rng.randf_range(-1.0, 1.0)
		if bx > -12.5 and bx < 20.5:
			continue
		decal("water_streaks.png", Vector3(bx, 2.5, 156.96), Vector3(0, 0, 1), rng.randf_range(2.2, 3.6), 8.0, 0.5,
			Color(1, 1, 1, 0.75), Vector3.UP, 140.0)
		decal("grime_streaks.png", Vector3(bx + 1.5, Y_YARD + 1.3, 156.96), Vector3(0, 0, 1), 3.0, 2.6, 0.5,
			Color(1, 1, 1, 0.8), Vector3.UP, 120.0)
	# weeds in the slab joints (every 3 m) and thick along the walls' feet
	var weeds: Array = []
	var grass: Array = []
	for i in 140:
		var on_joint := rng.randf() < 0.5
		var px := rng.randf_range(-8.8, 18.8)
		var pz := rng.randf_range(121.3, 136.6)
		if on_joint:
			px = -9.0 + 3.0 * roundf((px + 9.0) / 3.0) + rng.randf_range(-0.08, 0.08)
		weeds.append(plant(Vector3(px, Y_YARD, pz), 1.1))
	for i in 90:
		var along := rng.randf_range(-11.5, 21.5)
		if along > 0.3 and along < 5.7:
			continue                     # the dock and its steps
		grass.append(plant(Vector3(along, Y_YARD, rng.randf_range(135.3, 136.85)), 1.3))
	for wx in [-8.97, 18.97]:
		for i in 26:
			grass.append(plant(Vector3(wx + (0.2 if wx < 0 else -0.2) * rng.randf(), Y_YARD, rng.randf_range(121.4, 136.8)), 1.2))
	scatter(_weed_mesh, weeds, "mill_yard_weeds")
	stats["mill_yard_weed_cards"] = PhotoTextures.weed_cards(self, weeds, rng, "mill_yard_weed_cards", 0.6)
	scatter(_grass_mesh, grass, "mill_yard_grass")
	# broken brick heaped where the walls shed it
	var k := MillKit.new()
	for heap in [Vector3(-10.5, 0, 135.9), Vector3(13.6, 0, 136.2), Vector3(-6.5, 0, 123.0), Vector3(17.8, 0, 129.0)]:
		for i in 22:
			var p: Vector3 = heap + Vector3(rng.randf_range(-1.1, 1.1), Y_YARD, rng.randf_range(-0.6, 0.6))
			var s := Vector3(0.22, 0.07, 0.11) * rng.randf_range(0.7, 1.2)
			var b := Basis(Vector3(rng.randf() - 0.5, rng.randf(), rng.randf() - 0.5).normalized(), rng.randf_range(0.0, 1.4))
			var h := 1.0 - clampf(p.distance_to(heap + Vector3(0, Y_YARD, 0)) / 1.2, 0.0, 1.0)
			p.y += s.y * 0.5 + h * rng.randf_range(0.0, 0.35)
			k.obox("brick_red" if i % 3 else "concrete", Transform3D(b, p), s, Color(0.8, 0.6, 0.5))
	k.build(self, "mill_rubble", true)
	# ivy climbing the facade at both ends and round the downpipes
	_ivy_tex = _ivy_texture()
	for spot in [Vector2(-11.2, 4.5), Vector2(-9.6, 3.0), Vector2(7.15, 5.2), Vector2(19.0, 3.6), Vector2(21.2, 6.0), Vector2(-3.2, 2.2)]:
		_ivy(Vector3(spot.x, Y_YARD, 136.93), spot.y)


func _ivy(foot: Vector3, height: float) -> void:
	var y := 0.0
	while y < height:
		var w := lerpf(1.6, 0.9, y / height) * rng.randf_range(0.8, 1.2)
		var quad := QuadMesh.new()
		quad.size = Vector2(w, 1.5)
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = PhotoTextures.atlas_card("ivy_atlas.png", 2, rng.randi_range(0, 3), true)   # gen/ivy_atlas.png
		mi.position = foot + Vector3(rng.randf_range(-0.4, 0.4), y + 0.65, -0.02 - rng.randf() * 0.03)
		mi.rotation.z = rng.randf_range(-0.25, 0.25)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.visibility_range_end = 90.0
		add_child(mi)
		y += rng.randf_range(0.7, 1.05)
	stats["ivy"] = stats.get("ivy", 0) + 1


## Ivy drawn here: stems wandering upwards, small lobed leaves along them,
## dull green and brown (it is late October).
func _ivy_texture() -> Texture2D:
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var r := RandomNumberGenerator.new()
	r.seed = 33
	for s in 7:
		var p := Vector2(r.randf_range(40, 216), size)
		var dir := Vector2(r.randf_range(-0.3, 0.3), -1).normalized()
		while p.y > 0:
			for d in 2:
				img.set_pixelv(Vector2i(clampi(int(p.x) + d, 0, size - 1), clampi(int(p.y), 0, size - 1)), Color(0.28, 0.22, 0.15, 1))
			dir = (dir + Vector2(r.randf_range(-0.25, 0.25), -0.05)).normalized()
			p += dir * 2.0
			if r.randf() < 0.22:
				var c := p + Vector2(r.randf_range(-9, 9), r.randf_range(-6, 6))
				var leaf := Color(0.30, 0.38, 0.18).lerp(Color(0.48, 0.32, 0.14), r.randf() * 0.8)
				var rad := r.randf_range(5.0, 9.0)
				for yy in range(int(c.y - rad), int(c.y + rad)):
					for xx in range(int(c.x - rad), int(c.x + rad)):
						if xx < 0 or yy < 0 or xx >= size or yy >= size:
							continue
						var q := Vector2(xx, yy) - c
						var a := atan2(q.y, q.x)
						var lobe := rad * (0.75 + 0.25 * cos(a * 3.0))
						if q.length() < lobe:
							var shade := 0.85 + 0.15 * (q.x / rad)
							img.set_pixel(xx, yy, Color(leaf.r * shade, leaf.g * shade, leaf.b * shade, 1))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# --- 3. The cars ----------------------------------------------------------------------------------

func cars() -> void:
	var paint_done := {}
	for car in town.get_children():
		if not (car is MeshInstance3D and String(car.name).begins_with("car_")):
			continue
		var mi := car as MeshInstance3D
		var t := mi.global_transform if mi.is_inside_tree() else mi.transform
		var box := mi.get_aabb()
		var along := t.basis.x.normalized()                  # the car's length
		var side := t.basis.z.normalized()
		var top := t.origin.y + box.end.y
		var centre := t * box.get_center()
		var length := box.size.x
		var width := box.size.z
		# real paint has a clear coat over it, dulled by years outside
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m and m.resource_name == "car_paint" and not paint_done.has(m):
				paint_done[m] = true
				m.clearcoat_enabled = true
				m.clearcoat = 0.35
				m.clearcoat_roughness = 0.45
		# wet leaves caught on the roof, hood and trunk (dust, grime and rust are
		# in the paint itself: CarTreeDetail, car_paint.gdshader)
		for k in 2:
			var off := along * rng.randf_range(-length * 0.3, length * 0.3) + side * rng.randf_range(-0.3, 0.3)
			var leaves := decal("leaf_litter.png", Vector3(centre.x, top - 0.4, centre.z) + off, Vector3.DOWN,
				rng.randf_range(0.9, 1.5), rng.randf_range(1.0, 1.8), 1.0, Color.WHITE, along.rotated(Vector3.UP, rng.randf() * TAU), 40.0)
			leaves.normal_fade = 0.6
		stats["cars"] = stats.get("cars", 0) + 1
		# glass on the ground round the crashed ones
		if String(car.name) in ["car_crashed", "car_west"]:
			for k in 3:
				var p := t.origin + along * rng.randf_range(-length * 0.6, length * 0.6) + side * rng.randf_range(-1.6, 1.6)
				decal("glass_shards.png", Vector3(p.x, t.origin.y, p.z), Vector3.DOWN, 1.4, 1.4, 0.4, Color.WHITE,
					Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), 30.0)
		# the wagon: a tarp bundle roped to its roof rack
		if String(car.name) == "car_wagon":
			var k := MillKit.new()
			var roof := Transform3D(t.basis.orthonormalized(), t.origin + Vector3(0, box.end.y + 0.12, 0))
			k.merge(_tarp_bundle(), roof)
			k.build(self, "wagon_load", true)


## The mill's north gate had one leaf open and one chained shut across half
## the way in. The chained leaf and its chain are taken out of the gate mesh
## and it is rebuilt standing open against the yard, like the other.
const GATE_LEAF := AABB(Vector3(1.05, -3.3, 121.05), Vector3(2.9, 2.6, 0.32))


func _open_gate() -> void:
	var gate := town.get_node_or_null("barrier_mill_gate") as MeshInstance3D
	if gate == null:
		return
	var mesh := ArrayMesh.new()
	var cut := 0
	for si in gate.mesh.get_surface_count():
		var arrays := gate.mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var inside := true
			for k in 3:
				if not GATE_LEAF.has_point(gate.transform * verts[idx[t + k]]):
					inside = false
					break
			if inside:
				cut += 1
			else:
				kept.append_array([idx[t], idx[t + 1], idx[t + 2]])
		arrays[Mesh.ARRAY_INDEX] = kept
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(si, gate.mesh.surface_get_material(si))
	gate.mesh = mesh
	for child in gate.get_children():
		if child is StaticBody3D:
			child.free()
	gate.create_trimesh_collision()
	stats["gate_triangles_cut"] = cut
	# the leaf again, swung open into the yard (mirroring the other one)
	var k := MillKit.new()
	var hinge := Vector3(1.1, Y_YARD, 121.19)
	var reach := Vector3(0.65, 0.0, 2.76)
	for h in [0.19, 1.90]:
		k.rod("painted", hinge + Vector3(0, h, 0), hinge + reach + Vector3(0, h - 0.07, 0), 0.045, 6, Color(0.16, 0.2, 0.17))
	for i in 13:
		var f := i / 12.0
		k.cylinder("iron", hinge + reach * f + Vector3(0, 0.17 - 0.07 * f, 0), Vector3(0, 1.98, 0), 0.025, 6, MillProps.RUST, false)
	var mid := hinge + reach * 0.5 + Vector3(0, 1.0, 0)
	k.collider_box(Transform3D(Basis.looking_at(reach, Vector3.UP), mid), Vector3(0.1, 2.0, reach.length()))
	k.build(self, "mill_gate_leaf", true)


func _tarp_bundle() -> MillKit:
	var k := MillKit.new()
	k.cylinder("fabric", Vector3(-0.9, 0.16, 0.0), Vector3(1.7, 0, 0), 0.17, 12, Color(0.32, 0.38, 0.3))
	k.cylinder("fabric", Vector3(-0.7, 0.14, 0.42), Vector3(1.2, 0, 0), 0.13, 10, Color(0.4, 0.36, 0.3))
	k.box("plywood", Vector3(0.05, 0.0, -0.55), Vector3(0.6, 0.32, -0.2), Color(0.6, 0.5, 0.38))
	for x in [-0.55, 0.0, 0.5]:
		k.rod("rubber", Vector3(x, 0.34, -0.7), Vector3(x, 0.34, 0.7), 0.012, 4, Color(0.7, 0.6, 0.3))
		k.rod("rubber", Vector3(x, 0.34, -0.7), Vector3(x, -0.05, -0.75), 0.012, 4, Color(0.7, 0.6, 0.3))
		k.rod("rubber", Vector3(x, 0.34, 0.7), Vector3(x, -0.05, 0.75), 0.012, 4, Color(0.7, 0.6, 0.3))
	return k


## At night the receiving facade was a black wall: nothing on the mill was lit.
## Two old mercury wall packs over the dock, cold green-white against the
## sodium of the road, one of them failing. Named as street lights, so the
## presets switch them with the others (off by day).
const WALL_PACKS := [Vector3(-1.3, 1.95, 136.78), Vector3(7.3, 1.95, 136.78)]
const MERCURY := Color(0.78, 0.96, 0.9)


func mill_lights() -> void:
	var housing := BoxMesh.new()
	housing.size = Vector3(0.44, 0.3, 0.26)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.16, 0.16, 0.15)
	metal.metallic = 0.6
	metal.roughness = 0.55
	housing.material = metal
	var lens := BoxMesh.new()
	lens.size = Vector3(0.34, 0.04, 0.18)
	var glow := StandardMaterial3D.new()
	glow.resource_name = "tube_on_wallpack"      # the presets dim it with the street lights
	glow.albedo_color = MERCURY
	glow.emission_enabled = true
	glow.emission = MERCURY
	glow.emission_energy_multiplier = 3.0
	lens.material = glow
	for i in WALL_PACKS.size():
		var at: Vector3 = WALL_PACKS[i]
		var box := MeshInstance3D.new()
		box.mesh = housing
		box.position = at
		add_child(box)
		var l := MeshInstance3D.new()
		l.mesh = lens
		l.position = at + Vector3(0, -0.16, -0.02)
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(l)
		var spot := SpotLight3D.new()
		spot.name = "street_wallpack_%d%s" % [i, "_flicker" if i == 1 else ""]
		var from := at + Vector3(0, -0.2, -0.15)
		spot.transform = Transform3D.IDENTITY.looking_at(Vector3(at.x, Y_YARD, 131.0) - from, Vector3.UP)
		spot.position = from
		spot.light_color = MERCURY
		spot.light_energy = 7.0 if i == 0 else 4.0
		spot.spot_range = 15.0
		spot.spot_angle = 62.0
		spot.spot_attenuation = 1.1
		spot.spot_angle_attenuation = 0.8
		spot.light_volumetric_fog_energy = 2.0
		spot.shadow_enabled = i == 0
		spot.shadow_bias = 0.05
		spot.distance_fade_enabled = true
		spot.distance_fade_begin = 60.0
		spot.distance_fade_length = 12.0
		spot.light_bake_mode = Light3D.BAKE_DISABLED
		add_child(spot)
		if i == 1:
			_failing = spot
			_failing_lens = l
	# a weak fill so the dock wall itself is not black between the pools
	var fill := MillBuild.omni(self, Vector3(3.0, 0.5, 134.5), MERCURY, 0.6, 9.0)
	fill.name = "street_wallpack_fill"
	fill.light_specular = 0.2


var _failing: SpotLight3D
var _failing_lens: MeshInstance3D
var _t := 0.0


## The failing wall pack: steady, then a stutter, now and then dark for a moment.
func _process(delta: float) -> void:
	if _failing == null:
		return
	_t += delta
	var base: float = _failing.get_meta("preset_energy", 4.0)
	var phase := fmod(_t, 7.3)
	var level := 1.0
	if phase > 6.2:
		level = 0.15 if fmod(_t * 13.0, 1.0) < 0.45 else 0.9
	elif phase > 5.9:
		level = 0.0
	_failing.light_energy = base * level
	_failing_lens.transparency = 0.0 if level > 0.5 else 0.7


# --- 4. Mill Road opened --------------------------------------------------------------------------

## The south end of Mill Road was shut: three jersey barriers across it, a
## pickup crashed into them, a ROAD CLOSED sign, the tall board fence right
## across the street and an invisible wall behind it, leaving a 2.5 m gap at
## the east kerb. All of that goes: the street now runs straight on into the
## county road and down to the mill. The glass and tyre marks stay on the road,
## as after an accident that has been towed away; the cones stand at the side.
const ROAD_END := AABB(Vector3(-1.95, -2.0, 56.6), Vector3(11.0, 8.0, 1.2))     # the fence across it


func open_mill_road() -> void:
	for n in ["jersey_6", "jersey_7", "jersey_8", "car_crashed", "sign_road_closed"]:
		var node := town.get_node_or_null(n)
		if node:
			town.remove_child(node)
			node.free()
			stats["road_removed"] = stats.get("road_removed", 0) + 1
	# the stretch of tall fence across the road
	var fence := town.get_node_or_null("fence_tall") as MeshInstance3D
	if fence:
		var cut := 0
		var mesh := ArrayMesh.new()
		for si in fence.mesh.get_surface_count():
			var arrays := fence.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var kept := PackedInt32Array()
			for t in range(0, idx.size(), 3):
				var inside := true
				for k in 3:
					if not ROAD_END.has_point(fence.transform * verts[idx[t + k]]):
						inside = false
						break
				if inside:
					cut += 1
				else:
					kept.append_array([idx[t], idx[t + 1], idx[t + 2]])
			# The base rails run 30 m along the fence and through the road, so no
			# rail triangle lies wholly inside the cut. Pull their ends back to
			# the kerb on whichever side the rail comes from.
			var inv := fence.transform.affine_inverse()
			for t in range(0, kept.size(), 3):
				var world: Array[Vector3] = []
				for k in 3:
					world.append(fence.transform * verts[kept[t + k]])
				var lo: float = minf(world[0].x, minf(world[1].x, world[2].x))
				var hi: float = maxf(world[0].x, maxf(world[1].x, world[2].x))
				for k in 3:
					if not ROAD_END.has_point(world[k]):
						continue
					var p := world[k]
					if lo < ROAD_END.position.x:
						p.x = ROAD_END.position.x
					elif hi > ROAD_END.end.x:
						p.x = ROAD_END.end.x
					else:
						continue
					verts[kept[t + k]] = inv * p
					stats["fence_rails_trimmed"] = stats.get("fence_rails_trimmed", 0) + 1
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_INDEX] = kept
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(si, fence.mesh.surface_get_material(si))
		fence.mesh = mesh
		for child in fence.get_children():
			if child is StaticBody3D:
				child.free()
		fence.create_trimesh_collision()
		stats["fence_triangles_cut"] = cut
	_open_gate()
	# the invisible wall along the town's south edge stops at the road's west side now
	var wall := town.get_node_or_null("edge_wall_s") as StaticBody3D
	if wall:
		for child in wall.get_children():
			child.free()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(29.1, 5.0, 0.5)
		cs.shape = bs
		cs.position = wall.transform.affine_inverse() * Vector3(-16.45, 1.5, 57.25)
		wall.add_child(cs)


# --- 5. More of the town -------------------------------------------------------------------------

## The streets came out clean: straight kerbs, empty gutters, bare slabs.
## Gutters collect what a town sheds: weeds in the joint between kerb and road,
## drifts of wet leaves, litter, standing water. Sidewalks crack and stain;
## the asphalt gets more cracks and oil where cars stand; the lawns, leaves.
const TOWN_AREA := Rect2(-34.0, -20.0, 76.0, 77.0)      # x, z: the town inside its edge walls


func town_details() -> void:
	var kerbs := _kerb_segments()
	stats["kerb_metres"] = int(kerbs.reduce(func(acc: float, k: Array) -> float: return acc + (k[1] - k[0]).length(), 0.0))
	var weeds: Array = []
	var grass: Array = []
	for k: Array in kerbs:
		var a: Vector3 = k[0]
		var b: Vector3 = k[1]
		var out: Vector3 = k[2]          # from the kerb face into the road
		var along := (b - a).normalized()
		var n := int((b - a).length() / 1.1)
		if rng.randf() < fmod((b - a).length(), 1.1) / 1.1:     # short faces get their share
			n += 1
		for i in n:
			var p := a.lerp(b, (i + rng.randf()) / maxf(n, 1))
			var r := rng.randf()
			if r < 0.34:                   # weeds in the joint
				for j in rng.randi_range(1, 3):
					weeds.append(plant(p + out * rng.randf_range(0.03, 0.12) + along * rng.randf_range(-0.3, 0.3), 0.8))
				if rng.randf() < 0.6:
					grass.append(plant(p + out * 0.1 + along * rng.randf_range(-0.4, 0.4), 0.7))
			elif r < 0.50:                 # a drift of wet leaves against the kerb
				decal(PhotoTextures.GEN + "fallen_leaves_ground.png", p + out * 0.3, Vector3.DOWN, 0.7, rng.randf_range(1.0, 2.0), 0.4,
					Color(0.85, 0.8, 0.75), along, 40.0)
			elif r < 0.57:
				decal("litter.png", p + out * 0.35, Vector3.DOWN, 0.6, 0.9, 0.4, Color(0.9, 0.9, 0.9), along, 34.0)
			elif r < 0.62:                 # water standing in the gutter
				decal("puddle.png", p + out * 0.35, Vector3.DOWN, 0.6, rng.randf_range(1.4, 2.6), 0.3,
					Color(1, 1, 1, 0.85), along, 45.0)
	scatter(_weed_mesh, weeds, "kerb_weeds")
	stats["kerb_weed_cards"] = PhotoTextures.weed_cards(self, weeds, rng, "kerb_weed_cards", 0.5)
	scatter(_grass_mesh, grass, "kerb_grass")
	# sidewalks, road and lawns: sample the town and dress what is found there
	var counts := {"ground_sidewalks": 0, "ground_road": 0, "ground_lawns": 0}
	for i in 900:
		var x := rng.randf_range(TOWN_AREA.position.x, TOWN_AREA.end.x)
		var z := rng.randf_range(TOWN_AREA.position.y, TOWN_AREA.end.y)
		var hit := _surface(x, z)
		if hit.is_empty() or not counts.has(hit[0]):
			continue
		var at := Vector3(x, hit[1], z)
		var spin := Vector3(cos(rng.randf() * TAU), 0, sin(rng.randf() * TAU))
		match hit[0]:
			"ground_sidewalks":
				if counts["ground_sidewalks"] >= 70:
					continue
				var r := rng.randf()
				if r < 0.5:
					decal("crack.png", at, Vector3.DOWN, rng.randf_range(0.8, 1.6), rng.randf_range(0.8, 1.6), 0.3,
						Color(0.8, 0.8, 0.8), spin, 36.0)
				elif r < 0.75:               # old stains on the slabs
					decal("oil_stain.png", at, Vector3.DOWN, rng.randf_range(0.5, 1.0), rng.randf_range(0.5, 1.0), 0.3,
						Color(0.55, 0.5, 0.45, 0.5), spin, 30.0)
				else:
					decal(PhotoTextures.GEN + "fallen_leaves_ground.png", at, Vector3.DOWN, rng.randf_range(0.8, 1.5), rng.randf_range(0.8, 1.5), 0.3,
						Color(0.85, 0.8, 0.75), spin, 36.0)
			"ground_road":
				if counts["ground_road"] >= 60:
					continue
				if rng.randf() < 0.6:
					decal("crack.png", at, Vector3.DOWN, rng.randf_range(1.2, 2.6), rng.randf_range(1.2, 2.6), 0.3,
						Color(0.75, 0.75, 0.75), spin, 50.0)
				else:
					decal("oil_stain.png", at, Vector3.DOWN, rng.randf_range(0.8, 1.6), rng.randf_range(1.0, 2.0), 0.3,
						Color(0.6, 0.6, 0.6, 0.8), spin, 45.0)
			"ground_lawns":
				if counts["ground_lawns"] >= 60:
					continue
				decal(PhotoTextures.GEN + "fallen_leaves_ground.png", at, Vector3.DOWN, rng.randf_range(1.2, 2.6), rng.randf_range(1.2, 2.6), 0.4,
					Color(0.9, 0.85, 0.8), spin, 40.0)
		counts[hit[0]] += 1
	stats["town_spots"] = counts


## Kerb lines from the sidewalk mesh: its near-vertical faces at kerb height.
## Each entry is [start, end, out] at road level, out pointing into the road.
func _kerb_segments() -> Array:
	var side := town.get_node_or_null("ground_sidewalks") as MeshInstance3D
	var segs: Array = []
	if side == null:
		return segs
	for si in side.mesh.get_surface_count():
		var arrays := side.mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for t in range(0, idx.size(), 3):
			var p: Array[Vector3] = [side.transform * v[idx[t]], side.transform * v[idx[t + 1]], side.transform * v[idx[t + 2]]]
			var nrm := (p[1] - p[0]).cross(p[2] - p[0])
			if nrm.length() < 1e-6:
				continue
			nrm = nrm.normalized()
			if absf(nrm.y) > 0.3:
				continue
			# the bottom edge: the two lowest corners
			p.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
			var a := p[0]
			var b := p[1]
			if absf(a.y - b.y) > 0.05 or (b - a).length() < 0.15:
				continue
			var out := Vector3(nrm.x, 0, nrm.z).normalized()
			# keep faces that face a road (not lawn edges): the road lies just outside
			var mid := (a + b) * 0.5 + out * 0.4
			var hit := _surface(mid.x, mid.z)
			if hit.is_empty() or hit[0] != "ground_road":
				out = -out
				mid = (a + b) * 0.5 + out * 0.4
				hit = _surface(mid.x, mid.z)
				if hit.is_empty() or hit[0] != "ground_road":
					continue
			var y: float = hit[1]
			segs.append([Vector3(a.x, y, a.z), Vector3(b.x, y, b.z), out])
	return segs


## What the ground is at (x, z): [mesh name, height], or [] off the map.
func _surface(x: float, z: float) -> Array:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 10.0, z), Vector3(x, -20.0, z))
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return []
	var body := hit["collider"] as Node
	var owner_name := String(body.get_parent().name) if body.get_parent() else String(body.name)
	return [owner_name, (hit["position"] as Vector3).y]
