class_name MillYardPlant
extends RefCounted
## What the mill left standing in its receiving yard (WorldPass.build calls
## attach()):
##
## - a forklift that died out in the yard where it was working: yellow
##   paint gone chalky and rusted through, its forks down on a split pallet,
##   one tyre flat, the seat torn, a rag on the overhead guard;
## - a builder's skip along the facade west of the dock, its paint scabbed, filled with
##   what the clear-out never took away: brick, boards, a chair, bags,
##   a roll of carpet.
##
## Both are solid (MillKit boxes with collision). Small things in the skip are
## SmallProps.

const FORK_AT := Vector3(10.2, MillYardPlant.Y, 127.6)
const FORK_YAW := -PI / 2.0 + 0.3
const SKIP_AT := Vector3(-5.6, MillYardPlant.Y, 134.4)
const Y := -3.185         # WorldPass.Y_YARD

var rng := RandomNumberGenerator.new()
var k := MillKit.new()
var props := MillKit.new()
var stats := {}


static func attach(wp: WorldPass) -> Dictionary:
	if wp.town == null:
		return {}
	var m := MillYardPlant.new()
	return m.build(wp)


func build(parent: Node3D) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	rng.seed = 9091
	_forklift(Transform3D(Basis(Vector3.UP, FORK_YAW), FORK_AT))
	_skip(Transform3D(Basis(Vector3.UP, PI / 2.0 + 0.04), SKIP_AT))
	k.build(parent, "mill_yard_plant", true)
	SmallProps.finish(props, parent, "mill_yard_plant_props", true, 45.0)
	stats["triangles"] = k.triangle_count() + props.triangle_count()
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


# --- The forklift ---------------------------------------------------------------
# Local frame: +z forward (the forks), +x right, y up from the ground.

