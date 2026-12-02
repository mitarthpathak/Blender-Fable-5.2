class_name FlyTipping
extends RefCounted
## What people dumped at the edge of the wood when nobody was looking
## (WorldSurround calls build()). A handful of heaps a few metres past the edge
## walls, where the road or the street meets the trees:
##
## - a stained mattress, flat in the grass or leant on a tree;
## - an old fridge on its back, its door hanging open;
## - a sofa with its cushions slumped, a television with a dead screen;
## - tyres in a stack or rolled apart, bin bags split open;
## - boxes, planks and litter round all of it.
##
## Everything stands on the real ground (WorldSurround.spot), turned and
## tipped a little. Small things go out of sight at FADE metres.

const FADE := 60.0
## Where the heaps are: near the county road's two banks, the town's ends,
## and the lane past the mill yard. Each is moved out until it is DUMP_OUT
## metres past the edge walls.
const SPOTS := [Vector2(-8.0, 74.0), Vector2(15.0, 88.0), Vector2(-7.0, 108.0), Vector2(14.0, 62.0),
	Vector2(-37.0, 12.0), Vector2(45.0, 30.0), Vector2(-12.0, -25.0), Vector2(25.0, 142.0)]
const DUMP_OUT := 4.5

var s: WorldSurround
var rng := RandomNumberGenerator.new()
var k := MillKit.new()
var stats := {"heaps": 0, "things": 0}


func _init(surround: WorldSurround) -> void:
	s = surround
	rng.seed = 8128


func build() -> Dictionary:
	var t0 := Time.get_ticks_msec()
	for p: Vector2 in SPOTS:
		var c := _out(p)
		if c == Vector2.INF:
			continue
		_heap(c)
		stats["heaps"] += 1
	if stats["heaps"] > 0:
		SmallProps.finish(k, s, "fly_tipping", true, FADE)
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


## p moved straight out from the play area until it is DUMP_OUT past it.
func _out(p: Vector2) -> Vector2:
	var q := p
	for i in 60:
		if s.play_distance(q) >= DUMP_OUT:
			return q if s.spot(q) != Vector3.INF else Vector2.INF
		var best := q
		var far := s.play_distance(q)
		for a in 8:
			var t := q + Vector2.from_angle(a * TAU / 8.0) * 0.5
			var d := s.play_distance(t)
			if d > far:
				far = d
				best = t
		q = best
	return Vector2.INF


func _heap(c: Vector2) -> void:
	var picks := ["mattress", "fridge", "sofa", "tv", "tyres", "bags"]
	picks.shuffle()
	var n := rng.randi_range(2, 4)
	for i in n:
		var a := rng.randf() * TAU
		var p := c + Vector2.from_angle(a) * rng.randf_range(0.0, 1.8) * (1.0 if i > 0 else 0.0)
		if s.play_distance(p) < DUMP_OUT - 1.5:
			continue
		var at := s.spot(p)
		if at == Vector3.INF:
			continue
		var yaw := rng.randf() * TAU
		match picks[i]:
			"mattress": _mattress(at, yaw)
			"fridge": _fridge(at, yaw)
			"sofa": _sofa(at, yaw)
			"tv": _tv(at, yaw)
			"tyres": _tyres(at)
			"bags": _bags(at)
		stats["things"] += 1
	# what blows about round a heap
	for i in rng.randi_range(2, 4):
		var p := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.8, 2.8)
		var at := s.spot(p)
		if at == Vector3.INF:
			continue
		match rng.randi_range(0, 2):
			0: SmallProps.cardboard_box(k, at, rng.randf() * TAU, Vector3(rng.randf_range(0.3, 0.6), rng.randf_range(0.2, 0.4), rng.randf_range(0.3, 0.5)), rng.randf() < 0.5)
			1: SmallProps.plank(k, at, rng.randf() * TAU, rng.randf_range(0.8, 1.8))
			2: SmallProps.litter(k, at, rng, 5, 1.2)


## A basis turned by yaw and tipped to sit on uneven ground.
func _b(yaw: float, tip := 0.06) -> Basis:
	var b := Basis(Vector3.UP, yaw)
	return Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, tip)) * b


func _mattress(at: Vector3, yaw: float) -> void:
	var stain := Color(0.72, 0.66, 0.52).lerp(Color(0.45, 0.38, 0.28), rng.randf())
	if rng.randf() < 0.35:
		# leant up, sagging
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -1.2)
		k.obox("sp_cloth", Transform3D(b, at + Vector3(0, 0.85, 0) + b.z * 0.1), Vector3(1.35, 1.9, 0.2), stain)
	else:
		var b := _b(yaw, 0.05)
		k.obox("sp_cloth", Transform3D(b, at + Vector3(0, 0.08, 0)), Vector3(1.35, 0.18, 1.9), stain)
		# the cover torn back at one corner, the foam showing
		k.obox("sp_cloth", Transform3D(b * Basis(Vector3.RIGHT, 0.3), at + b * Vector3(0.4, 0.2, 0.75)), Vector3(0.5, 0.02, 0.4), Color(0.85, 0.78, 0.45))


