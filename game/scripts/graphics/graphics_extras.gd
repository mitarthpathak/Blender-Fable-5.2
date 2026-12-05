class_name GraphicsExtras
extends Node
## A detail and image-quality pass over both worlds, all in code like the
## rest (main.gd calls GraphicsExtras.attach(self) once its environment is
## made):
##
## - **Post-processing** (post_fx.gdshader): fine film grain that sits in the
##   shadows, a soft vignette, a cool-shadow / warm-light split tone and a
##   gentle contrast curve; on High also a trace of chromatic aberration at
##   the edges of the frame.
## - **The flashlight** gets a real beam pattern: a hot centre, a darker band,
##   the bright ring of the reflector, a dim spill, and a lens that has not
##   been cleaned (light_projector).
## - **Ground mist** (High): patches of low mist that drift slowly along the
##   streets and down the county road (ground_mist.gdshader, FogVolumes); thinner
##   in clear weather; kept out of the house.
## - **Dust** hanging in the house's rooms, seen where a lamp or the
##   flashlight catches it.
## - **Cobwebs** in the corners of the ceilings.
## - **The television** shows static, flickering with its light.
## - **Breath**: outdoors the player's breath shows in the cold, where light
##   catches it.
## - **Depth of field** (High): the far street softens a little, and aiming
##   down the sight in first person blurs the rifle in front of the eye.
## - **Sharper ground**: 16x anisotropic filtering on High (4x on Low), and on
##   High higher-quality ambient occlusion, reflections and volumetric fog.
##
## Command line: --gfx-selftest, --gfx-shots [--out=dir].

## The player's house rooms, from the reflection probes in world.tscn: centre, size.
const ROOMS := {
	"hall": [Vector3(1.2, 1.35, -4.0), Vector3(2.4, 2.7, 8.0)],
	"living": [Vector3(4.92, 1.35, -2.2), Vector3(4.76, 2.7, 4.4)],
	"kitchen": [Vector3(4.92, 1.35, -6.27), Vector3(4.76, 2.7, 3.46)],
	"landing": [Vector3(1.2, 4.41, -4.0), Vector3(2.4, 2.7, 8.0)],
	"bedroom": [Vector3(4.92, 4.41, -2.2), Vector3(4.76, 2.7, 4.4)],
	"bathroom": [Vector3(4.92, 4.41, -6.27), Vector3(4.76, 2.7, 3.46)],
}
## Ceiling corners for cobwebs: room, which corner (x sign, z sign).
const WEBS := [["hall", -1, -1], ["hall", 1, 1], ["living", 1, -1], ["living", 1, 1], ["kitchen", 1, -1],
	["kitchen", -1, -1], ["landing", -1, 1], ["bedroom", 1, -1], ["bathroom", 1, 1], ["bathroom", -1, -1]]
const HOUSE := Rect2(-0.5, -8.5, 8.8, 9.0)
const MILL := Rect2(-44.0, 138.3, 82.0, 45.0)

var main: Node
var player: CharacterBody3D
var post: ColorRect
var mist: Array[FogVolume] = []
var dust: Array[GPUParticles3D] = []
var webs: Array[MeshInstance3D] = []
var tv_screen: MeshInstance3D
var breath: GPUParticles3D

var _quality := ""
var _post_mat: ShaderMaterial
var _mist_mat: ShaderMaterial
var _tv_mat: ShaderMaterial
var _tv_light: Light3D
var _cookie: Texture2D
var _attributes: CameraAttributesPractical
var _breath_timer := 2.0
var _weather_timer := 0.0


static func attach(main_node: Node) -> GraphicsExtras:
	var g := GraphicsExtras.new()
	g.name = "GraphicsExtras"
	g.main = main_node
	main_node.add_child(g)
	return g


func _ready() -> void:
	_make_post()
	_attributes = CameraAttributesPractical.new()
	_cookie = _flashlight_cookie()
	# the world is added before the environment is set up; the house and the
	# town are there now
	_make_mist()
	_make_house_details.call_deferred()
	_make_breath()
	if "--gfx-selftest" in OS.get_cmdline_user_args():
		_self_test.call_deferred()
	elif "--gfx-shots" in OS.get_cmdline_user_args():
		_shots.call_deferred()


