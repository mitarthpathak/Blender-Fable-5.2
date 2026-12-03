class_name MillRoomClutter
extends RefCounted
## The small things in every room of the mill's east wing (MillWing.build
## calls build() last), on the desks, counters, beds, benches and shelves and
## across the floors:
##
## lobby        forms and folders, clipboards, mugs, a phone, magazines, an ashtray
## exam rooms   kidney dishes, syringes, bandages, medicine bottles, pills, towels
## ward         a glass and pills by each bed, a book, a bedpan, slippers, bandages
## corridors    papers blown along, a bucket and mop, a box, broken glass
## training     binders, books, clipboards, screwdrivers and papers on the benches
## office       a typewriter, a phone, folders, an ashtray, a mug, papers
## records      folders, binders and papers everywhere, boxes spilled open
## staff room   mugs, plates, a kettle, tins and jars, a radio, a newspaper, cans
##
## Each is set down on the surface really under it (SmallProps.put), so a
## mug is on a desk and not in it, and none lands on the props the wing
## already has. None of them has collision.

const SP = preload("res://scripts/world/small_props.gd")
const F := MillWing.F
const U := MillWing.U
## [room, floor y, x range, z range, things on the floor, things on tops]
const ROOMS := [
	["lobby", F, Vector2(20.2, 37.2), Vector2(138.8, 146.0), 22, 18],
	["exam", F, Vector2(20.2, 24.8), Vector2(146.6, 150.4), 8, 10],
	["exam", F, Vector2(29.8, 32.8), Vector2(146.6, 150.4), 8, 10],
	["corridor", F, Vector2(20.2, 32.8), Vector2(151.0, 152.8), 12, 0],
	["corridor", F, Vector2(20.2, 23.8), Vector2(153.4, 156.5), 6, 0],
	["ward", F, Vector2(24.4, 32.8), Vector2(153.4, 156.5), 12, 12],
	["corridor", F, Vector2(33.4, 37.2), Vector2(146.6, 149.0), 5, 0],
	["training", U, Vector2(20.2, 32.8), Vector2(138.8, 146.0), 20, 26],
	["office", U, Vector2(33.4, 37.2), Vector2(138.8, 146.0), 8, 10],
	["corridor", U, Vector2(20.2, 33.0), Vector2(146.6, 148.4), 10, 0],
	["records", U, Vector2(20.2, 26.2), Vector2(149.0, 156.5), 24, 16],
	["staff", U, Vector2(26.8, 32.8), Vector2(149.0, 156.5), 14, 18],
]

## Tops left as they were set (x, z, width, depth): the reception desk, whose
## things are placed by MillWing.reception_desk, the ward bed nearest the
## door with its locker (MillWing.dressed_bed), and the other three beds,
## whose cloth is not a shelf (their lockers still take a glass and pills).
const KEEP_CLEAR := [Rect2(29.7, 141.4, 2.95, 0.9), Rect2(27.1, 154.5, 1.6, 2.2),
	Rect2(24.9, 154.5, 1.0, 2.2), Rect2(29.3, 154.5, 1.0, 2.2), Rect2(31.5, 154.5, 1.0, 2.2)]

static var _tm: TriangleMesh


static func build(mi: Node3D, root: Node3D) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	# (the wing hangs under the deep rooms, hidden while the player is outside)
	var hidden: Array = []
	var n: Node = root
	while n != null and n is Node3D:
		if not (n as Node3D).visible:
			hidden.append(n)
			(n as Node3D).visible = true
		n = n.get_parent()
	_tm = SP.surfaces(root)
	for h: Node3D in hidden:
		h.visible = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 3301
	var k := MillKit.new()
	var stats := {}
	for r: Array in ROOMS:
		var room: String = r[0]
		var y: float = r[1]
		var xr: Vector2 = r[2]
		var zr: Vector2 = r[3]
		var floor_n := 0
		var top_n := 0
		for i in 2500:
			if floor_n >= int(r[4]) and top_n >= int(r[5]):
				break
			var x := rng.randf_range(xr.x, xr.y)
			var z := rng.randf_range(zr.x, zr.y)
			var t := _top(x, z, y) if top_n < int(r[5]) and not _kept_clear(x, z) else Vector3.INF
			if t != Vector3.INF:
				_on_top(room, k, t, rng)
				top_n += 1
				continue
			if floor_n < int(r[4]):
				var p := SP.put(_tm, x, z, y, 0.04, 0.2)
				if p != Vector3.INF:
					_on_floor(room, k, p, rng)
					floor_n += 1
		stats[room] = stats.get(room, 0) + floor_n + top_n
	SP.finish(k, root, "room_clutter", true, 24.0)
	_tm = null
	stats["triangles"] = k.triangle_count()
	stats["ms"] = Time.get_ticks_msec() - t0
	print("mill room clutter: ", stats)
	return stats


static func _kept_clear(x: float, z: float) -> bool:
	for r: Rect2 in KEEP_CLEAR:
		if r.has_point(Vector2(x, z)):
			return true
	return false


