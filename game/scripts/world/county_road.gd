class_name CountyRoad
extends Node3D
## The county road from the end of Mill Road (z 57) down to the mill gate
## (z 121), fixed and filled in (WorldPass.build calls attach()).
##
## Fixed: a piece of the old barricade (a wooden rail on a post) was still
## standing in the east lane at the junction, inside the guardrail mesh; and
## the two AREA CLOSED notices stood on their posts in the east lane, so the
## only clear way down was a slalom round them and the parked pickup. The
## notices now stand on the west verge.
##
## Added, along the 64 m: worn white edge lines; potholes with water in them,
## puddles, skid marks; drifts of wet leaves and weeds along both edges;
## white marker posts down the west verge; storm drains; road signs (the mill
## half a mile on, a speed limit, trucks turning, a mile post); and what gets
## thrown out of cars on a road nobody uses: bin bags, cans and bottles, a
## tyre, a rusted drum in the ditch, a broken pallet, a fallen branch.

const ROAD_X := Vector2(-0.3, 7.4)       # the paved width
const Z_RANGE := Vector2(60.0, 119.0)
const TEX := "res://assets/town/textures/"
const HOUSE := "res://assets/house/house_"

var wp: WorldPass
var rng := RandomNumberGenerator.new()
var stats := {}


static func attach(world_pass: WorldPass) -> CountyRoad:
	var r := CountyRoad.new()
	r.name = "CountyRoad"
	world_pass.add_child(r)
	r.wp = world_pass
	r.build()
	return r


func build() -> void:
	rng.seed = 6421
	stats["barricade_cut"] = cut(wp.town.get_node_or_null("barrier_mill_guardrail") as MeshInstance3D,
		AABB(Vector3(5.35, -1.0, 57.2), Vector3(1.2, 3.0, 2.0)))
	# the two AREA CLOSED notices stood on their posts in the east lane: onto the west verge
	var checkpoint := wp.town.get_node_or_null("barrier_mill_checkpoint") as MeshInstance3D
	var moved := 0
	for n: Array in [[AABB(Vector3(5.3, -1.3, 66.7), Vector3(2.4, 3.8, 0.6)), 66.95, -7.95],
			[AABB(Vector3(5.0, -3.3, 110.7), Vector3(2.2, 3.8, 0.6)), 111.0, -7.7]]:
		var z: float = n[1]
		var dx: float = n[2]
		var road_y := -0.5 - 0.045 * clampf(z - 62.0, 0.0, 59.0)
		moved += move(checkpoint, n[0], Vector3(dx, gy(6.4 + dx, z) - road_y, 0.0))
	stats["notices_moved"] = moved
	_paint_and_wear()
	_verges()
	_signs()
	_litter()
	stats["details"] = RoadDetail.build(wp.town, self)   # gravel, centre line, twigs, cones, a suitcase (road_detail.gd)
	wp.stats["county_road"] = stats


func gy(x: float, z: float) -> float:
	var y := wp.ground_y(x, z)
	return y if not is_nan(y) else -0.5 - 0.045 * clampf(z - 62.0, 0.0, 59.0)


## Moves the triangles of a mesh that lie wholly inside `box` by `offset`
## (world space), and rebuilds its collision.
func move(mi: MeshInstance3D, box: AABB, offset: Vector3) -> int:
	if mi == null:
		return 0
	var n := 0
	var local := mi.transform.basis.inverse() * offset
	var mesh := ArrayMesh.new()
	for si in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var shift := {}
		for t in range(0, idx.size(), 3):
			var inside := true
			for k in 3:
				if not box.has_point(mi.transform * v[idx[t + k]]):
					inside = false
					break
			if inside:
				n += 1
				for k in 3:
					shift[idx[t + k]] = true
		for i: int in shift:
			v[i] += local
		arrays[Mesh.ARRAY_VERTEX] = v
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(si, mi.mesh.surface_get_material(si))
	mi.mesh = mesh
	for child in mi.get_children():
		if child is StaticBody3D:
			child.free()
	mi.create_trimesh_collision()
	return n


