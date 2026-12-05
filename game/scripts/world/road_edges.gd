class_name RoadEdges
extends RefCounted
## Where Ashgrove's road meets its curbs, sidewalks and yards (WorldPass.build
## calls attach() after town_details):
##
## - leaves: the broad leaf-pile mounds by the road give way to drifts banked
##   against what stopped them, the curb face in the gutter or the fence at
##   the back of the sidewalk: packed deep at the foot, thinning to single
##   leaves a metre or two out. Short drifts line the gutters between them;
## - water: the road dries to a matte grey, and stays wet where water sits,
##   in the gutters along the curbs, round the potholes and puddles of the plan
##   and along the seams of the patched repairs (dark, glossy decals);
## - the double yellow: rubbed thin where cars cut across it at the junction,
##   and broken where crack sealer has been run over it; the Mill Road dash
##   worn off its repair patch; the crossing's bars worn in the wheel tracks;
## - the gate of 14 Ashgrove: its two posts with caps, the hinge pins its
##   straps hang on, the keeper its latch drops into; the path to the porch
##   trodden dark down the middle, the lawn worn bare where feet cut the
##   corners, and the arc the sagging gate has scraped.
##
## Everything is placed from the town's own ground and plan
## (projects/03-town/plan.py), at load, so a re-exported town keeps it.

const GEN := "res://assets/town/textures/gen/"
const TEX := "res://assets/town/textures/"
## Where the road edges are dressed: Ashgrove and the top of Mill Road (x, z).
const AREA := Rect2(-31.5, 0.0, 73.0, 48.0)
## plan.LEAF_PILES by the road, in Godot x, z (the two in the yards stay).
const ROAD_PILES := [Vector2(-6.5, 8.0), Vector2(0.3, 9.0), Vector2(8.8, 10.5), Vector2(-2.2, 18.6), Vector2(8.0, 19.0),
	Vector2(14.0, 9.0), Vector2(-12.0, 20.4), Vector2(-0.9, 26.0), Vector2(7.8, 29.5)]
## plan.POTHOLES and plan.PUDDLES (x, z, radius).
const POTHOLES := [Vector3(-1.6, 12.4, 0.35), Vector3(10.8, 11.4, 0.45), Vector3(5.6, 21.8, 0.4), Vector3(1.6, 31.0, 0.5),
	Vector3(-14.0, 16.8, 0.3), Vector3(28.5, 15.0, 0.4)]
const PUDDLES := [Vector3(1.2, 11.0, 1.1), Vector3(5.9, 17.3, 1.4), Vector3(11.0, 11.3, 0.9), Vector3(2.2, 24.0, 1.6),
	Vector3(-10.5, 17.2, 1.2), Vector3(4.9, 33.5, 1.3), Vector3(17.8, 13.0, 1.0), Vector3(-21.0, 11.0, 1.1)]
## The road's patched repairs (road_patches): x0, z0, x1, z1.
const PATCHES := [Rect2(-7.0, 11.4, 4.0, 2.1), Rect2(8.0, 15.2, 4.6, 1.7), Rect2(2.0, 23.5, 3.0, 3.5), Rect2(24.0, 10.9, 3.5, 1.9),
	Rect2(4.2, 41.0, 2.4, 5.0)]
## Ashgrove's double yellow runs at z 13.98..14.08 and 14.22..14.32; it stops
## either side of the junction at x -1 and 8.
const CENTRE_Z := 14.15
## Where crack sealer was run across the street (x), over the double yellow.
const SEALER_X := [-9.4, 12.3, 22.5, 33.8]
## 14 Ashgrove's gate (projects/03-town/tk/detail.py gate()): the gap in the
## fence is x 0.925..2.625 at z 8.35, hinged on the east side, swung 118 deg.
const GATE := Vector3(1.775, -0.45, 8.35)
const STEPS_Z := 2.86       # the foot of the porch steps