## A level top between knee and chest height over the floor at y: a desk,
## counter, bed, bench, table or cabinet. Vector3.INF if there is none.
static func _top(x: float, z: float, y: float) -> Vector3:
	var from := Vector3(x, y + 1.35, z)
	var to := Vector3(x, y + 0.4, z)
	var hit := _tm.intersect_segment(from, to)
	if hit.is_empty() or absf((hit["normal"] as Vector3).y) < 0.95:
		return Vector3.INF
	var at: Vector3 = hit["position"]
	for d: Vector3 in [Vector3(0.06, 0, 0), Vector3(-0.06, 0, 0), Vector3(0, 0, 0.06), Vector3(0, 0, -0.06)]:
		var h2 := _tm.intersect_segment(from + d, to + d)
		if h2.is_empty() or absf((h2["position"] as Vector3).y - at.y) > 0.012:
			return Vector3.INF
	return at


const FOLDERS := [Color(0.75, 0.6, 0.35), Color(0.55, 0.62, 0.7), Color(0.7, 0.35, 0.3), Color(0.5, 0.6, 0.4)]
const BINDERS := [Color(0.15, 0.25, 0.45), Color(0.12, 0.12, 0.12), Color(0.45, 0.15, 0.12), Color(0.2, 0.35, 0.25)]


static func _on_top(room: String, k: MillKit, p: Vector3, rng: RandomNumberGenerator) -> void:
	var yaw := rng.randf() * TAU
	var r := rng.randf()
	match room:
		"lobby":
			if r < 0.2: SP.folder(k, p, yaw, FOLDERS[rng.randi() % FOLDERS.size()])
			elif r < 0.35: SP.clipboard(k, p, yaw, rng)
			elif r < 0.5: SP.papers(k, p, yaw, rng, rng.randi_range(2, 5))
			elif r < 0.6: SP.mug(k, p, yaw)
			elif r < 0.68: SP.phone(k, p, yaw)
			elif r < 0.8: SP.book(k, p, yaw, Color.from_hsv(rng.randf(), 0.4, 0.6), Vector3(0.21, 0.008, 0.28))   # a magazine
			elif r < 0.9: SP.ashtray(k, p, rng)
			else: SP.glass_tumbler(k, p, -1.0)
		"exam":
			if r < 0.2: SP.kidney_dish(k, p, yaw)
			elif r < 0.35: SP.syringe(k, p, yaw)
			elif r < 0.5: SP.bandage(k, p, yaw)
			elif r < 0.68: SP.medicine_bottles(k, p, yaw, rng, rng.randi_range(2, 4))
			elif r < 0.78: SP.pills(k, p, rng, 5)
			elif r < 0.88: SP.towel(k, p, yaw, Color(0.85, 0.85, 0.82))
			else: SP.clipboard(k, p, yaw, rng)
		"ward":
			if r < 0.25: SP.glass_tumbler(k, p, rng.randf_range(0.0, 0.5))
			elif r < 0.45: SP.pill_bottle(k, p)
			elif r < 0.6: SP.book(k, p, yaw, SP.BOOK_COLOURS[rng.randi() % SP.BOOK_COLOURS.size()])
			elif r < 0.75: SP.kidney_dish(k, p, yaw)
			elif r < 0.88: SP.bandage(k, p, yaw)
			else: SP.towel(k, p, yaw, Color(0.85, 0.85, 0.82))
		"training":
			if r < 0.22: SP.binder(k, p, yaw, BINDERS[rng.randi() % BINDERS.size()], false)
			elif r < 0.38: SP.papers(k, p, yaw, rng, rng.randi_range(1, 4))
			elif r < 0.5: SP.book_stack(k, p, yaw, rng.randi_range(1, 3), rng)
			elif r < 0.62: SP.clipboard(k, p, yaw, rng)
			elif r < 0.72: SP.screwdriver(k, p, yaw)
			elif r < 0.8: SP.mug(k, p, yaw)
			elif r < 0.88: SP.wrench(k, p, yaw)
			else: SP.oil_can(k, p, yaw)
		"office":
			if r < 0.12: SP.typewriter(k, p, yaw)
			elif r < 0.24: SP.phone(k, p, yaw, Color(0.15, 0.12, 0.1))
			elif r < 0.44: SP.folder(k, p, yaw, FOLDERS[rng.randi() % FOLDERS.size()])
			elif r < 0.56: SP.ashtray(k, p, rng)
			elif r < 0.66: SP.mug(k, p, yaw, Color(0.7, 0.68, 0.6))
			elif r < 0.8: SP.papers(k, p, yaw, rng, rng.randi_range(2, 5))
			elif r < 0.9: SP.cigarettes(k, p, yaw)
			else: SP.glasses(k, p, yaw)
		"records":
			if r < 0.35: SP.folder(k, p, yaw, FOLDERS[rng.randi() % FOLDERS.size()])
			elif r < 0.55: SP.binder(k, p, yaw, BINDERS[rng.randi() % BINDERS.size()], false)
			elif r < 0.85: SP.papers(k, p, yaw, rng, rng.randi_range(2, 6))
			else: SP.clipboard(k, p, yaw, rng)
		"staff":
			if r < 0.18: SP.mug(k, p, yaw, Color.from_hsv(rng.randf(), 0.3, 0.75))
			elif r < 0.28: SP.plate(k, p)
			elif r < 0.35: SP.kettle(k, p, yaw)
			elif r < 0.45: SP.tin(k, p, Color.from_hsv(rng.randf(), 0.5, 0.6))
			elif r < 0.53: SP.jar(k, p, Color(0.4, 0.25, 0.12))
			elif r < 0.6: SP.radio(k, p, yaw)
			elif r < 0.7: SP.newspaper(k, p, yaw)
			elif r < 0.78: SP.ashtray(k, p, rng)
			elif r < 0.86: SP.bottle(k, p, Color(0.3, 0.2, 0.08), 0.26)
			elif r < 0.93: SP.cigarettes(k, p, yaw)
			else: SP.cutlery(k, p, yaw)
		_:
			SP.papers(k, p, yaw, rng, 2)


