class_name MillProps
extends RefCounted
## The machines and things in the mill, each built once as a MillKit in its own
## space (origin on the floor, the front towards -Z) and then placed many
## times: looms and columns as MultiMeshes, the rest merged into the rooms.

const RUST := Color(0.82, 0.74, 0.66)
const GREEN := Color(0.30, 0.37, 0.33)        # mill machine paint, faded
const GREY := Color(0.48, 0.48, 0.46)


## A power loom (Lancashire pattern): two iron side frames, the breast beam at
## the front, the warp beam at the back with its yarn, the harness frames and
## sley in the middle, the drive pulley on the right. `stripped`: the yarn and
## cloth long gone, a harness frame missing.
static func loom(stripped := false, seed := 1) -> MillKit:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var k := MillKit.new()
	# the machine-paint photo carries the green: the tint only varies it a little
	var paint := Color(1.0, 1.0, 1.0).lerp(Color(0.86, 0.88, 0.86), rng.randf())
	for sx: float in [-1.12, 1.12]:
		# side frame: two posts, rails, a brace and foot plates
		for z: float in [-0.6, 0.58]:
			k.box("machine", Vector3(sx - 0.05, 0.0, z - 0.05), Vector3(sx + 0.05, 1.32, z + 0.05), paint)
			k.box("iron", Vector3(sx - 0.1, 0.0, z - 0.1), Vector3(sx + 0.1, 0.03, z + 0.1), RUST)
		k.box("machine", Vector3(sx - 0.045, 1.24, -0.62), Vector3(sx + 0.045, 1.33, 0.62), paint)
		k.box("machine", Vector3(sx - 0.04, 0.22, -0.62), Vector3(sx + 0.04, 0.3, 0.62), paint)
		k.obox("machine", Transform3D(Basis(Vector3.RIGHT, 0.95), Vector3(sx, 0.78, 0.0)), Vector3(0.06, 1.25, 0.06), paint)
		# picking stick and its shoe
		k.rod("wood", Vector3(sx * 1.03, 0.25, 0.05), Vector3(sx * 1.03, 1.02, -0.22), 0.025, 5)
	# breast beam, sley with the reed, shuttle boxes
	k.box("wood", Vector3(-1.12, 0.86, -0.67), Vector3(1.12, 0.95, -0.55), Color(0.7, 0.62, 0.52))
	k.box("wood", Vector3(-1.02, 0.88, -0.32), Vector3(1.02, 0.97, -0.2), Color(0.62, 0.55, 0.47))
	k.box("iron", Vector3(-0.92, 0.97, -0.27), Vector3(0.92, 1.12, -0.25), RUST)
	for sx: float in [-1.0, 0.92]:
		k.box("wood", Vector3(sx, 0.97, -0.33), Vector3(sx + 0.1, 1.06, -0.19), Color(0.5, 0.42, 0.34))
	# top shaft and crank shaft running across
	k.cylinder("iron", Vector3(-1.2, 1.3, 0.02), Vector3(2.4, 0.0, 0.0), 0.035, 8, RUST, false)
	k.cylinder("iron", Vector3(-1.2, 0.38, -0.08), Vector3(2.4, 0.0, 0.0), 0.04, 8, RUST, false)
	# drive pulleys on the right
	k.cylinder("iron", Vector3(1.18, 1.02, 0.22), Vector3(0.09, 0.0, 0.0), 0.29, 16, RUST)
	k.cylinder("machine", Vector3(1.28, 1.02, 0.22), Vector3(0.09, 0.0, 0.0), 0.29, 16, paint)
	k.cylinder("iron", Vector3(1.12, 1.02, 0.22), Vector3(0.3, 0.0, 0.0), 0.04, 8, RUST, false)
	# warp beam with its flanges
	k.cylinder("wood", Vector3(-1.08, 0.55, 0.48), Vector3(2.16, 0.0, 0.0), 0.08, 10, Color(0.6, 0.52, 0.44))
	for fx: float in [-0.95, 0.9]:
		k.cylinder("iron", Vector3(fx, 0.55, 0.48), Vector3(0.05, 0.0, 0.0), 0.26, 14, RUST)
	# the cloth roller under the breast beam
	k.cylinder("wood", Vector3(-1.08, 0.48, -0.46), Vector3(2.16, 0.0, 0.0), 0.07, 10, Color(0.6, 0.52, 0.44))
	var harness: int = 1 if stripped else 2
	for h in harness:
		var z := 0.04 + h * 0.1
		k.box("wood", Vector3(-0.92, 0.78, z), Vector3(0.92, 0.82, z + 0.025), Color(0.55, 0.48, 0.4))
		k.box("wood", Vector3(-0.92, 1.24, z), Vector3(0.92, 1.28, z + 0.025), Color(0.55, 0.48, 0.4))
		for hx: float in [-0.92, 0.88]:
			k.box("wood", Vector3(hx, 0.78, z), Vector3(hx + 0.04, 1.28, z + 0.025), Color(0.55, 0.48, 0.4))
	if not stripped:
		var yarn := Color(0.82, 0.78, 0.7).lerp(Color(0.6, 0.5, 0.42), rng.randf())
		k.cylinder("fabric", Vector3(-0.92, 0.55, 0.48), Vector3(1.82, 0.0, 0.0), 0.2, 14, yarn)
		k.cylinder("fabric", Vector3(-0.92, 0.48, -0.46), Vector3(1.82, 0.0, 0.0), 0.12, 12, yarn.darkened(0.1))
		# the warp: from the beam over the back rest, through the harness, to the cloth at the front
		var a := Vector3(-0.9, 0.76, 0.5)
		var b := Vector3(0.9, 0.76, 0.5)
		var c := Vector3(0.9, 0.99, -0.26)
		var d := Vector3(-0.9, 0.99, -0.26)
		k.quad("fabric", a, b, c, d, Vector2(0, 0), Vector2(2, 0), Vector2(2, 1), Vector2(0, 1), yarn)
		k.quad("fabric", d, c, Vector3(0.9, 0.95, -0.6), Vector3(-0.9, 0.95, -0.6),
			Vector2(0, 0), Vector2(2, 0), Vector2(2, 0.4), Vector2(0, 0.4), yarn.darkened(0.15))
		k.quad("fabric", Vector3(-0.9, 0.95, -0.62), Vector3(0.9, 0.95, -0.62), Vector3(0.9, 0.55, -0.6), Vector3(-0.9, 0.55, -0.6),
			Vector2(0, 0), Vector2(2, 0), Vector2(2, 0.5), Vector2(0, 0.5), yarn.darkened(0.2))
	return k


