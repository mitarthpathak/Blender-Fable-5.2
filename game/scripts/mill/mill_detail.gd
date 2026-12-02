class_name MillDetail
extends RefCounted
## The mill's old rooms, filled in (MillBuild.build calls build() last):
##
## A  receiving bay: a pipe run under the trusses; an electrical panel, its door
##    hanging open, conduit up from it; a chain hoist off a truss; a sack truck,
##    a broom, a tipped bucket; broken boards, flattened cartons, wool torn off
##    the bales; a roof leak with its puddle and its drip; rust run down from
##    the tin; grime along the walls; the dock number and a NO SMOKING plate.
## B  spinning hall: joists from the fallen floors leaning on the walls, heaps
##    of debris round the hole in the roof, cables hanging from the broken
##    floors, bobbin carts with their bobbins spilled, wool sacks, moss round
##    the puddle, rain run down the walls, oil under the frames.
## C  weaving shed: carts of cloth rolls along the aisle, racks of yarn cones
##    on the north wall, spools and cloth scraps between the loom rows, oil
##    under the looms, fire buckets by the arch, grime along the walls.

const F := MillBuild.F
const HOUSE := "res://assets/house/house_"
const TOWN := "res://assets/town/textures/"


static func build(mi: MillInterior, room_a: Node3D, deep: Node3D) -> void:
	var t0 := Time.get_ticks_msec()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4407
	_receiving(mi, room_a, rng)
	_spinning(mi, deep, rng)
	_weaving(mi, deep, rng)
	print("mill detail built in %d ms" % (Time.get_ticks_msec() - t0))


static func decal(root: Node3D, tex: String, at: Vector3, into: Vector3, w: float, h: float, depth := 0.4, tint := Color.WHITE,
		up := Vector3.UP, fade := 26.0) -> void:
	var d := MillBuild.decal(root, tex, at, into, w, h, depth, tint, up)
	d.distance_fade_begin = fade
	d.distance_fade_length = 8.0
	d.normal_fade = 0.5


## Grime along the foot of a wall from a to b (on the floor line), into the wall.
static func skirting_dirt(root: Node3D, a: Vector3, b: Vector3, into: Vector3, tint := Color(0.7, 0.66, 0.6, 0.9)) -> void:
	var length := a.distance_to(b)
	var n := maxi(1, int(ceil(length / 12.0)))
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		decal(root, HOUSE + "contact_dirt.png", p + Vector3(0, 0.25, 0), into, length / n, 0.5, 0.4, tint)


static func debris(k: MillKit, rng: RandomNumberGenerator, centre: Vector3, spread: Vector2, count: int, keys: Array) -> void:
	for i in count:
		var p := centre + Vector3(rng.randf_range(-spread.x, spread.x), 0, rng.randf_range(-spread.y, spread.y))
		var s := Vector3(rng.randf_range(0.08, 0.5), rng.randf_range(0.02, 0.12), rng.randf_range(0.06, 0.35))
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
		var key: String = keys[i % keys.size()]
		k.obox(key, Transform3D(b, p + Vector3(0, s.y * 0.45, 0)), s, Color(0.75, 0.72, 0.66) * rng.randf_range(0.8, 1.05))


static func bobbin(k: MillKit, at: Vector3, axis: Vector3, col: Color) -> void:
	k.cylinder("wood", at, axis * 0.22, 0.022, 8, Color(0.7, 0.58, 0.4))
	k.cylinder("fabric", at + axis * 0.03, axis * 0.16, 0.05, 10, col)


# --- A: the receiving bay -----------------------------------------------------------------