func _forklift(xf: Transform3D) -> void:
	var b := xf.basis
	var at := func(p: Vector3) -> Vector3: return xf * p
	var yellow := Color(0.78, 0.6, 0.2)
	var rust := Color(0.42, 0.22, 0.1)
	var tilt := Basis(Vector3.FORWARD, 0.035)                     # sat down on the flat tyre
	var bt := b * tilt
	# chassis and counterweight
	k.obox("painted", Transform3D(bt, at.call(Vector3(0, 0.55, 0.0))), Vector3(1.1, 0.6, 1.9), yellow, true)
	k.obox("painted", Transform3D(bt, at.call(Vector3(0, 0.75, -0.95))), Vector3(1.12, 0.95, 0.42), yellow * 0.9, true)
	k.obox("iron", Transform3D(bt, at.call(Vector3(0, 1.0, -1.17))), Vector3(1.0, 0.5, 0.04), rust)          # the weight's rusted back
	k.obox("painted", Transform3D(bt, at.call(Vector3(0, 0.88, -0.2))), Vector3(1.0, 0.08, 1.0), Color(0.2, 0.2, 0.2))   # floor plate
	# rust through the paint along the sills
	for side: float in [-1.0, 1.0]:
		k.obox("iron", Transform3D(bt, at.call(Vector3(side * 0.556, 0.38, 0.1))), Vector3(0.01, 0.18, 1.5), rust)
	# the seat, torn, foam showing
	k.obox("rubber", Transform3D(bt, at.call(Vector3(0, 1.08, -0.45))), Vector3(0.5, 0.12, 0.45), Color(0.1, 0.1, 0.1))
	k.obox("rubber", Transform3D(bt * Basis(Vector3.RIGHT, -0.25), at.call(Vector3(0, 1.36, -0.66))), Vector3(0.5, 0.45, 0.1), Color(0.1, 0.1, 0.1))
	props.obox("sp_cloth", Transform3D(bt, at.call(Vector3(0.1, 1.145, -0.4))), Vector3(0.22, 0.02, 0.16), Color(0.85, 0.75, 0.4))
	# steering column and wheel
	k.rod("iron", at.call(Vector3(0, 0.9, 0.3)), at.call(Vector3(0, 1.45, 0.12)), 0.03, 6, Color(0.15, 0.15, 0.15))
	k.cylinder("rubber", at.call(Vector3(0, 1.45, 0.12)), bt * Vector3(0, 0.03, -0.01), 0.18, 12, Color(0.08, 0.08, 0.08))
	# overhead guard: four posts and a grid roof
	var posts := [Vector3(-0.5, 0.85, 0.45), Vector3(0.5, 0.85, 0.45), Vector3(-0.5, 1.2, -0.9), Vector3(0.5, 1.2, -0.9)]
	for p: Vector3 in posts:
		k.rod("iron", at.call(p), at.call(Vector3(p.x, 2.15, p.z * 0.9)), 0.035, 6, Color(0.3, 0.26, 0.2))
	for i in 6:
		var z := lerpf(0.4, -0.82, i / 5.0)
		k.obox("iron", Transform3D(bt, at.call(Vector3(0, 2.16, z))), Vector3(1.04, 0.04, 0.05), Color(0.3, 0.26, 0.2))
	k.obox("iron", Transform3D(bt, at.call(Vector3(0.0, 2.2, -0.2))), Vector3(0.06, 0.04, 1.3), Color(0.3, 0.26, 0.2))
	# a rag over the guard
	props.obox("sp_cloth", Transform3D(bt * Basis(Vector3.FORWARD, 1.2), at.call(Vector3(-0.56, 1.95, 0.1))), Vector3(0.4, 0.02, 0.28), Color(0.4, 0.38, 0.3))
	# the mast: two channels up the front, a carriage near the ground
	for side: float in [-1.0, 1.0]:
		k.obox("iron", Transform3D(b, at.call(Vector3(side * 0.38, 1.35, 1.08))), Vector3(0.1, 2.5, 0.12), Color(0.25, 0.22, 0.18), true)
	k.obox("iron", Transform3D(b, at.call(Vector3(0, 2.55, 1.08))), Vector3(0.86, 0.1, 0.1), Color(0.25, 0.22, 0.18))
	k.obox("iron", Transform3D(b, at.call(Vector3(0, 0.3, 1.18))), Vector3(0.95, 0.35, 0.06), Color(0.25, 0.22, 0.18))
	# a hydraulic ram, oil-black
	k.rod("chrome", at.call(Vector3(0, 0.3, 1.02)), at.call(Vector3(0, 1.9, 1.02)), 0.04, 8, Color(0.4, 0.38, 0.35))
	# the forks down on a split pallet
	for side: float in [-1.0, 1.0]:
		k.obox("iron", Transform3D(b, at.call(Vector3(side * 0.3, 0.42, 1.25))), Vector3(0.1, 0.5, 0.05), Color(0.2, 0.18, 0.15))
		k.obox("iron", Transform3D(b, at.call(Vector3(side * 0.3, 0.17, 1.8))), Vector3(0.1, 0.045, 1.1), Color(0.2, 0.18, 0.15))
	MillProps.pallet(k, at.call(Vector3(0, 0.0, 1.85)), FORK_YAW + 0.15, false, true)
	# wheels: drive wheels under the front, steer wheels at the back; the
	# front left is flat and the chassis sits down on it
	for w in [[Vector3(-0.55, 0.3, 0.7), 0.3, false], [Vector3(0.55, 0.3, 0.7), 0.3, false],
			[Vector3(-0.52, 0.24, -0.75), 0.24, false], [Vector3(0.52, 0.24, -0.75), 0.24, false]]:
		var c: Vector3 = w[0]
		var r: float = w[1]
		var flat := c.x < 0 and c.z > 0
		if flat:
			c.y -= 0.09
		var axis := b.x * (0.22 if c.x > 0 else -0.22)
		var base: Vector3 = at.call(Vector3(c.x - (0.11 if c.x > 0 else -0.11), c.y, c.z))
		k.cylinder("rubber", base, axis, r, 14, Color(0.08, 0.08, 0.08), true, r * (0.88 if flat else 1.0), true)
		k.cylinder("iron", base + axis * 0.5 - axis.normalized() * 0.0, axis * 0.52, r * 0.55, 10, Color(0.6, 0.48, 0.2))
	# a stain where the oil went
	props.obox("sp_rust", Transform3D(b, at.call(Vector3(0.1, 0.004, -0.4))), Vector3(1.4, 0.004, 1.1), Color(0.08, 0.07, 0.06))
	stats["forklift"] = FORK_AT


# --- The skip -------------------------------------------------------------------
# Local frame: long along z, 3.4 m x 1.7 m at the top, 1.1 m deep.

