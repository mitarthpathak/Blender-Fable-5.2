class_name WindLitter
extends Node3D
## Paper on the move (WorldPass.build calls attach()): sheets of old
## newspaper and flyers blown along the streets in gusts, skipping, flipping
## and sliding, and two plastic bags caught on the fences, flapping.
##
## A sheet travels down the wind over road, pavement and paths; where the
## ground under it is anything else (a lawn, a wall, the edge) or it has gone
## far enough, it starts again upwind. The ground is found by ray each frame,
## so the sheets follow the kerbs and the camber. Only while the town is shown.

const SHEETS := 12
const BAG_WIND := Vector3(0.94, 0.0, 0.34)
const OK_GROUND := ["ground_road", "ground_sidewalks", "ground_paths"]
const RUN := 34.0                               # metres a sheet goes before it starts again
## Where the sheets start, and the way each street funnels the wind: east
## along Ashgrove Street (road z 10.2..18.1), south down Mill Road (x 0..7).
const STARTS := [[Vector3(-28.0, 0, 11.5), Vector3(0.97, 0, 0.12)], [Vector3(-24.0, 0, 14.5), Vector3(0.98, 0, 0.05)],
	[Vector3(-18.0, 0, 17.0), Vector3(0.97, 0, -0.1)], [Vector3(-12.0, 0, 12.5), Vector3(0.96, 0, 0.15)],
	[Vector3(-6.0, 0, 15.5), Vector3(0.98, 0, 0.0)], [Vector3(-26.0, 0, 9.4), Vector3(1.0, 0, 0.0)],
	[Vector3(-20.0, 0, 18.9), Vector3(1.0, 0, 0.0)], [Vector3(2.0, 0, 21.0), Vector3(0.1, 0, 1.0)],
	[Vector3(5.0, 0, 24.0), Vector3(-0.08, 0, 1.0)], [Vector3(3.5, 0, 30.0), Vector3(0.05, 0, 1.0)],
	[Vector3(1.0, 0, 36.0), Vector3(0.0, 0, 1.0)], [Vector3(-14.0, 0, 13.0), Vector3(0.95, 0, 0.2)]]
var wp: WorldPass
var rng := RandomNumberGenerator.new()
var _sheets: Array = []       # [node, start, pos, travelled, seed, spin, alive]
var _bags: Array = []         # [node, anchor, seed]
var _t := 0.0
var stats := {"sheets": 0, "bags": 0}


static func attach(world_pass: WorldPass) -> Dictionary:
	if world_pass.town == null:
		return {}
	var w := WindLitter.new()
	w.name = "wind_litter"
	w.wp = world_pass
	world_pass.add_child(w)
	return w._build()


func _build() -> Dictionary:
	rng.seed = 6400
	var paper := _paper_material(Color(0.82, 0.8, 0.72))
	var flyer := _paper_material(Color(0.86, 0.78, 0.5))
	for i in SHEETS:
		var s: Vector3 = STARTS[i][0]
		var dir: Vector3 = (STARTS[i][1] as Vector3).normalized()
		var g := wp._surface(s.x, s.z)
		if g.is_empty() or not (String(g[0]) in OK_GROUND):
			continue
		var quad := QuadMesh.new()
		quad.size = Vector2(rng.randf_range(0.28, 0.42), rng.randf_range(0.36, 0.55)) if i % 3 else Vector2(0.21, 0.29)
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = paper if i % 3 else flyer
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 60.0
		add_child(mi)
		var start := Vector3(s.x, float(g[1]), s.z)
		# spread them along their runs so they are not all at the start
		var along := rng.randf() * 6.0
		_sheets.append([mi, start, start + dir * along, along, rng.randf() * 100.0, rng.randf_range(-1.0, 1.0), dir])
	# plastic bags snagged on the fences: a few cards that flap round their anchor
	for at: Vector3 in [Vector3(-31.0, 0.0, 30.0), Vector3(38.6, 0.0, 12.0)]:
		var bag := Node3D.new()
		add_child(bag)
		bag.position = at + Vector3(0, 1.1, 0)
		for k in 3:
			var q := QuadMesh.new()
			q.size = Vector2(0.32, 0.4)
			var mi := MeshInstance3D.new()
			mi.mesh = q
			mi.material_override = _paper_material(Color(0.9, 0.9, 0.88) if k else Color(0.85, 0.85, 0.82), true)
			mi.position = Vector3(0.12 * k, -0.05 * k, 0)
			mi.rotation = Vector3(0, k * 0.7, 0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bag.add_child(mi)
		_bags.append([bag, bag.position, rng.randf() * 100.0])
	stats["sheets"] = _sheets.size()
	stats["bags"] = _bags.size()
	return stats


func _paper_material(c: Color, thin := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if thin:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = 0.75
		m.roughness = 0.4
	return m


## How hard it is blowing now, 0..1: a slow swell with gusts on it.
func _gust(seed: float) -> float:
	var g := 0.5 + 0.5 * sin(_t * 0.31 + seed * 0.1) * sin(_t * 0.13 + 1.7)
	g += 0.35 * maxf(sin(_t * 1.3 + seed), 0.0) * maxf(sin(_t * 0.27 + seed * 0.3), 0.0)
	return clampf(g, 0.0, 1.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	delta = minf(delta, 0.1)
	_t += delta
	for s: Array in _sheets:
		var node: MeshInstance3D = s[0]
		var seed: float = s[4]
		var gust := _gust(seed)
		var speed := gust * gust * 3.2
		var pos: Vector3 = s[2]
		var dir: Vector3 = s[6]
		pos += (dir + dir.cross(Vector3.UP) * 0.25 * sin(_t * 0.7 + seed)).normalized() * speed * delta
		var travelled: float = float(s[3]) + speed * delta
		var g := wp._surface(pos.x, pos.z)
		if g.is_empty() or not (String(g[0]) in OK_GROUND) or travelled > RUN:
			pos = s[1]
			travelled = 0.0
			g = wp._surface(pos.x, pos.z)
		var ground: float = float(g[1]) if not g.is_empty() else pos.y
		# it lifts and skips when the gust is up, and lies flat when it drops
		var hop := maxf(sin(_t * (4.0 + gust * 3.0) + seed), 0.0) * gust * gust * 0.35
		pos.y = ground
		s[2] = pos
		s[3] = travelled
		var flip := float(s[5]) * _t * 3.0 * gust
		var lie := Basis(Vector3.RIGHT, -PI / 2.0)
		var b := Basis(Vector3.UP, atan2(dir.x, dir.z) + sin(_t * 0.5 + seed) * 0.6) \
			* Basis(Vector3.RIGHT, lerpf(0.0, sin(flip) * 1.2, gust)) * lie
		node.transform = Transform3D(b, pos + Vector3(0, 0.012 + hop, 0))
	for bag: Array in _bags:
		var n: Node3D = bag[0]
		var seed: float = bag[2]
		var gust := _gust(seed)
		n.rotation = Vector3(sin(_t * 9.0 + seed) * 0.5 * gust, atan2(BAG_WIND.x, BAG_WIND.z) + sin(_t * 2.0 + seed) * 0.3,
			-0.6 * gust + sin(_t * 13.0 + seed) * 0.25 * gust)
		n.position = (bag[1] as Vector3) + BAG_WIND * gust * 0.12
