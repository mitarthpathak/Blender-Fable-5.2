class_name FenceWear
extends RefCounted
## The town's tall board fences, worn the way old fences wear: a damp, mossy
## band along the foot where the boards meet the grass, grime run down from
## the top, and here and there a board come loose (hanging askew from its top
## nail) or fallen and lying at the foot. The runs are found from the fence
## mesh's own bottom rails; the boards are thin boxes with the fence's own
## wood, and have no collision (they lie flat or hang against the fence).

const RUN_MIN := 3.0             # a rail shorter than this is a gate or a post cap
const FOOT_RAIL := Vector2(-0.3, 0.1)   # height band of the bottom rail (world y)

var wp: WorldPass
var stats := {"runs": 0, "metres": 0, "decals": 0, "loose": 0, "fallen": 0}
var _rng := RandomNumberGenerator.new()


static func attach(world_pass: WorldPass) -> Dictionary:
	var f := FenceWear.new()
	f.wp = world_pass
	return f.build()


func build() -> Dictionary:
	_rng.seed = 4411
	var fence := wp.town.get_node_or_null("fence_tall") as MeshInstance3D
	if fence == null or fence.mesh == null or not fence.visible:
		return stats
	var wood := fence.mesh.surface_get_material(0)
	for run: Array in _runs(fence):
		_wear(run[0], run[1], run[2], wood)
	return stats


## [start, end, outward normal] of every long run, one per side of the fence,
## read from the faces of its bottom rail.
func _runs(fence: MeshInstance3D) -> Array:
	var f := fence.mesh.get_faces()
	var xf := fence.global_transform
	var seen := {}
	var out := []
	for i in range(0, f.size(), 3):
		var a := xf * f[i]
		var b := xf * f[i + 1]
		var c := xf * f[i + 2]
		var n := (b - a).cross(c - a).normalized()
		if absf(n.y) > 0.2 or a.y < FOOT_RAIL.x or a.y > FOOT_RAIL.y:
			continue
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		var along := Vector3(hi.x - lo.x, 0, hi.z - lo.z)
		if along.length() < RUN_MIN:
			continue
		var key := "%d,%d,%d,%d,%d" % [roundi(lo.x * 10), roundi(lo.z * 10), roundi(hi.x * 10), roundi(hi.z * 10), roundi(n.x + n.z * 3)]
		if seen.has(key):
			continue
		seen[key] = true
		var flat_n := Vector3(n.x, 0, n.z).normalized()
		out.append([Vector3(lo.x, 0, lo.z), Vector3(hi.x, 0, hi.z), flat_n])
	stats["runs"] = out.size()
	return out


func _wear(p0: Vector3, p1: Vector3, n: Vector3, wood: Material) -> void:
	var dir := (p1 - p0).normalized()
	var length := p0.distance_to(p1)
	stats["metres"] += roundi(length)
	var s := _rng.randf_range(0.5, 2.0)
	while s < length - 0.5:
		var p := p0 + dir * s
		var g := wp.ground_y(p.x + n.x * 0.3, p.z + n.z * 0.3, 4.0)
		s += _rng.randf_range(3.2, 5.0)
		if is_nan(g) or g > 1.0:
			continue
		var face := p + n * 0.03
		# the damp foot: moss and rot where the boards stand in the wet grass
		var w := _rng.randf_range(2.0, 3.4)
		wp.decal("moss_strip.png", Vector3(face.x, g + 0.3, face.z), -n, w, 0.6, 0.3,
			Color(0.8, 0.85, 0.75, _rng.randf_range(0.6, 0.95)), Vector3.UP, 45.0)
		stats["decals"] += 1
		# grime run down from the top, on some boards
		if _rng.randf() < 0.45:
			var h := _rng.randf_range(0.6, 1.3)
			wp.decal("grime_streaks.png", Vector3(face.x, g + 1.95 - h * 0.5, face.z), -n, _rng.randf_range(0.8, 1.8), h, 0.3,
				Color(0.7, 0.66, 0.6, _rng.randf_range(0.5, 0.85)), Vector3.UP, 45.0)
			stats["decals"] += 1
		var roll := _rng.randf()
		if roll < 0.16:
			_loose_board(face + dir * _rng.randf_range(-0.6, 0.6), g, dir, n, wood)
		elif roll < 0.32:
			_fallen_board(p + n * _rng.randf_range(0.35, 0.8), g, dir, wood)


## A board hanging from its top nail, swung a little off the line.
func _loose_board(at: Vector3, g: float, dir: Vector3, n: Vector3, wood: Material) -> void:
	var len := _rng.randf_range(1.55, 1.8)
	var swing := _rng.randf_range(0.12, 0.3) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var pivot := Vector3(at.x, g + 1.85, at.z) + n * 0.02
	var b := Basis(n, swing)                         # turned about the nail, in the fence's plane
	var centre := pivot + b * Vector3(0, -len * 0.5, 0)
	_board(Transform3D(Basis(dir, Vector3.UP, n).orthonormalized(), Vector3.ZERO), b, centre, Vector3(0.14, len, 0.02), wood)
	stats["loose"] += 1


## A board fallen off and lying in the grass at the foot.
func _fallen_board(at: Vector3, g: float, dir: Vector3, wood: Material) -> void:
	var len := _rng.randf_range(1.2, 1.8)
	var yaw := _rng.randf_range(-0.4, 0.4)
	var centre := Vector3(at.x, g + 0.012, at.z)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(len, 0.14, 0.02)
	box.material = wood
	mi.mesh = box
	mi.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(dir, Vector3.UP, dir.cross(Vector3.UP)).orthonormalized() * Basis(Vector3.RIGHT, -PI / 2.0), centre)
	mi.visibility_range_end = 60.0
	wp.town.add_child(mi)
	stats["fallen"] += 1


func _board(frame: Transform3D, swing: Basis, centre: Vector3, size: Vector3, wood: Material) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = wood
	mi.mesh = box
	mi.transform = Transform3D(swing * frame.basis, centre)
	mi.visibility_range_end = 60.0
	wp.town.add_child(mi)