## A ring spinning frame: a long trough of spindles on both sides, drafting
## rollers along the top and a creel of bobbins above.
static func spinning_frame(seed := 1) -> MillKit:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var k := MillKit.new()
	var L := 5.0
	for sx in [-L / 2.0, L / 2.0 - 0.12]:
		k.box("machine", Vector3(sx, 0.0, -0.38), Vector3(sx + 0.12, 1.45, 0.38), Color(1.0, 1.0, 1.0))
	k.box("machine", Vector3(-L / 2.0, 0.08, -0.12), Vector3(L / 2.0, 0.55, 0.12), Color(0.84, 0.86, 0.84))
	for side: float in [-1.0, 1.0]:
		var z := 0.3 * side
		k.box("iron", Vector3(-L / 2.0, 0.62, z - 0.06), Vector3(L / 2.0, 0.68, z + 0.06), RUST)
		k.box("iron", Vector3(-L / 2.0, 1.05, z - 0.03), Vector3(L / 2.0, 1.09, z + 0.03), RUST)
		k.cylinder("iron", Vector3(-L / 2.0, 1.18, z * 0.8), Vector3(L, 0.0, 0.0), 0.025, 6, RUST, false)
		var i := 0
		var x := -L / 2.0 + 0.25
		while x < L / 2.0 - 0.2:
			k.cylinder("iron", Vector3(x, 0.68, z), Vector3(0.0, 0.3, 0.0), 0.009, 4, RUST, false)
			if rng.randf() < 0.75:
				var tone := Color(0.85, 0.8, 0.7).lerp(Color(0.55, 0.45, 0.38), rng.randf())
				k.cylinder("fabric", Vector3(x, 0.76, z), Vector3(0.0, 0.16, 0.0), 0.028, 6, tone, true, 0.018)
			x += 0.22
			i += 1
	# creel on top
	for z: float in [-0.18, 0.18]:
		k.rod("iron", Vector3(-L / 2.0, 1.45, z), Vector3(L / 2.0, 1.45, z), 0.015, 4, RUST)
	var x2 := -L / 2.0 + 0.4
	while x2 < L / 2.0 - 0.3:
		if rng.randf() < 0.6:
			k.cylinder("fabric", Vector3(x2, 1.25, 0.0), Vector3(0.0, 0.2, 0.0), 0.05, 6, Color(0.7, 0.64, 0.56))
		x2 += 0.4
	return k