## Takes out the triangles of a mesh that lie wholly inside `box`, and rebuilds its collision.
func cut(mi: MeshInstance3D, box: AABB) -> int:
	if mi == null:
		return 0
	var n := 0
	var mesh := ArrayMesh.new()
	for si in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var inside := true
			for k in 3:
				if not box.has_point(mi.transform * v[idx[t + k]]):
					inside = false
					break
			if inside:
				n += 1
			else:
				kept.append_array([idx[t], idx[t + 1], idx[t + 2]])
		if kept.is_empty():
			continue                      # the whole surface was in the box (the barricade's wood)
		arrays[Mesh.ARRAY_INDEX] = kept
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mi.mesh.surface_get_material(si))
	mi.mesh = mesh
	var had_body := false
	for child in mi.get_children():
		if child is StaticBody3D:
			child.free()
			had_body = true
	if had_body:
		mi.create_trimesh_collision()
	return n


func _decal(tex: String, at: Vector3, w: float, h: float, tint := Color.WHITE, along := Vector3.FORWARD, depth := 0.9) -> void:
	wp.decal(tex, at, Vector3.DOWN, w, h, depth, tint, along, 55.0)
	stats["decals"] = stats.get("decals", 0) + 1


# --- The road surface -----------------------------------------------------------------------

func _paint_and_wear() -> void:
	# worn white edge lines, in 6 m runs, some gone altogether
	for x: float in [ROAD_X.x + 0.15, ROAD_X.y - 0.15]:
		var z := Z_RANGE.x
		while z < Z_RANGE.y:
			if rng.randf() < 0.8:
				_decal(TEX + "marking_white.png", Vector3(x, gy(x, z + 3.0), z + 3.0), 0.14, 6.0, Color(1, 1, 1, rng.randf_range(0.45, 0.85)))
			z += 6.0
	# potholes: broken edges round standing water
	for i in 7:
		var x := rng.randf_range(ROAD_X.x + 0.6, ROAD_X.y - 0.6)
		var z := rng.randf_range(Z_RANGE.x, Z_RANGE.y)
		var s := rng.randf_range(0.6, 1.2)
		var turn := Vector3(cos(i * 2.1), 0, sin(i * 2.1))
		_decal(TEX + "crack.png", Vector3(x, gy(x, z), z), s * 1.8, s * 1.8, Color(0.55, 0.55, 0.55), turn)
		_decal(TEX + "oil_stain.png", Vector3(x, gy(x, z), z), s, s * 0.8, Color(0.3, 0.3, 0.3, 0.9), turn)
		_decal(TEX + "puddle.png", Vector3(x, gy(x, z), z), s * 0.8, s * 0.6, Color(1, 1, 1, 0.95), turn)
	# puddles along the lanes, skid marks where something braked hard
	for i in 6:
		var x := rng.randf_range(ROAD_X.x + 0.3, ROAD_X.y - 0.3)
		var z := rng.randf_range(Z_RANGE.x, Z_RANGE.y)
		_decal(TEX + "puddle.png", Vector3(x, gy(x, z), z), rng.randf_range(1.0, 2.2), rng.randf_range(1.6, 3.2), Color(1, 1, 1, 0.9))
	for lane: float in [5.2, 6.4]:
		_decal(TEX + "tyre_marks.png", Vector3(lane, gy(lane, 86.0), 86.0), 0.5, 9.0, Color(1, 1, 1, 0.8), Vector3(0.06, 0, -1).normalized(), 1.2)
	# storm drains at the kerb line
	var k := MillKit.new()
	for d: Vector2 in [Vector2(ROAD_X.x + 0.25, 90.0), Vector2(ROAD_X.y - 0.25, 104.0), Vector2(ROAD_X.x + 0.25, 114.0)]:
		var y := gy(d.x, d.y)
		k.box("iron", Vector3(d.x - 0.22, y - 0.02, d.y - 0.4), Vector3(d.x + 0.22, y + 0.012, d.y + 0.4), MillProps.RUST)
		k.box("dark", Vector3(d.x - 0.19, y + 0.008, d.y - 0.36), Vector3(d.x + 0.19, y + 0.01, d.y + 0.36))
		PhotoTextures.card(self, "metal_grating.png", Vector3(d.x, y + 0.016, d.y), Basis(Vector3.RIGHT, -PI / 2.0), Vector2(0.4, 0.74))
		_decal(HOUSE + "rust_stain.png", Vector3(d.x, y, d.y + 0.9), 0.5, 1.2, Color(1, 1, 1, 0.7), Vector3(0, 0, -1), 0.6)
	k.build(self, "road_drains", false)


# --- The verges ---------------------------------------------------------------------------