var wp: WorldPass
var rng := RandomNumberGenerator.new()
var stats := {"piles_replaced": 0, "drifts": 0, "leaves": 0, "wet": 0, "line_wear": 0, "sealer": 0, "gate": 0}
var _leaf_xf := [[], [], [], []]        # per atlas cell: [Transform3D, Color]
var _mound := SurfaceTool.new()
var _decals: Node3D
static var _tex := {}


static func attach(world_pass: WorldPass) -> Dictionary:
	if world_pass.town == null:
		return {}
	var r := RoadEdges.new()
	r.wp = world_pass
	return r.build()


func build() -> Dictionary:
	var t0 := Time.get_ticks_msec()
	rng.seed = 2210
	_decals = Node3D.new()
	_decals.name = "RoadEdges"
	wp.add_child(_decals)
	_mound.begin(Mesh.PRIMITIVE_TRIANGLES)
	var kerbs: Array = []
	for k: Array in wp._kerb_segments():
		var m: Vector3 = ((k[0] as Vector3) + (k[1] as Vector3)) * 0.5
		if AREA.has_point(Vector2(m.x, m.z)):
			kerbs.append(k)
	_replace_piles(kerbs)
	_gutters(kerbs)
	_loose_leaves()
	_commit_leaves()
	_wet(kerbs)
	_line_wear()
	_gate()
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


# --- Leaves ---------------------------------------------------------------------------------------

## The leaf-pile mounds by the road go (their copies in the town's
## MultiMesh shrink to nothing); a drift takes each one's place.
func _replace_piles(kerbs: Array) -> void:
	# (the town's chunks of one mesh share a name, so Godot renames all but
	# the first: find them by their mesh, "town_kit_leaf_pile_<n>")
	for mm in wp.town.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := mm as MultiMeshInstance3D
		var m := mmi.multimesh
		if m == null or m.mesh == null or not "leaf_pile" in String(m.mesh.resource_name):
			continue
		for i in m.instance_count:
			var at := mmi.global_transform * m.get_instance_transform(i).origin
			for p: Vector2 in ROAD_PILES:
				if Vector2(at.x, at.z).distance_to(p) < 0.4:
					m.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), m.get_instance_transform(i).origin - Vector3.UP * 2.0))
					stats["piles_replaced"] += 1
	if stats["piles_replaced"] == 0:
		push_warning("RoadEdges: no leaf-pile copies found at the plan's roadside piles")
	for p: Vector2 in ROAD_PILES:
		var near := _nearest_kerb(kerbs, p)
		if near.is_empty():
			continue
		var foot: Vector3 = near[0]
		var along: Vector3 = near[1]
		var out: Vector3 = near[2]
		var hit := wp._surface(p.x, p.y)
		if hit.is_empty():
			continue
		if hit[0] == "ground_road":
			# in the gutter: banked against the curb face
			_drift(foot, along, out, rng.randf_range(2.2, 3.4), 1.0)
		else:
			# on the sidewalk: blown to its back, against the fence or the lawn's edge
			var back := foot - out * 0.3
			var y := float(hit[1])
			for i in 14:
				var q := foot - out * (0.4 + i * 0.15)
				var h := wp._surface(q.x, q.z)
				if h.is_empty() or h[0] != "ground_sidewalks":
					break
				back = q
				y = h[1]
			back.y = y
			_drift(back, along, -out, rng.randf_range(1.8, 3.0), 0.8)