## A cast-iron column of the weaving shed, from the floor to the valley beam.
static func column(height: float) -> MillKit:
	var k := MillKit.new()
	k.box("concrete", Vector3(-0.25, 0.0, -0.25), Vector3(0.25, 0.25, 0.25), Color(0.6, 0.58, 0.54))
	k.lathe("painted", Vector3.ZERO, [Vector2(0.2, 0.25), Vector2(0.16, 0.42), Vector2(0.13, 0.55), Vector2(0.12, height - 0.6),
		Vector2(0.15, height - 0.4), Vector2(0.26, height - 0.12), Vector2(0.26, height)], 12, Color(0.28, 0.32, 0.3))
	k.box("iron", Vector3(-0.3, height - 0.1, -0.3), Vector3(0.3, height, 0.3), RUST)
	k.lathe("iron", Vector3(0, height * 0.45, 0), [Vector2(0.13, 0.0), Vector2(0.16, 0.04), Vector2(0.16, 0.1), Vector2(0.13, 0.14)], 12, RUST)
	return k


## A dressmaker's form on its tripod stand. Canvas over plaster, some with a
## head. Shape is roughly a person's, which is the point.
static func dress_form(head := false, seed := 1) -> MillKit:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var k := MillKit.new()
	var tone := Color(0.86, 0.8, 0.7).lerp(Color(0.6, 0.52, 0.44), rng.randf() * 0.7)
	for i in 3:
		var a := TAU * i / 3.0 + 0.3
		k.rod("iron", Vector3(0, 0.14, 0), Vector3(cos(a) * 0.3, 0.0, sin(a) * 0.3), 0.014, 5, RUST)
	k.cylinder("iron", Vector3(0, 0.1, 0), Vector3(0, 0.08, 0), 0.04, 8, RUST)
	k.cylinder("iron", Vector3(0, 0.15, 0), Vector3(0, 0.85, 0), 0.016, 6, RUST, false)
	k.lathe("skin", Vector3.ZERO, [Vector2(0.0, 0.9), Vector2(0.14, 0.92), Vector2(0.18, 1.0), Vector2(0.17, 1.1),
		Vector2(0.125, 1.23), Vector2(0.15, 1.36), Vector2(0.175, 1.46), Vector2(0.165, 1.55), Vector2(0.13, 1.6),
		Vector2(0.05, 1.64), Vector2(0.045, 1.72), Vector2(0.0, 1.74)], 14, tone, Vector2(1.0, 0.72))
	if head:
		var hk := MillKit.new()
		hk.lathe("skin", Vector3.ZERO, [Vector2(0.0, -0.11), Vector2(0.06, -0.1), Vector2(0.09, -0.06), Vector2(0.1, 0.0),
			Vector2(0.095, 0.05), Vector2(0.07, 0.1), Vector2(0.0, 0.125)], 12, tone, Vector2(0.85, 1.0))
		k.merge(hk, Transform3D(Basis(Vector3.FORWARD, rng.randf_range(-0.35, 0.35)) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.25)),
			Vector3(0, 1.86, 0)))
	return k


## The thing that stands at the end of the aisles. Too tall, too thin, its arms
## too long; a shadow that does not move while it is looked at.
static func watcher() -> MillKit:
	var k := MillKit.new()
	for sx: float in [-0.09, 0.09]:
		k.cylinder("shadow", Vector3(sx, 0.0, 0.0), Vector3(sx * 0.3, 1.08, 0.02), 0.045, 8, Color.WHITE, true, 0.07)
	var body := MillKit.new()
	body.lathe("shadow", Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.12, 0.02), Vector2(0.11, 0.2), Vector2(0.14, 0.42),
		Vector2(0.17, 0.58), Vector2(0.1, 0.66), Vector2(0.04, 0.7), Vector2(0.035, 0.8), Vector2(0.0, 0.82)], 10,
		Color.WHITE, Vector2(1.0, 0.6))
	k.merge(body, Transform3D(Basis(Vector3.RIGHT, 0.22), Vector3(0, 1.04, 0.0)))
	for sx: float in [-1.0, 1.0]:
		var shoulder := Vector3(0.19 * sx, 1.6, -0.12)
		var elbow := Vector3(0.24 * sx, 1.15, -0.1)
		var wrist := Vector3(0.23 * sx, 0.66, -0.02)
		k.rod("shadow", shoulder, elbow, 0.032, 6)
		k.rod("shadow", elbow, wrist, 0.026, 6)
		for f in 4:
			var spread := (f - 1.5) * 0.025
			k.rod("shadow", wrist, wrist + Vector3(spread * sx, -0.19 - 0.02 * f, 0.02 * f), 0.007, 4)
	var head := MillKit.new()
	head.lathe("shadow", Vector3.ZERO, [Vector2(0.0, -0.12), Vector2(0.07, -0.11), Vector2(0.095, -0.04), Vector2(0.1, 0.03),
		Vector2(0.08, 0.1), Vector2(0.0, 0.14)], 10, Color.WHITE, Vector2(0.8, 0.9))
	k.merge(head, Transform3D(Basis(Vector3.FORWARD, 0.38) * Basis(Vector3.RIGHT, 0.3), Vector3(0.04, 1.93, -0.2)))
	return k