func _fridge(at: Vector3, yaw: float) -> void:
	var white := Color(0.86, 0.85, 0.8) * rng.randf_range(0.8, 1.0)
	var b := _b(yaw, 0.05) * Basis(Vector3.RIGHT, -PI / 2)      # on its back
	var body := at + Vector3(0, 0.34, 0)
	k.obox("sp_metal", Transform3D(b, body), Vector3(0.68, 1.6, 0.66), white)
	# the door swung open on its hinge, propped on the ground
	var hinge := body + b * Vector3(0.34, 0, 0.33)
	var db := b * Basis(Vector3.UP, rng.randf_range(1.0, 1.7))
	k.obox("sp_metal", Transform3D(db, hinge + db * Vector3(-0.34, 0, 0.03)), Vector3(0.68, 1.58, 0.06), white * 0.95)
	# rust round the bottom
	k.obox("sp_rust", Transform3D(b, body + b * Vector3(0, -0.78, 0.0)), Vector3(0.7, 0.06, 0.68), Color(0.4, 0.22, 0.1))


func _sofa(at: Vector3, yaw: float) -> void:
	var cloth: Color = [Color(0.35, 0.22, 0.15), Color(0.3, 0.33, 0.25), Color(0.42, 0.3, 0.32)][rng.randi_range(0, 2)]
	var b := _b(yaw, 0.08)
	var t := func(local: Vector3) -> Vector3: return at + b * local
	k.obox("sp_cloth", Transform3D(b, t.call(Vector3(0, 0.22, 0))), Vector3(1.9, 0.36, 0.85), cloth)
	k.obox("sp_cloth", Transform3D(b * Basis(Vector3.RIGHT, -0.18), t.call(Vector3(0, 0.62, -0.34))), Vector3(1.9, 0.6, 0.2), cloth)
	for side: float in [-1.0, 1.0]:
		k.obox("sp_cloth", Transform3D(b, t.call(Vector3(side * 0.85, 0.5, 0.02))), Vector3(0.2, 0.3, 0.8), cloth * 0.9)
	# the cushions slumped, one fallen off
	k.obox("sp_cloth", Transform3D(b * Basis(Vector3.FORWARD, 0.12), t.call(Vector3(-0.38, 0.46, 0.08))), Vector3(0.72, 0.14, 0.62), cloth * 1.1)
	k.obox("sp_cloth", Transform3D(b * Basis(Vector3.UP, 0.7) * Basis(Vector3.FORWARD, 0.2), t.call(Vector3(0.9, 0.08, 0.9))), Vector3(0.72, 0.14, 0.62), cloth * 1.05)


func _tv(at: Vector3, yaw: float) -> void:
	var b := _b(yaw, 0.15)
	k.obox("sp_plastic", Transform3D(b, at + b * Vector3(0, 0.24, 0)), Vector3(0.62, 0.48, 0.5), Color(0.2, 0.18, 0.16))
	# the screen, cracked dark glass
	k.obox("sp_glass", Transform3D(b, at + b * Vector3(0, 0.25, 0.252)), Vector3(0.5, 0.38, 0.01), Color(0.1, 0.12, 0.12))
	SmallProps.shards(k, at + b * Vector3(0, 0, 0.5), rng, 6, 0.25)


func _tyres(at: Vector3) -> void:
	if rng.randf() < 0.5:
		for i in rng.randi_range(2, 4):            # a stack, leaning
			TownDetail._tyre(k, at + Vector3(rng.randf_range(-0.05, 0.05), i * 0.19, rng.randf_range(-0.05, 0.05)), Vector3.FORWARD, false)
	else:
		for i in rng.randi_range(2, 3):            # rolled apart
			var p := at + Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
			var g := s.spot(Vector2(p.x, p.z))
			if g != Vector3.INF:
				TownDetail._tyre(k, g, Vector3.FORWARD, false)


func _bags(at: Vector3) -> void:
	for i in rng.randi_range(3, 6):
		var p := at + Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7))
		var g := s.spot(Vector2(p.x, p.z))
		if g != Vector3.INF:
			TownDetail._bin_bag(k, g, rng)
	SmallProps.litter(k, at, rng, 8, 1.4)