## The kerb nearest to p: [foot point, along, out into the road].
func _nearest_kerb(kerbs: Array, p: Vector2) -> Array:
	var best := INF
	var out := []
	for k: Array in kerbs:
		var a: Vector3 = k[0]
		var b: Vector3 = k[1]
		var ab := b - a
		var t := clampf((Vector3(p.x, a.y, p.y) - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		var f := a + ab * t
		var d := Vector2(f.x, f.z).distance_to(p)
		if d < best:
			best = d
			out = [f, ab.normalized(), k[2]]
	return out if best < 3.0 else []


## A drift banked against a line through `foot` (running `along`), spreading
## `out`: packed at the foot in a low mound, thinning to single leaves.
func _drift(foot: Vector3, along: Vector3, out: Vector3, length: float, amount: float) -> void:
	stats["drifts"] += 1
	var dense := int(420 * amount * length / 2.6)
	var loose := int(200 * amount * length / 2.6)
	var hmax := rng.randf_range(0.045, 0.075)
	for i in dense + loose:
		var packed := i < dense
		var s := length * 0.5 * (rng.randf() + rng.randf() - 1.0)
		var bell := 1.0 - pow(2.0 * s / length, 2.0)
		var t := absf(rng.randfn(0.0, 0.11)) * (0.6 + 0.4 * bell) if packed else 0.22 + minf(-log(maxf(rng.randf(), 1e-4)) * 0.38, 2.0)
		if not packed:
			s *= 1.0 + t * 0.5            # the loose ones fan out
		var p := foot + along * s + out * (t + 0.02)
		var lift := 0.004
		if packed:
			lift += hmax * maxf(0.0, 1.0 - t / 0.32) * maxf(bell, 0.0) * rng.randf_range(0.3, 1.0)
		_leaf(p + Vector3.UP * lift, 35.0 if packed else 12.0, 0.6 if packed and t < 0.08 else 0.85)
	# the mound under the packed leaves, so no road shows between them
	var n := 10
	for k in n:
		var s0 := -length * 0.5 + length * k / n
		var s1 := -length * 0.5 + length * (k + 1) / n
		var h0 := hmax * 0.7 * maxf(0.0, 1.0 - pow(2.0 * s0 / length, 2.0))
		var h1 := hmax * 0.7 * maxf(0.0, 1.0 - pow(2.0 * s1 / length, 2.0))
		var w0 := 0.3 * (0.5 + 0.5 * maxf(0.0, 1.0 - pow(2.0 * s0 / length, 2.0)))
		var w1 := 0.3 * (0.5 + 0.5 * maxf(0.0, 1.0 - pow(2.0 * s1 / length, 2.0)))
		var a := foot + along * s0 + Vector3.UP * (h0 + 0.002)
		var b := foot + along * s1 + Vector3.UP * (h1 + 0.002)
		var c := foot + along * s1 + out * w1 + Vector3.UP * 0.002
		var d := foot + along * s0 + out * w0 + Vector3.UP * 0.002
		var nrm := (out * maxf(h0, 0.01) + Vector3.UP * 0.3).normalized()
		for v: Vector3 in [a, c, b, a, d, c]:
			_mound.set_normal(nrm)
			_mound.set_uv(Vector2(v.x, v.z) * 1.4)
			_mound.add_vertex(v)


## Short drifts along the gutters, wherever the wind left them.
func _gutters(kerbs: Array) -> void:
	for k: Array in kerbs:
		var a: Vector3 = k[0]
		var b: Vector3 = k[1]
		var out: Vector3 = k[2]
		var len := (b - a).length()
		var along := (b - a) / maxf(len, 0.001)
		var s := rng.randf_range(0.0, 3.0)
		while s < len:
			var l := rng.randf_range(0.6, 1.8)
			if rng.randf() < 0.5:
				_drift(a + along * minf(s + l * 0.5, len), along, out, l, rng.randf_range(0.18, 0.4))
			s += l + rng.randf_range(1.5, 5.5)


## Single leaves blown across the road and sidewalks.
func _loose_leaves() -> void:
	for i in 1400:
		var x := rng.randf_range(AREA.position.x, AREA.end.x)
		var z := rng.randf_range(AREA.position.y, AREA.end.y)
		var hit := wp._surface(x, z)
		if hit.is_empty() or not String(hit[0]) in ["ground_road", "ground_sidewalks", "ground_paths"]:
			continue
		_leaf(Vector3(x, float(hit[1]) + 0.004, z), 8.0, 0.9)


func _leaf(at: Vector3, tilt_deg: float, tone: float) -> void:
	var cell := rng.randi() % 4
	var size := rng.randf_range(0.11, 0.17)
	var b := Basis(Vector3.UP, rng.randf() * TAU)
	b = b * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-tilt_deg, tilt_deg)))
	b = b * Basis(Vector3.FORWARD, deg_to_rad(rng.randf_range(-tilt_deg, tilt_deg)))
	b = b.scaled(Vector3.ONE * size)
	var k := tone * rng.randf_range(0.7, 1.12)
	var warm := rng.randf_range(0.92, 1.08)
	(_leaf_xf[cell] as Array).append([Transform3D(b, at), Color(k * warm, k, k / warm)])
	stats["leaves"] += 1