func _house() -> Node3D:
	for n in main.get_children():
		if n is Node3D and n.has_node("House"):
			return n.get_node("House")
	return null


# --- Post-processing ---------------------------------------------------------------------

func _make_post() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -1                      # under every HUD and menu
	add_child(layer)
	post = ColorRect.new()
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = load("res://scripts/graphics/post_fx.gdshader")
	post.material = _post_mat
	layer.add_child(post)
	post.visible = not "--no-post" in OS.get_cmdline_user_args()
	if "--no-grain" in OS.get_cmdline_user_args():    # comparison captures: no grain or fringes
		_post_mat.set_shader_parameter("grain", 0.0)
		_post_mat.set_shader_parameter("aberration", 0.0)


# --- The flashlight ----------------------------------------------------------------------------

## A flashlight's beam pattern, as it shows on a wall: a hot centre, a slightly
## darker band, the bright ring from the reflector, a dim wide spill, and the
## smudges of a lens that has been in a pocket.
func _flashlight_cookie() -> Texture2D:
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var smudges: Array = []
	for i in 7:
		smudges.append([Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)), rng.randf_range(0.06, 0.16), rng.randf_range(0.08, 0.2)])
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5) / size * 2.0 - Vector2.ONE
			var r := p.length()
			var core := exp(-pow(r / 0.2, 2.0)) * 0.55
			var body := (1.0 - smoothstep(0.0, 0.62, r)) * 0.5
			var ring := exp(-pow((r - 0.58) / 0.06, 2.0)) * 0.32
			var spill := (1.0 - smoothstep(0.6, 1.0, r)) * 0.16
			var v := core + body + ring + spill
			# faint concentric ripples from the reflector, and radial streaks
			v *= 0.94 + 0.06 * sin(r * 60.0) + 0.03 * sin(atan2(p.y, p.x) * 23.0)
			for s in smudges:
				var d := p.distance_to(s[0])
				v *= 1.0 - s[2] * exp(-pow(d / s[1], 2.0))
			v = clampf(v, 0.0, 1.0)
			var warm := smoothstep(0.45, 0.9, r)       # the edge of the beam a little warmer
			img.set_pixel(x, y, Color(v, v * (1.0 - 0.06 * warm), v * (1.0 - 0.16 * warm), 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _dress_flashlight() -> void:
	var lamp: SpotLight3D = player.get("flashlight")
	if lamp == null or lamp.light_projector == _cookie:
		return
	lamp.light_projector = _cookie
	lamp.spot_angle = 29.0
	lamp.spot_angle_attenuation = 0.35
	lamp.light_energy = 7.5
	lamp.spot_range = 22.0
	lamp.shadow_blur = 1.4


# --- Ground mist ------------------------------------------------------------------------------

func _make_mist() -> void:
	var noise := NoiseTexture3D.new()
	noise.width = 64
	noise.height = 32
	noise.depth = 64
	noise.seamless = true
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.06
	fn.fractal_octaves = 3
	noise.noise = fn
	_mist_mat = ShaderMaterial.new()
	_mist_mat.shader = load("res://scripts/graphics/ground_mist.gdshader")
	_mist_mat.set_shader_parameter("noise_tex", noise)
	# the streets and yards, Mill Road and the county road down to the mill yard
	for box in [AABB(Vector3(-34.0, -1.2, -12.0), Vector3(76.0, 3.6, 34.0)), AABB(Vector3(-4.0, -1.2, 22.0), Vector3(16.0, 3.6, 40.0)),
			AABB(Vector3(-6.0, -4.0, 60.0), Vector3(20.0, 5.5, 77.0))]:
		var v := FogVolume.new()
		v.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		v.size = box.size
		v.position = box.get_center()
		v.material = _mist_mat
		add_child(v)
		mist.append(v)
	# and kept out of the house: a volume that takes fog away
	var clear := FogMaterial.new()
	clear.density = -2.0
	var house := FogVolume.new()
	house.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	house.size = Vector3(HOUSE.size.x, 8.0, HOUSE.size.y)
	house.position = Vector3(HOUSE.get_center().x, 3.0, HOUSE.get_center().y)
	house.material = clear
	add_child(house)
	mist.append(house)


# --- In the house ----------------------------------------------------------------------------------

func _make_house_details() -> void:
	var house := _house()
	if house == null:
		return
	_make_dust()
	_make_webs()
	_make_tv(house)


func _make_dust() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.006, 0.006)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(0.95, 0.92, 0.85, 0.7)
	m.roughness = 1.0
	m.disable_receive_shadows = false
	quad.material = m
	for room in ROOMS:
		var c: Vector3 = ROOMS[room][0]
		var s: Vector3 = ROOMS[room][1]
		var p := GPUParticles3D.new()
		p.name = "dust_" + room
		p.amount = int(clampf(s.x * s.z * 2.2, 18.0, 60.0))
		p.lifetime = 14.0
		p.preprocess = 14.0
		p.position = c
		p.visibility_aabb = AABB(-s / 2.0 - Vector3.ONE * 0.5, s + Vector3.ONE)
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = s / 2.0 * 0.92
		pm.gravity = Vector3(0, -0.004, 0)
		pm.initial_velocity_min = 0.0
		pm.initial_velocity_max = 0.02
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.25
		pm.turbulence_noise_scale = 1.5
		pm.turbulence_influence_min = 0.02
		pm.turbulence_influence_max = 0.06
		pm.scale_min = 0.5
		pm.scale_max = 1.6
		var fade := Curve.new()
		fade.add_point(Vector2(0, 0))
		fade.add_point(Vector2(0.15, 1))
		fade.add_point(Vector2(0.85, 1))
		fade.add_point(Vector2(1, 0))
		var ft := CurveTexture.new()
		ft.curve = fade
		pm.alpha_curve = ft
		p.process_material = pm
		p.draw_pass_1 = quad
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		dust.append(p)


## A cobweb, drawn here: threads fanning out from the corner, the spiral
## between them sagging, some of it torn.
func _web_texture() -> Texture2D:
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var threads := 8
	var gaps: Array = []
	for i in 6:
		gaps.append([rng.randf_range(0.2, 0.9), rng.randf_range(0.0, 1.0), rng.randf_range(0.05, 0.12)])
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, size - y - 0.5) / size      # the corner at the image's bottom left (the quad's origin)
			var r := p.length()
			if r < 0.01 or r > 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var a := atan2(p.y, p.x) / (PI / 2.0)          # 0..1 across the corner
			var spoke := absf(fposmod(a * threads + 0.5, 1.0) - 0.5) / threads * PI / 2.0 * r * size
			var thread := 1.0 - smoothstep(1.4, 3.0, spoke)
			# the spiral: rings that sag towards the middle between two spokes
			var between := absf(fposmod(a * threads, 1.0) - 0.5) * 2.0
			var ring_r := r + (1.0 - between) * 0.018
			var ring_d := absf(fposmod(ring_r * 18.0, 1.0) - 0.5) / 18.0 * size
			var ring := (1.0 - smoothstep(1.1, 2.4, ring_d)) * smoothstep(0.08, 0.16, r)
			# old webs hold dust: a grey haze thickest in the corner
			var haze := 0.3 * (1.0 - smoothstep(0.0, 0.6, r)) * (0.6 + 0.4 * sin(x * 0.31) * sin(y * 0.27))
			var v := maxf(maxf(thread, ring * 0.85), haze)
			for g in gaps:
				if absf(r - g[0]) < g[2] and absf(a - g[1]) < 0.12:
					v *= 0.05
			v *= 1.0 - smoothstep(0.7, 1.0, r)
			img.set_pixel(x, y, Color(0.82, 0.81, 0.77, clampf(v, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _make_webs() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _web_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.6
	mat.metallic_specular = 0.8              # threads catch the light
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	var quad := QuadMesh.new()
	quad.size = Vector2(0.95, 0.95)
	quad.center_offset = Vector3(0.475, 0.475, 0.0)      # the texture's corner at the node
	# the probe boxes are a little larger than the rooms: find the real walls
	# and ceiling with rays, once the house's collision is in the physics space
	await get_tree().physics_frame
	await get_tree().physics_frame
	for w in WEBS:
		var c: Vector3 = ROOMS[w[0]][0]
		var s: Vector3 = ROOMS[w[0]][1]
		var sx: float = w[1]
		var sz: float = w[2]
		var y := c.y + s.y / 2.0 - 0.3
		var wall_x := _probe(Vector3(c.x, y, c.z + sz * s.z * 0.3), Vector3(sx, 0, 0), s.x / 2.0 + 0.6, c.x + sx * (s.x / 2.0 - 0.15))
		var wall_z := _probe(Vector3(c.x + sx * s.x * 0.3, y, c.z), Vector3(0, 0, sz), s.z / 2.0 + 0.6, c.z + sz * (s.z / 2.0 - 0.15))
		var ceiling := _probe(Vector3(wall_x - sx * 0.3, y, wall_z - sz * 0.3), Vector3.UP, 1.0, c.y + s.y / 2.0 - 0.1)
		var corner := Vector3(wall_x - sx * 0.025, ceiling - 0.025, wall_z - sz * 0.025)
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# across the corner: its plane cuts the two walls and the ceiling at 45 degrees
		var down := Vector3(0, -1, 0)
		var x_axis := Vector3(-sx, 0, 0) * 1.0
		var y_axis := Vector3(0, 0, -sz) * 0.88 + down * 0.48
		var z_axis := x_axis.cross(y_axis).normalized()
		mi.transform = Transform3D(Basis(x_axis.normalized(), y_axis.normalized(), z_axis), corner)
		add_child(mi)
		webs.append(mi)


## Distance along `dir` (a unit axis) to the first wall from `from`, as that
## coordinate; `fallback` if nothing is hit within `reach`.
func _probe(from: Vector3, dir: Vector3, reach: float, fallback: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * reach)
	q.collision_mask = 1
	var hit := main.get_viewport().world_3d.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return fallback
	return (hit["position"] as Vector3).dot(dir.abs())


## The television in the living room, showing snow: a screen laid over the set's
## face that is towards the room, its picture flickering with the set's light.
func _make_tv(house: Node3D) -> void:
	var tv := house.find_child("television", true, false) as MeshInstance3D
	if tv == null:
		return
	_tv_light = main.get_node_or_null("light_tv_flicker") as Light3D   # main.gd's own, not the model's marker
	var box := tv.global_transform * tv.get_aabb()
	var room := Vector3(4.6, box.get_center().y, -2.2)
	var to_room := room - box.get_center()
	var face := Vector3.ZERO
	var w := 0.0
	var h := box.size.y * 0.62
	if absf(to_room.x) > absf(to_room.z):
		face = Vector3(signf(to_room.x), 0, 0)
		w = box.size.z * 0.72
	else:
		face = Vector3(0, 0, signf(to_room.z))
		w = box.size.x * 0.72
	var centre := box.get_center() + face * (box.size.dot(face.abs()) / 2.0 + 0.004) + Vector3(0, box.size.y * 0.06, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(w, h)
	_tv_mat = ShaderMaterial.new()
	_tv_mat.shader = load("res://scripts/graphics/tv_static.gdshader")
	quad.material = _tv_mat
	tv_screen = MeshInstance3D.new()
	tv_screen.mesh = quad
	tv_screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tv_screen)
	tv_screen.global_transform = Transform3D(Basis.looking_at(-face, Vector3.UP), centre)


# --- Breath ----------------------------------------------------------------------------------------

func _make_breath() -> void:
	breath = GPUParticles3D.new()
	breath.one_shot = true
	breath.emitting = false
	breath.amount = 12
	breath.lifetime = 1.9
	breath.explosiveness = 0.75
	breath.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0.15, -1)
	pm.spread = 16.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.45
	pm.gravity = Vector3(0, 0.06, 0)
	pm.damping_min = 0.3
	pm.damping_max = 0.6
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1.0))
	var gt := CurveTexture.new()
	gt.curve = grow
	pm.scale_curve = gt
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.22))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	breath.process_material = pm
	var puff := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	puff.gradient = g
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	puff.width = 64
	puff.height = 64
	var quad := QuadMesh.new()
	quad.size = Vector2(0.28, 0.28)
	var m := StandardMaterial3D.new()
	m.albedo_texture = puff
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.92, 0.94, 0.98)
	m.roughness = 1.0
	quad.material = m
	breath.draw_pass_1 = quad
	breath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	breath.visibility_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	add_child(breath)