static func _receiving(mi: MillInterior, root: Node3D, rng: RandomNumberGenerator) -> void:
	var k := MillKit.new()
	var x0 := MillBuild.A_X.x
	var x1 := MillBuild.A_X.y
	var z0 := MillBuild.A_Z.x
	var z1 := MillBuild.A_Z.y
	var top := MillBuild.A_TOP
	# two pipes along the facade wall, under the trusses, on brackets
	for p: Array in [[1.25, 138.48, 0.07], [1.1, 138.62, 0.045]]:
		k.rod("painted", Vector3(x0 + 0.1, p[0], p[1]), Vector3(x1 - 0.1, p[0], p[1]), p[2], 10, Color(0.42, 0.46, 0.42))
	var bx := x0 + 0.8
	while bx < x1:
		k.box("iron", Vector3(bx - 0.03, 1.03, z0), Vector3(bx + 0.03, 1.33, 138.72), MillProps.RUST)
		bx += 2.4
	k.rod("painted", Vector3(x0 + 0.25, 1.25, 138.48), Vector3(x0 + 0.25, F, 138.48), 0.07, 10, Color(0.42, 0.46, 0.42))
	# the electrical panel on the south wall, its door hanging open
	var ep := Vector3(-2.4, F + 1.5, z1 - 0.12)
	k.box("painted", ep + Vector3(-0.45, -0.6, -0.1), ep + Vector3(0.45, 0.6, 0.12), Color(0.42, 0.44, 0.42), true)
	PhotoTextures.card(root, "breaker_panel.png", ep + Vector3(0, 0, -0.104), Basis(Vector3.UP, PI), Vector2(0.78, 1.06), 1, 0, false)
	k.obox("painted", Transform3D(Basis(Vector3.UP, 1.9), ep + Vector3(-0.594, 0, -0.526)), Vector3(0.9, 1.2, 0.025), Color(0.42, 0.44, 0.42))   # swung out on its hinge
	for cx: float in [-0.3, -0.1, 0.15, 0.32]:
		k.rod("painted", ep + Vector3(cx, 0.6, 0.0), Vector3(ep.x + cx, top, ep.z), 0.02, 6, Color(0.5, 0.5, 0.48))
	k.rod("rubber", ep + Vector3(0.1, -0.5, -0.12), ep + Vector3(0.35, -1.45, -0.6), 0.012, 4, Color(0.2, 0.2, 0.2))
	MillGuide.plaque(root, ep + Vector3(0, 0.78, -0.12), PI, "DANGER  440 V", Color(0.95, 0.78, 0.15), Color(0.1, 0.08, 0.05))
	# a chain hoist off the truss at x 11.1, its hook hanging low
	var hx := 11.1
	k.box("iron", Vector3(hx - 0.15, top - 0.6, 140.2), Vector3(hx + 0.15, top - 0.4, 140.5), MillProps.RUST)
	for c in 2:
		k.rod("iron", Vector3(hx - 0.06 + c * 0.12, top - 0.6, 140.35), Vector3(hx - 0.06 + c * 0.12, F + 1.4 + c * 0.6, 140.35), 0.01, 4, MillProps.RUST)
	k.box("iron", Vector3(hx - 0.1, F + 1.2, 140.28), Vector3(hx + 0.04, F + 1.42, 140.42), MillProps.RUST)
	k.obox("iron", Transform3D(Basis(Vector3.FORWARD, 0.4), Vector3(hx - 0.03, F + 1.1, 140.35)), Vector3(0.04, 0.18, 0.04), MillProps.RUST)
	# a sack truck by the pallets, a broom and a tipped bucket, a fire extinguisher
	var st := Vector3(10.2, F, 142.2)
	var sb := Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, -0.25)
	for s: float in [-0.2, 0.2]:
		k.rod("iron", st + sb * Vector3(s, 0.05, 0), st + sb * Vector3(s, 1.25, 0), 0.016, 6, Color(0.35, 0.4, 0.5))
		k.cylinder("rubber", st + sb * Vector3(s * 1.2, 0.12, -0.08), sb * Vector3(s * 0.25, 0, 0), 0.12, 12)
	k.obox("plate", Transform3D(sb, st + sb * Vector3(0, 0.02, 0.12)), Vector3(0.42, 0.02, 0.25), Color(0.5, 0.5, 0.48))
	k.rod("wood", Vector3(4.4, F, z1 - 0.1), Vector3(4.7, F + 1.35, z1 - 0.06), 0.014, 5, Color(0.6, 0.48, 0.3))
	k.obox("fabric", Transform3D(Basis(Vector3.FORWARD, 0.2), Vector3(4.38, F + 0.12, z1 - 0.12)), Vector3(0.32, 0.18, 0.06), Color(0.4, 0.34, 0.24))
	k.cylinder("painted", Vector3(-2.8, F + 0.17, 139.5), Vector3(0.36, 0.02, 0.1), 0.16, 12, Color(0.3, 0.4, 0.45), false, 0.13)
	k.cylinder("painted", Vector3(10.7, F + 0.25, z1 - 0.12), Vector3(0, 0.55, 0), 0.08, 10, Color(0.7, 0.1, 0.08))
	# broken boards, flattened cartons, wool torn off the bales
	debris(k, rng, Vector3(9.0, F, 139.6), Vector2(1.5, 0.6), 10, ["wood", "plywood", "wood"])
	for i in 5:
		k.obox("cardboard", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(rng.randf_range(-1.0, 4.0), F + 0.006, rng.randf_range(139.0, 142.2))),
			Vector3(rng.randf_range(0.5, 0.9), 0.012, rng.randf_range(0.4, 0.7)), Color(0.75, 0.62, 0.45))
	for i in 18:
		var p := Vector3(rng.randf_range(-9.4, -3.6), F, rng.randf_range(138.7, 142.4))
		k.obox("linen", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p + Vector3(0, 0.03, 0)), Vector3(rng.randf_range(0.08, 0.22), 0.06, rng.randf_range(0.06, 0.18)),
			Color(0.88, 0.85, 0.76))
	k.build(root, "mill_a_detail")
	# the roof leaks over the middle of the bay
	decal(root, TOWN + "puddle.png", Vector3(-1.4, F, 140.6), Vector3.DOWN, 2.4, 1.6, 0.3, Color(1, 1, 1, 0.9), Vector3(1, 0, 0))
	mi.sound_at("drip_a", Vector3(-1.4, F + 0.2, 140.6), -14.0, false, root, 3.1)
	for x: float in [-6.5, -1.4, 7.8]:
		decal(root, HOUSE + "rust_stain.png", Vector3(x, top, rng.randf_range(139.5, 141.5)), Vector3.UP, 0.9, 1.8, 0.3, Color(1, 1, 1, 0.85), Vector3(1, 0, 0))
	decal(root, HOUSE + "water_stain.png", Vector3(-1.4, top, 140.6), Vector3.UP, 2.0, 2.0, 0.3, Color(0.6, 0.48, 0.32, 0.8))
	# grime along the walls, oil by the pallets, the dock floor worn
	skirting_dirt(root, Vector3(x0, F, z1), Vector3(x1, F, z1), Vector3(0, 0, 1))
	skirting_dirt(root, Vector3(x0, F, z0), Vector3(x1, F, z0), Vector3(0, 0, -1))
	skirting_dirt(root, Vector3(x0, F, z0), Vector3(x0, F, z1), Vector3(-1, 0, 0))
	decal(root, PhotoTextures.GEN + "oil_drips.png", Vector3(12.5, F, 140.6), Vector3.DOWN, 2.0, 1.6, 0.3, Color(1, 1, 1, 0.8))
	decal(root, HOUSE + "floor_grime.png", Vector3(3.0, F, 140.5), Vector3.DOWN, 8.0, 3.6, 0.3, Color(0.7, 0.68, 0.64, 0.6), Vector3(0, 0, 1))
	decal(root, HOUSE + "mould.png", Vector3(x0, F + 0.9, 141.0), Vector3(-1, 0, 0), 2.6, 1.4, 0.3, Color(0.5, 0.56, 0.46, 0.8))
	PhotoTextures.cobwebs(root, x0, z0, x1, z1, top - 0.4, rng, 3)
	# the dock number over the door, NO SMOKING on the west wall
	MillGuide.plaque(root, Vector3(6.3, F + 2.3, MillBuild.BACK_Z + 0.02), 0.0, "DOCK  04", Color(0.85, 0.82, 0.72), Color(0.12, 0.12, 0.1))
	MillGuide.plaque(root, Vector3(x0 + 0.02, F + 1.9, 140.6), PI / 2.0, "NO  SMOKING", Color(0.85, 0.15, 0.1), Color(0.98, 0.95, 0.9))
	# safety posters, rust run down under the pipe brackets, boots through the wet
	MillWingDetail.poster(root, Vector3(-4.6, F + 1.5, z1 - 0.01), PI, 1)
	MillWingDetail.poster(root, Vector3(12.2, F + 1.5, z1 - 0.01), PI, 0, Vector2(0.5, 0.5))
	for x: float in [-6.4, 1.6, 8.8, 13.6]:
		decal(root, PhotoTextures.GEN + "rust_streaks.png", Vector3(x, 0.5, z0), Vector3(0, 0, -1), 0.5, 1.4, 0.3)
	for fp: Array in [[Vector3(3.0, F, 139.6), Vector3(0.6, 0, 1)], [Vector3(6.0, F, 142.0), Vector3(1, 0, 0.3)], [Vector3(-0.6, F, 141.2), Vector3(-1, 0, 0)]]:
		decal(root, PhotoTextures.GEN + "dirt_footprints.png", fp[0], Vector3.DOWN, 1.0, 2.0, 0.3, Color(1, 1, 1, 0.85), (fp[1] as Vector3).normalized())