func _commit_leaves() -> void:
	var mat := _leaf_material()
	for cell in 4:
		var list: Array = _leaf_xf[cell]
		if list.is_empty():
			continue
		# 16 m squares, so the far ones are not drawn
		var chunks := {}
		for e: Array in list:
			var o: Vector3 = (e[0] as Transform3D).origin
			var key := Vector2i(floori(o.x / 16.0), floori(o.z / 16.0))
			if not chunks.has(key):
				chunks[key] = []
			(chunks[key] as Array).append(e)
		var mesh := _leaf_mesh(cell)
		for key: Vector2i in chunks:
			var group: Array = chunks[key]
			var centre := Vector3((key.x + 0.5) * 16.0, 0.0, (key.y + 0.5) * 16.0)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = mesh
			mm.instance_count = group.size()
			for i in group.size():
				var xf: Transform3D = group[i][0]
				mm.set_instance_transform(i, Transform3D(xf.basis, xf.origin - centre))
				mm.set_instance_color(i, group[i][1])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "edge_leaves_%d_%d_%d" % [cell, key.x, key.y]
			mmi.multimesh = mm
			mmi.material_override = mat
			mmi.position = centre
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = 48.0
			mmi.visibility_range_end_margin = 6.0
			_decals.add_child(mmi)
	var mound := MeshInstance3D.new()
	mound.name = "leaf_mounds"
	mound.mesh = _mound.commit()
	var mm_mat := StandardMaterial3D.new()
	mm_mat.albedo_texture = load(GEN + "fallen_leaves_ground.png")
	mm_mat.albedo_color = Color(0.62, 0.52, 0.42)
	mm_mat.roughness = 0.9
	mm_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mm_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mound.material_override = mm_mat
	mound.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_decals.add_child(mound)


## One leaf of the town's leaf sheet (2 x 2 leaves), creased down its midrib.
static func _leaf_mesh(cell: int) -> Mesh:
	var cu := 0.5 * (cell % 2)
	var cv := 0.5 * (cell / 2)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lift := 0.08
	var pts := [Vector3(-0.5, 0, 0.5), Vector3(0, lift, 0.5), Vector3(0.5, 0, 0.5),
		Vector3(-0.5, 0, -0.5), Vector3(0, lift, -0.5), Vector3(0.5, 0, -0.5)]
	var uvs := [Vector2(cu, cv + 0.5), Vector2(cu + 0.25, cv + 0.5), Vector2(cu + 0.5, cv + 0.5),
		Vector2(cu, cv), Vector2(cu + 0.25, cv), Vector2(cu + 0.5, cv)]
	for tri: Array in [[0, 4, 1], [0, 3, 4], [1, 5, 2], [1, 4, 5]]:
		for i: int in tri:
			st.set_normal(Vector3.UP)
			st.set_uv(uvs[i])
			st.add_vertex(pts[i])
	return st.commit()


