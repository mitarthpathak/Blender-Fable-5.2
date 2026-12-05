class_name MillDrips
extends Node3D
## Water coming through the mill's roof (MillBuild calls build() with the
## deep halls' root):
##
## - drops falling from the leaks: over the spinning block's puddle, all
##   round the weaving shed's fallen corner, and along the sawtooth valleys
##   where the gutters rotted through;
## - each one lands in a puddle and throws a ring that spreads and fades;
## - the drops catch what light there is, so a lamp's beam shows them.
##
## Each leak has its own beat. The tops are found by ray up to whatever roof
## or beam is over the spot. Two small MultiMeshes moved in _process, only
## while the halls are shown.

const F := MillBuild.F
const C_X := MillBuild.C_X
const C_Z := MillBuild.C_Z
const TOOTH := MillBuild.TOOTH
const COLLAPSE := MillBuild.COLLAPSE
const G := 9.8
const RING_TIME := 0.7
const HIDDEN := Vector3(0, -500, 0)

var rng := RandomNumberGenerator.new()
var _drops: MultiMesh
var _rings: MultiMesh
var _leaks: Array = []        # [x, z, top, floor, period, offset, fall time]
var _t := 0.0
var stats := {"leaks": 0, "puddles": 0}


static func build(parent: Node3D) -> Dictionary:
	var d := MillDrips.new()
	d.name = "MillDrips"
	parent.add_child(d)
	return d._build()


func _build() -> Dictionary:
	rng.seed = 4711
	var spots: Array[Vector2] = [Vector2(3.0, 149.0), Vector2(3.6, 149.4)]       # the spinning block's puddle
	# round the fallen corner, where the rain gets in
	for i in 6:
		spots.append(Vector2(COLLAPSE.end.x + rng.randf_range(-1.5, 0.6), rng.randf_range(COLLAPSE.position.y + 0.5, COLLAPSE.end.y - 0.5)))
	# along the valleys, where the gutters rotted
	for t in range(1, 7):
		var z := 183.0 - t * TOOTH
		for i in rng.randi_range(1, 2):
			var x := rng.randf_range(C_X.x + 14.0, C_X.y - 3.0)
			spots.append(Vector2(x, z + rng.randf_range(-0.1, 0.1)))
	var space := get_world_3d().direct_space_state
	for p in spots:
		var floor_y := F
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, F + 3.0, p.y), Vector3(p.x, F - 0.5, p.y)))
		if not down.is_empty():
			floor_y = (down["position"] as Vector3).y
		var top := MillBuild.C_WALL - 0.2
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, floor_y + 0.3, p.y), Vector3(p.x, floor_y + 18.0, p.y)))
		if not up.is_empty():
			top = (up["position"] as Vector3).y - 0.03
		if top - floor_y < 1.5:
			continue
		var period := rng.randf_range(0.9, 3.2)
		_leaks.append([p.x, p.y, top, floor_y, period, rng.randf() * period, sqrt(2.0 * (top - floor_y) / G)])
		# its puddle
		if p.distance_to(Vector2(3.2, 149.0)) > 1.5:
			MillBuild.decal(self, "res://assets/town/textures/puddle.png", Vector3(p.x, floor_y, p.y), Vector3.DOWN,
				rng.randf_range(0.9, 1.8), rng.randf_range(0.8, 1.5), 0.3, Color.WHITE,
				Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized())
			stats["puddles"] += 1
	stats["leaks"] = _leaks.size()
	if _leaks.is_empty():
		return stats
	_drops = _multimesh(_drop_mesh(), "drips_drops")
	_rings = _multimesh(_ring_mesh(), "drips_rings")
	_place()
	return stats


func _multimesh(mesh: Mesh, nm: String) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = _leaks.size()
	var node := MultiMeshInstance3D.new()
	node.name = nm
	# moved every drawn frame (_process): drawn where put, not smoothed between physics steps
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.layers = MillInterior.LAYER
	add_child(node)
	return mm


func _process(delta: float) -> void:
	if _drops == null or not is_visible_in_tree():
		return
	_t += delta
	_place()


func _place() -> void:
	for i in _leaks.size():
		var l: Array = _leaks[i]
		var phase := fmod(_t + float(l[5]), float(l[4]))
		var fall: float = l[6]
		var x: float = l[0]
		var z: float = l[1]
		if phase < fall:
			var y: float = float(l[2]) - 0.5 * G * phase * phase
			# stretched by its speed
			var stretch := 1.0 + minf(G * phase * 0.12, 1.5)
			_drops.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(1, stretch, 1)), Vector3(x, y, z)))
		else:
			_drops.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), HIDDEN))
		var since := phase - fall
		if since >= 0.0 and since < RING_TIME:
			var k := since / RING_TIME
			_rings.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * lerpf(0.03, 0.3, sqrt(k))), Vector3(x, float(l[3]) + 0.006, z)))
			_rings.set_instance_color(i, Color(1, 1, 1, (1.0 - k) * 0.7))
		else:
			_rings.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), HIDDEN))


func _drop_mesh() -> Mesh:
	var m := SphereMesh.new()
	m.radius = 0.012
	m.height = 0.045
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.8, 0.85, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.05
	mat.metallic_specular = 1.0
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.22, 0.25)
	m.material = mat
	return m


## A thin ring 1 m across (scaled down), lying flat.
func _ring_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 20
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var o0 := Vector3(cos(a0), 0, sin(a0)) * 0.5
		var o1 := Vector3(cos(a1), 0, sin(a1)) * 0.5
		var i0 := o0 * 0.86
		var i1 := o1 * 0.86
		for v in [i0, o1, o0, i0, i1, o1]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.8, 0.85, 0.9)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.05
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	return mesh