func _verges() -> void:
	var weeds: Array = []
	var grass: Array = []
	var z := Z_RANGE.x
	while z < Z_RANGE.y:
		for side in 2:
			var x := ROAD_X.x - rng.randf_range(-0.05, 0.4) if side == 0 else ROAD_X.y + rng.randf_range(-0.05, 0.2)
			var p := Vector3(x, gy(x, z), z)
			if rng.randf() < 0.55:
				weeds.append(wp.plant(p, 0.9))
			if rng.randf() < 0.6:
				grass.append(wp.plant(p + Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.3, 0.3)), 0.8))
			if rng.randf() < 0.3:
				var lx := ROAD_X.x + 0.4 if side == 0 else ROAD_X.y - 0.4
				_decal(PhotoTextures.GEN + "fallen_leaves_ground.png", Vector3(lx, gy(lx, z), z), 0.9, rng.randf_range(1.4, 2.6), Color(0.85, 0.8, 0.74))
		z += rng.randf_range(0.8, 1.6)
	wp.scatter(wp._weed_mesh, weeds, "road_weeds")
	stats["weed_cards"] = PhotoTextures.weed_cards(self, weeds, rng, "road_weed_cards", 0.6)
	wp.scatter(wp._grass_mesh, grass, "road_grass")
	stats["weeds"] = weeds.size()
	# white marker posts down the west verge, a reflector on each
	var k := MillKit.new()
	for pz: float in [60.5, 68.0, 76.0, 86.0, 101.0, 109.0, 116.5]:
		var x := ROAD_X.x - 0.75
		var y := gy(x, pz)
		var tilt := Basis(Vector3.FORWARD, rng.randf_range(-0.08, 0.08)) * Basis(Vector3.RIGHT, rng.randf_range(-0.06, 0.06))
		k.obox("painted", Transform3D(tilt, Vector3(x, y + 0.5, pz)), Vector3(0.1, 1.1, 0.1), Color(0.9, 0.9, 0.86))
		k.obox("painted", Transform3D(tilt, Vector3(x + 0.052, y + 0.85, pz)), Vector3(0.005, 0.16, 0.06), Color(1.0, 0.55, 0.05))
		k.obox("painted", Transform3D(tilt, Vector3(x, y + 0.75, pz)), Vector3(0.106, 0.07, 0.106), Color(0.12, 0.12, 0.12))
	k.build(self, "road_marker_posts")


# --- Signs --------------------------------------------------------------------------------

## A road sign: a board on posts, lettered on the side facing `yaw`.
func road_sign(k: MillKit, at: Vector3, yaw: float, size: Vector2, board: Color, ink: Color, text: String, font := 64, posts := 2,
		diamond := false) -> void:
	var b := Basis(Vector3.UP, yaw)
	var y := gy(at.x, at.z)
	var mid := Vector3(at.x, y + 1.6 + size.y * 0.5, at.z)
	var xs: Array = [0.0] if posts == 1 else [-size.x * 0.35, size.x * 0.35]
	for px: float in xs:
		k.obox("painted", Transform3D(b, Vector3(at.x, y, at.z) + b * Vector3(px, 0.85 + size.y * 0.25, -0.04)), Vector3(0.07, 1.7 + size.y * 0.5, 0.07),
			Color(0.55, 0.56, 0.55))
	var board_b := b * Basis(Vector3.BACK, PI / 4.0) if diamond else b
	k.obox("painted", Transform3D(board_b, mid), Vector3(size.x, size.y, 0.03), board)
	var label := Label3D.new()
	label.text = text
	label.font_size = font
	label.pixel_size = 0.005
	label.modulate = ink
	label.outline_size = 0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.transform = Transform3D(b, mid + b * Vector3(0, 0, 0.018))
	add_child(label)