static func _leaf_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX + "leaf_sheet.png")
	m.normal_enabled = true
	m.normal_texture = load(TEX + "leaf_sheet_nor.png")
	m.vertex_color_use_as_albedo = true
	m.alpha_scissor_threshold = 0.5
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.82
	m.backlight_enabled = true
	m.backlight = Color(0.3, 0.22, 0.1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


# --- Water -----------------------------------------------------------------------------------------

## Dark and glossy where water sits: the gutters, round potholes and
## puddles, along the seams of the patches.
func _wet(kerbs: Array) -> void:
	for k: Array in kerbs:
		var a: Vector3 = k[0]
		var b: Vector3 = k[1]
		var out: Vector3 = k[2]
		var len := (b - a).length()
		var along := (b - a) / maxf(len, 0.001)
		var s := rng.randf_range(0.0, 2.0)
		while s < len - 0.5:
			var l := rng.randf_range(1.4, 4.2)
			if rng.randf() < 0.62:
				var mid := a + along * minf(s + l * 0.5, len - 0.3) + out * rng.randf_range(0.22, 0.34)
				_wet_decal(mid, along, l, rng.randf_range(0.45, 0.75), 0.9, 1)
			s += l + rng.randf_range(0.8, 3.5)
	for h: Vector3 in POTHOLES:
		if AREA.has_point(Vector2(h.x, h.y)):
			_wet_decal(_ground(h.x, h.y), Vector3(cos(rng.randf() * TAU), 0, sin(rng.randf() * TAU)), h.z * 3.4, h.z * 2.8, 0.85, 0)
	for p: Vector3 in PUDDLES:
		if AREA.has_point(Vector2(p.x, p.y)):
			_wet_decal(_ground(p.x, p.y), Vector3(cos(rng.randf() * TAU), 0, sin(rng.randf() * TAU)), p.z * 2.6, p.z * 2.0, 0.8, 0)
	for r: Rect2 in PATCHES:
		if not AREA.intersects(r):
			continue
		# water stands along the downhill seam: the edge nearer a curb
		var horizontal := r.size.x > r.size.y
		if horizontal:
			var z := r.position.y if absf(r.position.y - 10.2) < absf(r.end.y - 18.1) else r.end.y
			_wet_decal(_ground(r.get_center().x, z), Vector3.RIGHT, r.size.x * 0.95, 0.32, 0.8, 1)
		else:
			var x := r.position.x if absf(r.position.x) < absf(r.end.x - 7.0) else r.end.x
			_wet_decal(_ground(x, r.get_center().y), Vector3.BACK, r.size.y * 0.95, 0.32, 0.8, 1)


func _ground(x: float, z: float) -> Vector3:
	var h := wp._surface(x, z)
	return Vector3(x, float(h[1]) if not h.is_empty() else -0.53, z)


## A wet patch at `at`, `length` along `along` and `width` across.
## `kind` 0: a round halo; 1: a strip.
func _wet_decal(at: Vector3, along: Vector3, length: float, width: float, strength: float, kind: int) -> void:
	var d := Decal.new()
	var variant := rng.randi() % 3
	d.texture_albedo = _wet_texture(kind, variant)
	d.texture_orm = _wet_orm()
	d.modulate = Color(1, 1, 1, strength)
	d.size = Vector3(length, 0.5, width)
	var x := along.normalized()
	d.transform = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), at)
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.normal_fade = 0.5
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 60.0
	d.distance_fade_length = 12.0
	d.sorting_offset = -1.0
	_decals.add_child(d)
	stats["wet"] += 1


static func _wet_texture(kind: int, variant: int) -> Texture2D:
	var key := "wet_%d_%d" % [kind, variant]
	if _tex.has(key):
		return _tex[key]
	var w := 256 if kind == 1 else 128
	var h := 64 if kind == 1 else 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = 31 + variant * 7 + kind * 101
	n.frequency = 0.035
	n.fractal_octaves = 4
	for y in h:
		for x in w:
			var u := (x + 0.5) / w * 2.0 - 1.0
			var v := (y + 0.5) / h * 2.0 - 1.0
			var shape: float
			if kind == 1:
				# a strip: wettest along its middle line, ends ragged
				shape = (1.0 - smoothstep(0.35, 1.0, absf(v))) * (1.0 - smoothstep(0.7, 1.0, absf(u)))
			else:
				var r := sqrt(u * u + v * v)
				shape = 1.0 - smoothstep(0.35, 1.0, r)
			var noise := n.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf((shape * 1.5 - 0.2 + (noise - 0.5) * 0.8) * 2.2, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.03, 0.031, 0.034, a))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t


