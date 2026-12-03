class_name MillRoadGround
extends RefCounted
## Sets the county road's trees, their red ribbons and the bank's grass clumps
## on the ground mesh they stand on. town.gd calls seat() before the trees and
## grass become MultiMeshes.
##
## Blender placed them on the curve the ground was built from
## (projects/03-town/tk/mill_road.py, surface()). The mesh only follows that
## curve at its columns (x = -22, -10, -5 ... 11, 19, 38), and between them it
## cuts straight across. So:
## - on the west bank sixteen trees stood up to a metre above the grass, roots
##   in the air;
## - in the east hollow seven were sunk up to two metres;
## - the tall grass clumps were seated at the lowest point under their spread
##   (half a metre down on the steepest bank), so their uphill side was cut off
##   by the slope and they looked broken.

## How far a tree's root flare goes into the ground.
const ROOT_SINK := 0.05
## A clump is set this far into the ground at its middle (times its scale):
## the downhill cards then touch, and the uphill ones keep most of their blades.
const CLUMP_SINK := 0.1


static func seat(town: Node3D) -> Dictionary:
	var ground := town.get_node_or_null("ground_mill_road") as MeshInstance3D
	if ground == null or ground.mesh == null:
		return {}
	var faces := ground.mesh.get_faces()
	var xf := ground.global_transform
	for i in faces.size():
		faces[i] = xf * faces[i]
	var tm := TriangleMesh.new()
	tm.create_from_faces(faces)
	var stats := {"trees": 0, "trees_lifted": 0, "trees_lowered": 0, "clumps": 0, "ribbon_vertices": 0}
	var trees: Array = []          # [old position, dy]
	for n in town.get_children():
		var nm := String(n.name)
		var is_tree := nm.begins_with("milltree_")
		if not (is_tree or nm.begins_with("grass_cm")) or not (n is Node3D):
			continue
		var node := n as Node3D
		var p := node.global_position
		var y := ground_y(tm, p.x, p.z)
		if is_nan(y):
			continue
		var dy := 0.0
		if is_tree:
			dy = y - ROOT_SINK - p.y
			stats["trees"] += 1
			if dy > 0.1:
				stats["trees_lifted"] += 1
			elif dy < -0.1:
				stats["trees_lowered"] += 1
			trees.append([p, dy])
		else:
			dy = y - CLUMP_SINK * node.scale.x - p.y
			stats["clumps"] += 1
		node.global_position = p + Vector3(0.0, dy, 0.0)
	stats["ribbon_vertices"] = _move_ribbons(town.get_node_or_null("detail_mill_ribbons") as MeshInstance3D, trees)
	return stats


## Height of the mesh in `tm` at (x, z), or NAN off it.
static func ground_y(tm: TriangleMesh, x: float, z: float) -> float:
	var hit := tm.intersect_segment(Vector3(x, 60.0, z), Vector3(x, -60.0, z))
	return (hit["position"] as Vector3).y if not hit.is_empty() else NAN


## Every third tree has a red ribbon round its trunk at 1.25 m (one mesh for
## all of them): each ribbon moves with its tree.
static func _move_ribbons(mi: MeshInstance3D, trees: Array) -> int:
	if mi == null or mi.mesh == null or trees.is_empty():
		return 0
	var xf := mi.global_transform
	var inv := xf.affine_inverse()
	var moved := 0
	var mesh := ArrayMesh.new()
	for si in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in v.size():
			var w := xf * v[i]
			for t: Array in trees:
				var base: Vector3 = t[0]
				if Vector2(w.x - base.x, w.z - base.z).length() < 0.9 and w.y > base.y + 0.8 and w.y < base.y + 1.9:
					v[i] = inv * (w + Vector3(0.0, t[1], 0.0))
					moved += 1
					break
		arrays[Mesh.ARRAY_VERTEX] = v
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(si, mi.mesh.surface_get_material(si))
	mi.mesh = mesh
	return moved