func _signs() -> void:
	var k := MillKit.new()
	# coming from town (facing -z, towards someone walking south from Mill Road... seen from z < sign)
	road_sign(k, Vector3(8.4, 0, 63.5), PI, Vector2(1.9, 0.8), Color(0.12, 0.36, 0.2), Color(0.95, 0.95, 0.9), "HALDEN MILLS\n1/2 MILE")
	road_sign(k, Vector3(-1.5, 0, 75.0), PI, Vector2(0.7, 0.9), Color(0.92, 0.92, 0.88), Color(0.08, 0.08, 0.08), "SPEED\nLIMIT\n25", 52, 1)
	road_sign(k, Vector3(8.4, 0, 104.0), PI, Vector2(0.85, 0.85), Color(0.95, 0.75, 0.12), Color(0.08, 0.08, 0.06), "TRUCKS\nTURNING", 44, 1, true)
	# going back up to town
	road_sign(k, Vector3(-1.5, 0, 115.0), 0.0, Vector2(1.6, 0.7), Color(0.12, 0.36, 0.2), Color(0.95, 0.95, 0.9), "ASHGROVE\nTOWN CENTER")
	# a mile post
	var y := gy(-1.1, 90.0)
	k.box("painted", Vector3(-1.15, y, 89.97), Vector3(-1.05, y + 0.9, 90.03), Color(0.12, 0.36, 0.2))
	var mp := Label3D.new()
	mp.text = "M\n2"
	mp.font_size = 40
	mp.pixel_size = 0.004
	mp.modulate = Color(0.95, 0.95, 0.9)
	mp.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-1.04, y + 0.65, 90.0))
	add_child(mp)
	k.build(self, "road_signs")


# --- What gets thrown out of cars ---------------------------------------------------------------

func _litter() -> void:
	var k := MillKit.new()
	# bin bags, split
	for b: Vector2 in [Vector2(-1.3, 82.0), Vector2(-1.5, 83.0), Vector2(-1.4, 105.5)]:
		var y := gy(b.x, b.y)
		for i in 3:
			k.obox("plastic", Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)),
				Vector3(b.x + rng.randf_range(-0.12, 0.12), y + 0.16 + i * 0.07, b.y + rng.randf_range(-0.12, 0.12))),
				Vector3(rng.randf_range(0.35, 0.5), rng.randf_range(0.25, 0.35), rng.randf_range(0.3, 0.45)), Color(0.35, 0.35, 0.36))
	# cans and bottles along both verges
	for i in 22:
		var side := i % 2
		var x := ROAD_X.x - rng.randf_range(0.1, 1.2) if side == 0 else ROAD_X.y + rng.randf_range(0.0, 0.4)
		var z := rng.randf_range(Z_RANGE.x, Z_RANGE.y)
		var y := gy(x, z)
		var axis := Vector3(cos(i * 1.9), 0, sin(i * 1.9))
		if i % 3 == 0:
			k.cylinder("glass_clear", Vector3(x, y + 0.035, z), axis * 0.24, 0.035, 8)
		else:
			k.cylinder("plate", Vector3(x, y + 0.033, z), axis * 0.12, 0.033, 8, [Color(0.7, 0.15, 0.1), Color(0.75, 0.75, 0.7), Color(0.2, 0.35, 0.6)][i % 3] as Color)
	# an old tyre on the east verge, beyond the rail; a drum rolled into the ditch
	var ty := Vector3(8.6, gy(8.6, 71.0), 71.0)
	k.cylinder("rubber", ty + Vector3(0, 0.02, 0), Vector3(0.05, 0.2, 0.02), 0.34, 18, Color(0.25, 0.25, 0.25))
	k.cylinder("dark", ty + Vector3(0, 0.03, 0), Vector3(0.05, 0.2, 0.02), 0.2, 14)
	var dr := Vector3(9.3, gy(9.3, 89.0), 89.0)
	k.cylinder("iron", dr + Vector3(-0.42, 0.29, 0), Vector3(0.86, 0.0, 0.1), 0.29, 16, MillProps.RUST, true, -1.0, true)
	# a broken pallet and a fallen branch on the west verge
	MillProps.pallet(k, Vector3(-1.9, gy(-1.9, 97.0) + 0.02, 97.0), 0.6, false, false)
	var bz := 99.5
	var by := gy(-1.2, bz)
	k.rod("wood", Vector3(-2.6, by + 0.06, bz - 0.8), Vector3(-0.4, by + 0.05, bz + 0.6), 0.06, 7, Color(0.4, 0.33, 0.25))
	k.rod("wood", Vector3(-1.4, by + 0.06, bz - 0.05), Vector3(-0.9, by + 0.3, bz - 0.7), 0.025, 5, Color(0.4, 0.33, 0.25))
	k.rod("wood", Vector3(-1.0, by + 0.05, bz + 0.2), Vector3(-0.3, by + 0.25, bz + 0.1), 0.02, 5, Color(0.4, 0.33, 0.25))
	k.build(self, "road_litter")