## A hanging lamp: flex from the roof, an enamel shade, a cage round the bulb.
## The bulb is left out (it is its own node, so it can be switched).
static func pendant(drop: float) -> MillKit:
	var k := MillKit.new()
	k.rod("iron", Vector3(0, 0, 0), Vector3(0, -drop, 0), 0.008, 4, Color(0.2, 0.2, 0.2))
	k.lathe("painted", Vector3(0, -drop, 0), [Vector2(0.03, 0.0), Vector2(0.06, -0.03), Vector2(0.2, -0.14), Vector2(0.24, -0.17),
		Vector2(0.235, -0.18)], 14, Color(0.3, 0.36, 0.33))
	for i in 6:
		var a := TAU * i / 6.0
		k.rod("iron", Vector3(cos(a) * 0.07, -drop - 0.15, sin(a) * 0.07), Vector3(cos(a) * 0.03, -drop - 0.33, sin(a) * 0.03), 0.004, 3, RUST)
	return k


## A bulb, for a node of its own: `mat` decides whether it glows.
static func bulb_mesh(mat: Material, radius := 0.045) -> ArrayMesh:
	var k := MillKit.new()
	k.lathe("bulb", Vector3.ZERO, [Vector2(0.0, -radius * 1.6), Vector2(radius * 0.7, -radius * 1.4), Vector2(radius, -radius * 0.6),
		Vector2(radius * 0.8, radius * 0.2), Vector2(radius * 0.45, radius * 0.6), Vector2(radius * 0.4, radius)], 10)
	var mesh := k.to_mesh()
	mesh.surface_set_material(0, mat)
	return mesh


## A wool bale in sacking with iron straps.
static func bale(k: MillKit, at: Vector3, yaw: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var size := Vector3(1.2, 0.8, 0.8) * rng.randf_range(0.9, 1.08)
	var tone := Color(0.78, 0.72, 0.6).lerp(Color(0.55, 0.5, 0.42), rng.randf())
	var t := Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, size.y / 2.0, 0))
	k.obox("fabric", t, size, tone, true)
	for sx: float in [-0.3, 0.3]:
		k.obox("iron", t * Transform3D(Basis.IDENTITY, Vector3(sx * size.x, 0, 0)), Vector3(0.03, size.y + 0.02, size.z + 0.02), RUST)


## A wooden pallet, and sometimes a crate on it.
static func pallet(k: MillKit, at: Vector3, yaw: float, crate: bool, collide := true) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), at)
	for i in 3:
		k.obox("wood", t * Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -0.5 + i * 0.5)), Vector3(1.2, 0.1, 0.1), Color(0.6, 0.52, 0.44))
	for i in 5:
		k.obox("wood", t * Transform3D(Basis.IDENTITY, Vector3(0, 0.12, -0.48 + i * 0.24)), Vector3(1.2, 0.025, 0.14), Color(0.66, 0.58, 0.48))
	if crate:
		k.obox("plywood", t * Transform3D(Basis.IDENTITY, Vector3(0, 0.62, 0)), Vector3(1.1, 0.95, 1.0), Color(0.72, 0.64, 0.54), collide)
		for y: float in [0.2, 1.05]:
			k.obox("wood", t * Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), Vector3(1.14, 0.08, 1.04), Color(0.55, 0.48, 0.4))
	elif collide:
		k.collider_box(t * Transform3D(Basis.IDENTITY, Vector3(0, 0.07, 0)), Vector3(1.2, 0.14, 1.2))