func _skip(xf: Transform3D) -> void:
	var b := xf.basis
	var at := func(p: Vector3) -> Vector3: return xf * p
	var paint := Color(0.25, 0.32, 0.4)
	var rust := Color(0.38, 0.2, 0.09)
	var top_w := 1.75
	var bot_w := 1.4
	var top_l := 3.5
	var bot_l := 2.6
	var h := 1.1
	# the sloped ends and the sides, in plate
	k.obox("plate", Transform3D(b, at.call(Vector3(0, 0.06, 0))), Vector3(bot_w, 0.06, bot_l), paint, true)
	for side: float in [-1.0, 1.0]:
		var sb := b * Basis(Vector3.FORWARD, side * atan2((top_w - bot_w) * 0.5, h))
		k.obox("plate", Transform3D(sb, at.call(Vector3(side * (top_w + bot_w) * 0.25, h * 0.5 + 0.05, 0))), Vector3(0.05, h * 1.02, (top_l + bot_l) * 0.5), paint, true)
	for end: float in [-1.0, 1.0]:
		var eb := b * Basis(Vector3.RIGHT, -end * atan2((top_l - bot_l) * 0.5, h))
		k.obox("plate", Transform3D(eb, at.call(Vector3(0, h * 0.5 + 0.05, end * (top_l + bot_l) * 0.25))), Vector3(top_w * 0.98, h * 1.08, 0.05), paint, true)
	# the rim, the lifting lugs, the runners under it
	for side: float in [-1.0, 1.0]:
		k.obox("iron", Transform3D(b, at.call(Vector3(side * top_w * 0.5, h + 0.06, 0))), Vector3(0.08, 0.08, top_l), paint * 0.8)
		k.obox("iron", Transform3D(b, at.call(Vector3(side * 0.5, 0.02, 0))), Vector3(0.12, 0.08, bot_l + 0.2), rust)
		for end: float in [-1.0, 1.0]:
			k.rod("iron", at.call(Vector3(side * (top_w * 0.5 + 0.06), h * 0.62, end * 1.05)), at.call(Vector3(side * (top_w * 0.5 + 0.14), h * 0.62, end * 1.05)), 0.05, 6, rust)
	# rust scabs through the paint
	for i in 14:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var p := Vector3(side * ((top_w + bot_w) * 0.25 + 0.03), rng.randf_range(0.2, h), rng.randf_range(-1.4, 1.4))
		k.obox("iron", Transform3D(b * Basis(Vector3.FORWARD, side * 0.16), at.call(p)), Vector3(0.01, rng.randf_range(0.08, 0.35), rng.randf_range(0.1, 0.4)), rust)
	# what is in it, heaped to the rim at one end
	for i in 40:
		var p := Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-1.3, 1.3))
		var fill := lerpf(0.55, 1.05, smoothstep(-1.3, 1.3, p.z)) * rng.randf_range(0.8, 1.0)
		p.y = fill
		var rb := Basis(Vector3(rng.randf() - 0.5, rng.randf(), rng.randf() - 0.5).normalized(), rng.randf_range(0, 1.4))
		k.obox("brick_red" if i % 3 else "concrete", Transform3D(rb, at.call(p)), Vector3(0.22, 0.07, 0.11) * rng.randf_range(0.8, 1.3), Color(0.8, 0.6, 0.5))
	# boards sticking up, a roll of carpet, bags
	for i in 5:
		var p := Vector3(rng.randf_range(-0.5, 0.5), 0.9, rng.randf_range(-1.1, 1.1))
		var bb := b * Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.5, 1.2))
		props.obox("sp_rawwood", Transform3D(bb, at.call(p)), Vector3(0.12, 0.02, rng.randf_range(1.2, 2.0)), Color(0.55, 0.45, 0.33))
	k.cylinder("fabric", at.call(Vector3(-0.3, 1.05, -1.25)), b * Vector3(0.4, 0.2, 2.2), 0.14, 10, Color(0.42, 0.3, 0.25))
	for i in 3:
		TownDetail._bin_bag(props, at.call(Vector3(rng.randf_range(-0.4, 0.4), 0.95, rng.randf_range(-0.6, 0.9))), rng)
	# a kitchen chair, upside down on top
	var cb := b * Basis(Vector3.RIGHT, PI * 0.9) * Basis(Vector3.UP, 0.6)
	var c := at.call(Vector3(0.15, 1.45, 0.4)) as Vector3
	props.obox("sp_wood", Transform3D(cb, c), Vector3(0.42, 0.04, 0.42), Color(0.45, 0.3, 0.2))
	for lx: float in [-0.18, 0.18]:
		for lz: float in [-0.18, 0.18]:
			props.obox("sp_wood", Transform3D(cb, c + cb * Vector3(lx, -0.23, lz)), Vector3(0.035, 0.45, 0.035), Color(0.45, 0.3, 0.2))
	props.obox("sp_wood", Transform3D(cb, c + cb * Vector3(0, 0.27, -0.19)), Vector3(0.4, 0.5, 0.03), Color(0.45, 0.3, 0.2))
	SmallProps.litter(props, at.call(Vector3(1.5, 0.0, 0.0)), rng, 8, 1.0)
	stats["skip"] = SKIP_AT