# --- B: the spinning hall -------------------------------------------------------------------

static func _spinning(mi: MillInterior, root: Node3D, rng: RandomNumberGenerator) -> void:
	var k := MillKit.new()
	var x0 := MillBuild.B_X.x
	var x1 := MillBuild.B_X.y
	var z0 := MillBuild.B_Z.x
	var z1 := MillBuild.B_Z.y
	var lv: float = MillBuild.B_LEVELS[0]
	# joists from the fallen floors, leaning on the west wall and lying across the floor
	for i in 5:
		var z := 149.0 + i * 1.05 + rng.randf_range(-0.2, 0.2)
		var lean := rng.randf_range(0.55, 0.85)
		var length := rng.randf_range(2.6, 3.4)
		var b := Basis(Vector3.UP, rng.randf_range(-0.1, 0.1)) * Basis(Vector3.BACK, lean)    # top against the wall, foot out
		k.obox("wood", Transform3D(b, Vector3(x0 + 0.25 + sin(lean) * length * 0.5, F + cos(lean) * length * 0.5, z)), Vector3(0.18, length, 0.12),
			Color(0.55, 0.48, 0.4), true)
	for j: Vector3 in [Vector3(-8.3, F + 0.09, 148.1), Vector3(-8.0, F + 0.27, 148.5)]:
		k.obox("wood", Transform3D(Basis(Vector3.UP, rng.randf_range(-0.25, 0.25)), j), Vector3(2.5, 0.18, 0.14), Color(0.52, 0.45, 0.38))
	# heaps of what came down through the hole in the roof (x 0..6, z 146..151), clear of the way through
	for heap: Array in [[Vector3(4.0, F, 148.2), Vector2(1.0, 0.6)], [Vector3(6.2, F, 150.8), Vector2(0.5, 0.5)], [Vector3(3.8, F, 146.4), Vector2(0.35, 0.4)]]:
		debris(k, rng, heap[0], heap[1], 26, ["brick", "concrete", "wood", "brick", "tin"])
		k.obox("concrete", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), (heap[0] as Vector3) + Vector3(0, 0.12, 0)), Vector3(0.9, 0.25, 0.7), Color(0.6, 0.58, 0.54))
	# cables hanging from the broken floors
	for i in 7:
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := x0 + 1.4 if side < 0 else x1 - 1.4
		var z := rng.randf_range(z0 + 1.0, z1 - 1.0)
		var bottom := F + rng.randf_range(0.4, 2.0)
		k.rod("rubber", Vector3(x, lv - 0.3, z), Vector3(x + side * rng.randf_range(0.1, 0.5), bottom, z + rng.randf_range(-0.4, 0.4)), 0.012, 4, Color(0.18, 0.18, 0.18))
	# bobbin carts between the frame rows, bobbins spilled round them
	var yarn := [Color(0.82, 0.78, 0.66), Color(0.5, 0.36, 0.3), Color(0.35, 0.42, 0.5), Color(0.7, 0.62, 0.44)]
	for c: Vector3 in [Vector3(-5.0, F, 148.4), Vector3(13.6, F, 148.4)]:
		k.box("painted", c + Vector3(-0.6, 0.2, -0.4), c + Vector3(0.6, 0.85, 0.4), MillProps.GREEN, true, "+y")
		k.box("painted", c + Vector3(-0.58, 0.22, -0.38), c + Vector3(0.58, 0.25, 0.38), Color(0.25, 0.28, 0.26))
		for sx: float in [-0.5, 0.5]:
			for sz: float in [-0.32, 0.32]:
				k.cylinder("rubber", c + Vector3(sx, 0.0, sz), Vector3(0, 0.2, 0), 0.07, 8)
		for i in 14:
			bobbin(k, c + Vector3(rng.randf_range(-0.5, 0.5), 0.27 + (i / 7) * 0.1, rng.randf_range(-0.3, 0.3)),
				Vector3(rng.randf() - 0.5, rng.randf() * 0.3, rng.randf() - 0.5).normalized(), yarn[i % 4])
		for i in 9:
			var p := c + Vector3(rng.randf_range(-1.6, 1.6), 0.05, rng.randf_range(-1.0, 1.0))
			bobbin(k, p, Vector3(cos(i * 1.7), 0, sin(i * 1.7)), yarn[i % 4])
	# wool sacks against the north wall
	for i in 5:
		var p := Vector3(-10.6 + i * 0.95, F, 144.1 + (i % 2) * 0.25)
		k.obox("fabric", Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)) * Basis(Vector3.FORWARD, rng.randf_range(-0.1, 0.1)), p + Vector3(0, 0.38, 0)),
			Vector3(0.75, 0.76, 0.55), Color(0.62, 0.55, 0.42), true)
	k.build(root, "mill_b_detail")
	# moss round the puddle under the hole, rain run down the walls, oil under the frames
	for i in 4:
		var a := i * 1.6
		decal(root, PhotoTextures.GEN + "moss_patches.png", Vector3(3.2 + cos(a) * 2.2, F, 149.0 + sin(a) * 1.8), Vector3.DOWN, 1.6, 1.2, 0.3, Color(0.75, 0.8, 0.7, 0.85),
			Vector3(cos(a), 0, sin(a)))
	for z: float in [146.0, 150.5, 154.6]:
		decal(root, HOUSE + "runoff.png", Vector3(x0, F + 4.5, z), Vector3(-1, 0, 0), 1.6, 5.0, 0.3, Color(0.55, 0.5, 0.44, 0.75))
		decal(root, HOUSE + "runoff.png", Vector3(x1, F + 4.5, z + 0.6), Vector3(1, 0, 0), 1.6, 5.0, 0.3, Color(0.55, 0.5, 0.44, 0.75))
	for fz: float in [146.6, 150.2, 153.8]:
		for fx: float in [-5.0, 0.6, 14.0]:
			decal(root, PhotoTextures.GEN + "oil_drips.png", Vector3(fx + rng.randf_range(-1.5, 1.5), F, fz), Vector3.DOWN, rng.randf_range(1.2, 2.2), 1.0, 0.3,
				Color(1, 1, 1, 0.7), Vector3(1, 0, 0))
	skirting_dirt(root, Vector3(x0, F, z0), Vector3(x0, F, z1), Vector3(-1, 0, 0))
	skirting_dirt(root, Vector3(x1, F, z0), Vector3(x1, F, z1), Vector3(1, 0, 0))
	# spray paint on the walls, from after the mill shut
	for g: Array in [[Vector3(x0 + 0.01, F + 1.6, 146.2), PI / 2.0, 0], [Vector3(x0 + 0.01, F + 1.4, 154.8), PI / 2.0, 2],
			[Vector3(x1 - 0.01, F + 1.7, 148.6), -PI / 2.0, 1]]:
		PhotoTextures.card(root, "graffiti_atlas.png", g[0], Basis(Vector3.UP, g[1]), Vector2(2.2, 2.2), 2, g[2])
	PhotoTextures.cobwebs(root, x0, z0, x1, z1, MillBuild.B_LEVELS[0] - 0.4, rng, 4)
	decal(root, HOUSE + "floor_grime.png", Vector3(4.5, F, 151.9), Vector3.DOWN, 10.0, 3.0, 0.3, Color(0.7, 0.68, 0.64, 0.6), Vector3(0, 0, 1))
	MillWingDetail.poster(root, Vector3(6.6, F + 1.6, z0 + 0.01), 0.0, 3)
	MillWingDetail.poster(root, Vector3(x1 - 0.01, F + 1.6, 153.6), -PI / 2.0, 1)
	for fp: Array in [[Vector3(8.4, F, 145.4), Vector3(-0.2, 0, 1)], [Vector3(7.6, F, 150.0), Vector3(-0.2, 0, 1)], [Vector3(12.5, F, 152.0), Vector3(1, 0, 0)]]:
		decal(root, PhotoTextures.GEN + "dirt_footprints.png", fp[0], Vector3.DOWN, 1.0, 2.0, 0.3, Color(1, 1, 1, 0.8), (fp[1] as Vector3).normalized())