static func _on_floor(room: String, k: MillKit, p: Vector3, rng: RandomNumberGenerator) -> void:
	var yaw := rng.randf() * TAU
	var r := rng.randf()
	match room:
		"exam", "ward":
			if r < 0.3: SP.papers(k, p, yaw, rng, rng.randi_range(1, 3))
			elif r < 0.45: SP.bandage(k, p, yaw)
			elif r < 0.55: SP.pills(k, p, rng, 6)
			elif r < 0.65: SP.shards(k, p, rng, 8, 0.25)
			elif r < 0.75 and room == "ward": SP.pair(k, p, yaw, Color(0.55, 0.5, 0.45), rng)   # slippers
			elif r < 0.75: SP.syringe(k, p, yaw)
			elif r < 0.85: SP.bowl(k, p, Color(0.75, 0.75, 0.74), 0.13)   # a bedpan, an enamel basin
			else: SP.towel(k, p, yaw, Color(0.8, 0.8, 0.78))
		"records":
			if r < 0.6: SP.papers(k, p, yaw, rng, rng.randi_range(2, 6))
			elif r < 0.75: SP.folder(k, p, yaw, FOLDERS[rng.randi() % FOLDERS.size()])
			elif r < 0.85: SP.binder(k, p, yaw, BINDERS[rng.randi() % BINDERS.size()], false)
			else: SP.cardboard_box(k, p, yaw, Vector3(0.42, 0.28, 0.32), true)
		"staff":
			if r < 0.25: SP.can(k, p, yaw, Color.from_hsv(rng.randf(), 0.6, 0.6), rng.randf() < 0.5)
			elif r < 0.45: SP.newspaper(k, p, yaw)
			elif r < 0.6: SP.litter(k, p, rng, 3, 0.4)
			elif r < 0.7: SP.mug(k, p, yaw)
			elif r < 0.8: SP.bottle(k, p, Color(0.25, 0.35, 0.2), 0.28)
			else: SP.papers(k, p, yaw, rng, 2)
		"corridor":
			if r < 0.45: SP.papers(k, p, yaw, rng, rng.randi_range(1, 4))
			elif r < 0.55: SP.shards(k, p, rng, 10, 0.3)
			elif r < 0.62: SP.bucket(k, p, yaw, Color(0.45, 0.47, 0.45), rng.randf() < 0.5)
			elif r < 0.7: SP.cardboard_box(k, p, yaw, Vector3(0.4, 0.3, 0.3), rng.randf() < 0.5)
			elif r < 0.8: SP.folder(k, p, yaw, FOLDERS[rng.randi() % FOLDERS.size()])
			elif r < 0.9: SP.litter(k, p, rng, 2, 0.4)
			else: SP.can(k, p, yaw, Color(0.7, 0.1, 0.1), true)
		_:   # lobby, training room, office
			if r < 0.45: SP.papers(k, p, yaw, rng, rng.randi_range(1, 4))
			elif r < 0.55: SP.folder(k, p, yaw, FOLDERS[rng.randi() % FOLDERS.size()])
			elif r < 0.62: SP.binder(k, p, yaw, BINDERS[rng.randi() % BINDERS.size()], false)
			elif r < 0.7: SP.book(k, p, yaw, Color.from_hsv(rng.randf(), 0.4, 0.6), Vector3(0.21, 0.008, 0.28))
			elif r < 0.78: SP.can(k, p, yaw, Color.from_hsv(rng.randf(), 0.6, 0.6), true)
			elif r < 0.86: SP.shards(k, p, rng, 8, 0.25)
			elif r < 0.93: SP.cardboard_box(k, p, yaw, Vector3(0.45, 0.3, 0.35), rng.randf() < 0.6)
			else: SP.mug(k, p, yaw)