## Wet, not a mirror (roughness 0.18): a sheen at a grazing look, no metal.
static func _wet_orm() -> Texture2D:
	if _tex.has("wet_orm"):
		return _tex["wet_orm"]
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 0.18, 0.0, 1.0))
	var t := ImageTexture.create_from_image(img)
	_tex["wet_orm"] = t
	return t


# --- Paint -----------------------------------------------------------------------------------------

func _line_wear() -> void:
	# cars cutting the corner at the junction rub the double yellow thin
	for x0: float in [-3.6, 8.0]:
		var at := _ground(x0 + 1.3, CENTRE_Z)
		_paint_decal(at + Vector3.UP * 0.01, Vector3.RIGHT, 2.8, 0.55, 0, 0.85)
	# crack sealer run across the street, the paint broken where it crosses
	for x: float in SEALER_X:
		var at := _ground(x, 14.15)
		_sealer(Vector3(x, at.y, 14.15))
		_paint_decal(at + Vector3.UP * 0.01, Vector3.RIGHT, 0.45, 0.5, 1, 1.0)
	# the Mill Road dash runs onto the patch at z 23.5: worn off it
	_paint_decal(_ground(3.5, 23.85) + Vector3.UP * 0.01, Vector3.BACK, 0.9, 0.3, 1, 0.9)
	# the crossing's bars worn in the wheel tracks (Mill Road, z 19.3..21.4)
	for x: float in [1.35, 2.75, 4.25, 5.65]:
		_paint_decal(_ground(x, 20.35) + Vector3.UP * 0.01, Vector3.BACK, 2.6, 0.55, 0, 0.7)


## Asphalt grey over the paint: `kind` 0 streaked along the wheels' path,
## 1 a band with ragged edges.
func _paint_decal(at: Vector3, along: Vector3, length: float, width: float, kind: int, strength: float) -> void:
	var d := Decal.new()
	d.texture_albedo = _wear_texture(kind)
	d.modulate = Color(1, 1, 1, strength)
	d.size = Vector3(length, 0.3, width)
	var x := along.normalized()
	d.transform = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), at)
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 50.0
	d.distance_fade_length = 10.0
	d.sorting_offset = 1.0
	_decals.add_child(d)
	stats["line_wear"] += 1


static func _wear_texture(kind: int) -> Texture2D:
	var key := "wear_%d" % kind
	if _tex.has(key):
		return _tex[key]
	var w := 256
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = 77 + kind
	n.frequency = 0.06
	n.fractal_octaves = 3
	for y in h:
		for x in w:
			var u := (x + 0.5) / w * 2.0 - 1.0
			var v := (y + 0.5) / h * 2.0 - 1.0
			var a: float
			if kind == 0:
				# streaks along u: sample the noise stretched 8 times along
				var streak := n.get_noise_2d(x * 0.12, y * 1.0) * 0.5 + 0.5
				a = clampf((streak - 0.32) * 2.2, 0.0, 1.0) * (1.0 - smoothstep(0.5, 1.0, absf(u)))
			else:
				var edge := absf(u) + (n.get_noise_2d(x, y)) * 0.35
				a = 1.0 - smoothstep(0.55, 0.85, edge)
			a *= 1.0 - smoothstep(0.8, 1.0, absf(v))
			img.set_pixel(x, y, Color(0.105, 0.105, 0.1, a))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t


## A wavering strip of black sealer across the street (z 10.3..18.0).
func _sealer(centre: Vector3) -> void:
	var d := Decal.new()
	d.texture_albedo = _sealer_texture()
	var orm := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	orm.fill(Color(1.0, 0.32, 0.0, 1.0))
	d.texture_orm = ImageTexture.create_from_image(orm)
	d.size = Vector3(0.5, 0.3, 7.7)
	d.transform = Transform3D(Basis.IDENTITY, centre + Vector3(rng.randf_range(-0.1, 0.1), 0.01, 0.0))
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 50.0
	d.distance_fade_length = 10.0
	d.sorting_offset = 2.0
	_decals.add_child(d)
	stats["sealer"] += 1