# --- C: the weaving shed --------------------------------------------------------------------

static func _weaving(mi: MillInterior, root: Node3D, rng: RandomNumberGenerator) -> void:
	var k := MillKit.new()
	var x0 := MillBuild.C_X.x
	var x1 := MillBuild.C_X.y
	var z0 := MillBuild.C_Z.x
	var z1 := MillBuild.C_Z.y
	var cloth := [Color(0.82, 0.78, 0.68), Color(0.45, 0.32, 0.28), Color(0.3, 0.36, 0.44), Color(0.62, 0.55, 0.4)]
	# carts of cloth rolls standing along the aisle
	for i in 4:
		var c := Vector3(8.05 if i % 2 == 0 else 1.15, F, 163.5 + i * 4.3)
		k.box("painted", c + Vector3(-0.32, 0.18, -0.75), c + Vector3(0.32, 0.24, 0.75), MillProps.GREEN, true)
		for e: float in [-0.72, 0.72]:
			k.box("painted", c + Vector3(-0.3, 0.24, e - 0.03), c + Vector3(0.3, 0.75, e + 0.03), MillProps.GREEN)
		for sx: float in [-0.28, 0.28]:
			for sz: float in [-0.68, 0.68]:
				k.cylinder("rubber", c + Vector3(sx, 0.0, sz), Vector3(0, 0.18, 0), 0.06, 8)
		for r in 3 - (i % 2):
			k.cylinder("fabric", c + Vector3(-0.16 + r * 0.16, 0.36 + (r % 2) * 0.16, -0.7), Vector3(0, 0, 1.4), 0.12, 14, cloth[(i + r) % 4])
	# racks of yarn cones along the north wall, west of the spinning hall
	var rx := x0 + 3.0
	while rx < MillBuild.B_X.x - 2.0:
		var rz := z0 + 0.05
		for e: float in [0.0, 2.4]:
			k.box("iron", Vector3(rx + e, F, rz), Vector3(rx + e + 0.05, F + 1.8, rz + 0.5), MillProps.RUST)
		for lvl in 3:
			var y := F + 0.35 + lvl * 0.55
			k.box("wood", Vector3(rx, y, rz), Vector3(rx + 2.45, y + 0.03, rz + 0.5), Color(0.55, 0.46, 0.36))
			var cx := rx + 0.15
			while cx < rx + 2.35:
				if rng.randf() < 0.82:
					k.cylinder("fabric", Vector3(cx, y + 0.03, rz + 0.25), Vector3(0, 0.22, 0), 0.08, 10, cloth[rng.randi_range(0, 3)], true, 0.03)
				cx += 0.2
		k.collider_box(Transform3D(Basis.IDENTITY, Vector3(rx + 1.22, F + 0.9, rz + 0.25)), Vector3(2.5, 1.8, 0.5))
		rx += 4.4
	# spools and scraps of cloth between the loom rows
	for bay in 6:
		var zc := 183.0 - (bay + 1.0) * MillBuild.TOOTH
		for i in 10:
			var x := rng.randf_range(x0 + 2.0, x1 - 2.0)
			if x > MillBuild.AISLE.x - 0.3 and x < MillBuild.AISLE.y + 0.3:
				continue
			var p := Vector3(x, F + 0.05, zc + rng.randf_range(-0.4, 0.4))
			if i % 3 == 0:
				k.obox("linen", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p - Vector3(0, 0.044, 0)), Vector3(rng.randf_range(0.3, 0.8), 0.008, rng.randf_range(0.2, 0.5)),
					cloth[i % 4])
			else:
				bobbin(k, p, Vector3(cos(i * 2.3), 0, sin(i * 2.3)), cloth[i % 4])
	# fire buckets on a board by the arch
	var fb := Vector3(MillBuild.ARCH.position.x - 1.2, F + 1.3, z0 + 0.05)
	k.box("painted", fb + Vector3(-0.75, -0.1, 0), fb + Vector3(0.75, 0.55, 0.04), Color(0.7, 0.1, 0.08))
	for i in 4:
		k.cylinder("painted", fb + Vector3(-0.54 + i * 0.36, -0.32, 0.18), Vector3(0, 0.3, 0), 0.13, 12, Color(0.75, 0.1, 0.08), true, 0.15)
	MillGuide.plaque(root, fb + Vector3(0, 0.38, 0.05), 0.0, "FIRE", Color(0.75, 0.1, 0.08), Color(0.98, 0.95, 0.9))
	k.build(root, "mill_c_detail")
	# oil under the looms, grime along the walls
	for bay in 7:
		var zc := 183.0 - (bay + 0.5) * MillBuild.TOOTH
		for i in 5:
			var x := rng.randf_range(x0 + 3.0, x1 - 3.0)
			if x > MillBuild.AISLE.x - 1.0 and x < MillBuild.AISLE.y + 1.0:
				continue
			decal(root, PhotoTextures.GEN + "oil_drips.png", Vector3(x, F, zc), Vector3.DOWN, rng.randf_range(1.0, 2.0), rng.randf_range(0.8, 1.4), 0.3,
				Color(1, 1, 1, 0.75), Vector3(1, 0, 0), 30.0)
	skirting_dirt(root, Vector3(x0, F, z1), Vector3(x1, F, z1), Vector3(0, 0, 1))
	skirting_dirt(root, Vector3(x0, F, z0), Vector3(MillBuild.B_X.x, F, z0), Vector3(0, 0, -1))
	for g: Array in [[Vector3(-12.0, F + 1.8, z1 - 0.01), PI, 3], [Vector3(16.0, F + 1.6, z1 - 0.01), PI, 0], [Vector3(-30.0, F + 1.7, z0 + 0.01), 0.0, 1]]:
		PhotoTextures.card(root, "graffiti_atlas.png", g[0], Basis(Vector3.UP, g[1]), Vector2(2.6, 2.6), 2, g[2])
	decal(root, HOUSE + "floor_grime.png", Vector3(4.5, F, 170.0), Vector3.DOWN, 4.0, 24.0, 0.3, Color(0.7, 0.68, 0.64, 0.6), Vector3(0, 0, 1), 34.0)
	MillWingDetail.poster(root, Vector3(-3.4, F + 1.7, z0 + 0.01), 0.0, 0, Vector2(0.7, 0.7))
	MillWingDetail.poster(root, Vector3(12.6, F + 1.7, z0 + 0.01), 0.0, 1, Vector2(0.7, 0.7))