func _breathe(delta: float) -> void:
	_breath_timer -= delta
	if _breath_timer > 0.0:
		return
	var flat := Vector2(player.velocity.x, player.velocity.z).length()
	_breath_timer = randf_range(2.2, 3.0) if flat > CharacterRig.WALK_SPEED + 0.5 else randf_range(3.4, 4.6)
	var at := player.global_position
	if HOUSE.has_point(Vector2(at.x, at.z)) or MILL.has_point(Vector2(at.x, at.z)):
		return
	var cam: Camera3D = player.get("camera")
	var rig = player.get("rig")
	var mouth: Vector3
	var facing: Basis
	if rig:
		mouth = rig.eye_position() + Vector3(0, -0.1, 0)
		facing = (rig as Node3D).global_transform.basis.orthonormalized()
	else:
		mouth = player.global_position + Vector3(0, 1.5, 0)
		facing = player.global_transform.basis
	if player.get("first_person") and cam:
		facing = cam.global_transform.basis.orthonormalized()
	mouth += -facing.z * 0.12
	breath.global_transform = Transform3D(facing, mouth)
	breath.restart()


# --- Every frame --------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if player == null:
		player = main.get("player")
		if player == null:
			return
	_dress_flashlight()
	var q: String = main.get("quality")
	if q != _quality:
		_apply_quality(q)
	_update_camera()
	_weather_timer -= delta
	if _weather_timer <= 0.0:
		_weather_timer = 1.0
		_update_mist()
	if _tv_mat and _tv_light:
		var base: float = _tv_light.get_meta("preset_energy", 1.6)
		_tv_mat.set_shader_parameter("level", clampf(_tv_light.light_energy / maxf(base, 0.001), 0.0, 1.5))
	_post_mat.set_shader_parameter("grain_time", fmod(Time.get_ticks_msec() / 1000.0, 1000.0))
	if not get_tree().paused:
		_breathe(delta)