static func _sealer_texture() -> Texture2D:
	if _tex.has("sealer"):
		return _tex["sealer"]
	var w := 32
	var h := 512
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.012
	for y in h:
		var centre := 0.5 + n.get_noise_1d(y) * 0.5          # wanders across the strip
		var half := 0.09 + 0.05 * (n.get_noise_1d(y * 3.0 + 400.0) * 0.5 + 0.5)
		for x in w:
			var u := (x + 0.5) / w
			var a := 1.0 - smoothstep(half * 0.7, half, absf(u - centre))
			img.set_pixel(x, y, Color(0.02, 0.02, 0.022, a * 0.95))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex["sealer"] = t
	return t


# --- The gate of 14 Ashgrove ---------------------------------------------------------------------------

func _gate() -> void:
	var k := MillKit.new()
	var g := GATE.y
	var white := Color(0.9, 0.88, 0.82)
	var iron := Color(0.32, 0.24, 0.18)
	var zf := GATE.z - 0.045                   # the posts stand behind the pickets' line
	for px: float in [GATE.x - 0.85 - 0.05, GATE.x + 0.85 + 0.05]:
		k.box("painted", Vector3(px - 0.045, g - 0.02, zf - 0.045), Vector3(px + 0.045, g + 1.12, zf + 0.045), white)
		# a cap that sheds the rain
		k.box("painted", Vector3(px - 0.065, g + 1.12, zf - 0.065), Vector3(px + 0.065, g + 1.15, zf + 0.065), white * 0.95)
		k.lathe("painted", Vector3(px, g + 1.15, zf), [Vector2(0.04, 0.0), Vector2(0.04, 0.02), Vector2(0.025, 0.06),
				Vector2(0.0, 0.075)], 8, white)
		# the grime splashed up its foot
		k.box("painted", Vector3(px - 0.047, g - 0.02, zf - 0.047), Vector3(px + 0.047, g + 0.14, zf + 0.047),
				Color(0.42, 0.4, 0.34))
	# the hinge post's two pins, where the strap hinges hang (0.3 and 0.75 up)
	var hx := GATE.x + 0.85
	for zr: float in [0.3, 0.75]:
		k.box("iron", Vector3(hx + 0.005, g + zr - 0.01, zf - 0.03), Vector3(hx + 0.012, g + zr + 0.06, zf + 0.03), iron)
		k.cylinder("iron", Vector3(hx - 0.005, g + zr - 0.02, GATE.z - 0.05), Vector3(0, 0.09, 0), 0.009, 8, iron * 0.8)
		k.box("iron", Vector3(hx - 0.01, g + zr + 0.015, GATE.z - 0.055), Vector3(hx + 0.012, g + zr + 0.03, zf - 0.02), iron)
	# the latch post's keeper: a hooked iron catch the latch bar drops into
	var lx := GATE.x - 0.85
	k.box("iron", Vector3(lx - 0.012, g + 0.57, zf - 0.028), Vector3(lx - 0.004, g + 0.71, zf + 0.028), iron)
	k.box("iron", Vector3(lx - 0.004, g + 0.6, zf - 0.02), Vector3(lx + 0.045, g + 0.615, zf + 0.02), iron)
	k.box("iron", Vector3(lx + 0.035, g + 0.615, zf - 0.02), Vector3(lx + 0.045, g + 0.66, zf + 0.02), iron)
	var trim := _town_material(["trim", "ext_trim"])
	for mi: MeshInstance3D in k.build(_decals, "gate_hardware"):
		if mi.name.ends_with("_painted") and trim:
			mi.material_override = trim     # painted like the fence it closes
	stats["gate"] = 1
	# the path to the porch: trodden dark down the middle
	var path_len := GATE.z - STEPS_Z
	var steps := 4
	for i in steps:
		var z := STEPS_Z + 0.4 + (path_len - 0.6) * (i + 0.5) / steps
		var d := wp.decal(GEN + "dirt_footprints.png", _ground(GATE.x + rng.randf_range(-0.08, 0.08), z) + Vector3.UP * 0.02,
				Vector3.DOWN, 0.75, path_len / steps + 0.25, 0.4, Color(0.75, 0.68, 0.6, 0.85), Vector3.FORWARD, 40.0)
		d.reparent(_decals)
	# grime carried in off the sidewalk, worst at the gate
	_blob(_ground(GATE.x, GATE.z - 0.3), 1.5, 1.0, Color(0.24, 0.19, 0.13), 0.45, 11)
	# the lawn worn bare where feet cut the corners: by the gate and the steps
	for side: float in [-1.0, 1.0]:
		_blob(_ground(GATE.x + side * 0.75, GATE.z - 0.9), 0.55, 1.4, Color(0.2, 0.15, 0.1), 0.85, 12 + int(side))
		_blob(_ground(GATE.x + side * 0.85, STEPS_Z + 0.35), 0.6, 0.9, Color(0.2, 0.15, 0.1), 0.8, 14 + int(side))
	# the arc the gate's sagging free end has scraped (closed across the gap,
	# swung 118 deg in towards the house)
	var arc := Decal.new()
	arc.texture_albedo = _arc_texture()
	arc.size = Vector3(3.4, 0.6, 3.4)
	arc.transform = Transform3D(Basis.IDENTITY, _ground(hx, GATE.z) + Vector3.UP * 0.05)
	arc.upper_fade = 0.3
	arc.lower_fade = 0.3
	arc.cull_mask = 1
	arc.distance_fade_enabled = true
	arc.distance_fade_begin = 40.0
	arc.distance_fade_length = 8.0
	_decals.add_child(arc)