func _apply_quality(q: String) -> void:
	_quality = q
	var high := q == "high"
	_post_mat.set_shader_parameter("high", high)
	for v in mist:
		v.visible = high
	get_viewport().anisotropic_filtering_level = Viewport.ANISOTROPY_16X if high else Viewport.ANISOTROPY_4X
	if high:
		RenderingServer.environment_set_volumetric_fog_volume_size(96, 96)
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH, true, 0.5, 2, 50.0, 300.0)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_HIGH, true, 0.5, 4, 50.0, 300.0)
	else:
		RenderingServer.environment_set_volumetric_fog_volume_size(64, 64)
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50.0, 300.0)


## High: the far street softens a little; aiming down the sight in first
## person, the rifle in front of the eye blurs.
func _update_camera() -> void:
	var cam: Camera3D = player.get("camera")
	if cam == null:
		return
	if _quality != "high":
		if cam.attributes == _attributes:
			cam.attributes = null
		return
	if cam.attributes != _attributes:
		cam.attributes = _attributes
	_attributes.dof_blur_far_enabled = true
	_attributes.dof_blur_far_distance = 34.0
	_attributes.dof_blur_far_transition = 30.0
	_attributes.dof_blur_amount = 0.05
	var aiming: bool = player.get("first_person") and (player.get("force_aim") or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	_attributes.dof_blur_near_enabled = aiming
	_attributes.dof_blur_near_distance = 0.32
	_attributes.dof_blur_near_transition = 0.18


## Mist is thick on a foggy night, thin on a clear day, between the two in
## normal weather.
func _update_mist() -> void:
	var presets := main.get_node_or_null("LightingPresets")
	var amount := 1.0
	if presets:
		var thick: float = {"foggy": 1.0, "normal": 0.6}.get(presets.get("weather"), 0.4)
		var day: bool = (presets.call("preset") as LightingPreset).sky_sun_disc > 0.2
		amount = thick * (0.6 if day else 1.0)
	_mist_mat.set_shader_parameter("amount", amount)


# --- Checks ----------------------------------------------------------------------------------------

func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


## `-- --gfx-selftest`: everything made and switched with the quality setting.
func _self_test() -> void:
	await _wait(10)
	var ok := true
	var lamp: SpotLight3D = player.get("flashlight") if player else null
	var good: bool = lamp != null and lamp.light_projector != null
	ok = ok and good
	print("TEST gfx: flashlight beam pattern on: %s" % ("PASS" if good else "FAIL"))
	print("TEST gfx: %d mist volumes, %d dust emitters, %d cobwebs, television screen %s, post %s" % [
		mist.size(), dust.size(), webs.size(), tv_screen != null, post != null])
	ok = ok and post != null and mist.size() >= 4 and (_house() == null or (dust.size() == 6 and webs.size() == WEBS.size() and tv_screen != null))
	main.call("set_quality", "high")
	await _wait(3)
	var cam: Camera3D = player.get("camera")
	good = cam.attributes == _attributes and mist[0].visible and get_viewport().anisotropic_filtering_level == Viewport.ANISOTROPY_16X
	main.call("set_quality", "low")
	await _wait(3)
	good = good and cam.attributes == null and not mist[0].visible
	ok = ok and good
	print("TEST gfx: High turns on depth of field, mist and 16x filtering, Low turns them off: %s" % ("PASS" if good else "FAIL"))
	print("TEST gfx-selftest passed: ", ok)
	get_tree().quit()


## `-- --gfx-shots [--out=dir]`: views for checking. Needs a window.
func _shots() -> void:
	var out := "res://screenshots/graphics"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	await _wait(30)
	for n in ["_hud", "_prompt"]:
		var item = main.get(n)
		if item:
			item.visible = false
	var town := not get_tree().get_nodes_in_group("outdoor_world").is_empty()
	var views := [["hall_torch", Vector3(1.0, 1.62, -0.6), Vector3(1.3, 1.5, -7.0), true, false]]
	if tv_screen:
		var tv := tv_screen.global_position
		views.append(["living_tv", tv + Vector3(-2.2, 0.75, -0.3), tv, true, false])
	if webs.size() > 2:
		var web := webs[2].global_position
		views.append(["corner_web", web + Vector3(-1.35, -1.08, 1.17), web, true, false])
	if town:
		views += [["street_mist", Vector3(9.5, 1.65, 9.4), Vector3(2.0, 0.4, 24.0), false, false],
			["mill_road_mist", Vector3(5.0, 0.63, 79.0), Vector3(3.6, -1.4, 102.0), false, false],
			["breath", Vector3(3.2, -0.5, 13.0), Vector3(3.2, 1.0, 20.0), true, true]]
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.05
	cam.attributes = _attributes
	main.add_child(cam)
	for v in views:
		var lamp: SpotLight3D = null
		if v[4]:
			# the player itself: first person, outdoors, breathing
			player.global_position = v[1]
			player.reset_physics_interpolation()
			player.face(PI)
			player.call("set_first_person", true)
			(player.get("camera") as Camera3D).make_current()
			_breath_timer = 0.0
			await _wait(4)
			_breath_timer = 0.0
			await _wait(8)
		else:
			cam.make_current()
			cam.look_at_from_position(v[1], v[2], Vector3.UP)
			if v[3]:
				lamp = (player.get("flashlight") as SpotLight3D).duplicate() as SpotLight3D
				lamp.visible = true
				cam.add_child(lamp)
			await _wait(40)
		await RenderingServer.frame_post_draw
		var path := "%s/%s_%s.png" % [out, v[0], main.get("quality")]
		get_viewport().get_texture().get_image().save_png(path)
		print("SHOT ", path)
		if lamp:
			lamp.queue_free()
	get_tree().quit()