func _town_material(names: Array) -> Material:
	for mi in wp.town.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i)
			if mat and mat.resource_name in names:
				return mat
	return null


## A ragged patch of colour on the ground (bare earth, grime), soft-edged.
func _blob(at: Vector3, w: float, l: float, col: Color, strength: float, seed_: int) -> void:
	var d := Decal.new()
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = 0.08
	for y in 64:
		for x in 64:
			var u := (x + 0.5) / 32.0 - 1.0
			var v := (y + 0.5) / 32.0 - 1.0
			var r := sqrt(u * u + v * v)
			var a := clampf((1.0 - smoothstep(0.3, 1.0, r)) * 1.4 + n.get_noise_2d(x, y) * 0.6 - 0.25, 0.0, 1.0)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	img.generate_mipmaps()
	d.texture_albedo = ImageTexture.create_from_image(img)
	d.modulate = Color(1, 1, 1, strength)
	d.size = Vector3(w, 0.5, l)
	d.transform = Transform3D(Basis.IDENTITY, at)
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 40.0
	d.distance_fade_length = 8.0
	_decals.add_child(d)


## The scraped arc: radius 1.3..1.55 m from the hinge, from the closed leaf
## (pointing west) round to the open one (118 deg in plan, towards the house).
static func _arc_texture() -> Texture2D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = 3
	n.frequency = 0.1
	for y in size:
		for x in size:
			var dx := ((x + 0.5) / size - 0.5) * 3.4
			var dz := ((y + 0.5) / size - 0.5) * 3.4
			var r := sqrt(dx * dx + dz * dz)
			var ang := rad_to_deg(atan2(-dz, dx))      # plan angle (Blender y is -z)
			if ang < 0.0:
				ang += 360.0
			var a := (1.0 - smoothstep(0.0, 0.12, absf(r - 1.42))) * (1.0 - smoothstep(170.0, 182.0, ang)) * smoothstep(112.0, 122.0, ang)
			a *= clampf(0.55 + n.get_noise_2d(x, y) * 0.6, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.14, 0.11, 0.08, a * 0.8))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
