class_name HouseDetail
extends RefCounted
## The small things a family leaves about a house: on the tables, counters,
## nightstands, shelves and floors of every room (SmallProps). Each is set down
## on whatever surface is really there (SmallProps.put), so nothing floats or
## sinks, and nothing lands on the lamps and ornaments already in the model.
##
## The house model is in metres with its ground floor at y 0 and its first
## floor at y 3.06; the rooms (x, z):
##   hall 0..2.4, -8..0       living 2.54..7.3, -4.4..0     kitchen 2.54..7.3, -8..-4.54
##   landing 0..2.4, -8..0    bedroom 2.54..7.3, -4.4..0    bathroom 2.54..7.3, -8..-4.54
##   utility (first floor) 2.54..4.2, -6.1..-4.54

const SP = preload("res://scripts/world/small_props.gd")
## Not surfaces to put things on: overhead, see-through or hanging.
const SKIP := ["shade_", "pendant_", "electrics_", "curtain_", "blind_", "coat_", "glass_", "window_",
	"clothesline", "kitchen_wall_cabinets", "kitchen_hood", "bathroom_cabinet", "roof", "ceiling_"]
const F1 := 3.06   # the first floor

static var _tm: TriangleMesh
static var placed := 0
static var missed := 0


static func build(house: Node3D) -> Dictionary:
	_tm = SP.surfaces(house, SKIP)
	placed = 0
	missed = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var k := MillKit.new()
	_living(k, rng)
	_kitchen(k, rng)
	_hall(k, rng)
	_bedroom(k, rng)
	_bathroom(k, rng)
	_upstairs(k, rng)
	var root := Node3D.new()
	root.name = "clutter_details"   # "clutter_": no collision (main.gd)
	house.add_child(root)
	SP.finish(k, root, "clutter_details", true, 30.0)
	_tm = null
	return {"placed": placed, "missed": missed, "triangles": k.triangle_count()}


## Put something down at (x, z) on the surface about y high, or leave it out.
static func _put(x: float, z: float, y: float, make: Callable, tol := 0.06) -> void:
	var p := SP.put(_tm, x, z, y, tol)
	if p == Vector3.INF:
		missed += 1
		return
	make.call(p)
	placed += 1


static func _living(k: MillKit, rng: RandomNumberGenerator) -> void:
	# the coffee table (x 5.2..5.64, z -2.76..-1.84, top 0.53)
	_put(5.34, -2.0, 0.53, func(p): SP.mug(k, p, 0.6, Color(0.55, 0.15, 0.1)))
	_put(5.5, -2.52, 0.53, func(p): SP.ashtray(k, p, rng))
	_put(5.3, -2.3, 0.53, func(p): SP.remote(k, p, 0.35))
	_put(5.5, -2.15, 0.53, func(p): SP.book(k, p, -0.3, Color(0.2, 0.25, 0.4)))
	_put(5.3, -2.62, 0.53, func(p): SP.glasses(k, p, 0.9))
	_put(5.45, -1.92, 0.53, func(p): SP.cigarettes(k, p, 1.1))
	# the sideboard against the back wall (x 4.76..6.09, z -4.4..-3.83, top 0.83)
	_put(4.95, -4.05, 0.83, func(p): SP.envelope(k, p, 0.2))
	_put(4.97, -4.02, 0.833, func(p): SP.envelope(k, p, -0.15, Color(0.95, 0.93, 0.88)), 0.02)
	_put(5.2, -4.0, 0.83, func(p): SP.bowl(k, p, Color(0.35, 0.45, 0.5), 0.07))
	_put(5.2, -4.0, 0.84, func(p): SP.keys(k, p, 0.5), 0.03)
	_put(5.85, -4.15, 0.83, func(p): SP.photo_frame(k, p, 0.15))
	_put(5.62, -4.1, 0.83, func(p): SP.candle(k, p, 0.07))
	_put(5.98, -3.98, 0.83, func(p): SP.pill_bottle(k, p))
	# by the television (tv table x 6.75..7.21, z -1.1..-0.54)
	_put(6.45, -0.75, 0.0, func(p): SP.vhs(k, p, 1.4, 4, rng))
	_put(6.4, -1.15, 0.0, func(p): SP.vhs(k, p, 0.6, 1, rng))
	# the floor: slippers by the sofa, a dropped newspaper, a mug, magazines
	_put(4.85, -3.05, 0.03, func(p): SP.pair(k, p, 1.7, Color(0.35, 0.22, 0.25), rng))
	_put(5.95, -1.45, 0.03, func(p): SP.newspaper(k, p, 0.4))
	_put(4.8, -1.55, 0.03, func(p): SP.mug(k, p, 2.0))
	_put(6.2, -2.95, 0.03, func(p): SP.papers(k, p, 0.8, rng, 3, Vector2(0.21, 0.28)))
	_put(3.2, -0.6, 0.0, func(p): SP.book_stack(k, p, 0.2, 3, rng))
	# the hearth (x 6.49..6.95, z -2.98..-1.62)
	_put(6.62, -2.7, 0.03, func(p): SP.candle(k, p, 0.05))
	_put(6.6, -1.85, 0.03, func(p): SP.newspaper(k, p, 1.6))


static func _kitchen(k: MillKit, rng: RandomNumberGenerator) -> void:
	# the table (x 3.81..5.03, z -6.42..-5.62, top 0.75): a meal left half eaten
	_put(4.05, -5.85, 0.75, func(p): SP.plate(k, p))
	_put(4.05, -5.83, 0.761, func(p): SP.cutlery(k, p, 0.25), 0.02)
	_put(4.75, -6.2, 0.75, func(p): SP.plate(k, p, Color(0.85, 0.88, 0.9)))
	_put(4.45, -5.82, 0.75, func(p): SP.bowl(k, p))
	_put(4.4, -6.25, 0.75, func(p): SP.cereal_box(k, p, 0.25))
	_put(4.85, -5.8, 0.75, func(p): SP.mug(k, p, -0.8, Color(0.2, 0.35, 0.3)))
	_put(3.95, -6.25, 0.75, func(p): SP.glass_tumbler(k, p, 0.4))
	_put(4.62, -5.95, 0.75, func(p): SP.tin(k, p, Color(0.9, 0.9, 0.88), 0.07))   # salt
	_put(4.68, -5.98, 0.75, func(p): SP.tin(k, p, Color(0.15, 0.15, 0.15), 0.07))   # pepper
	_put(4.25, -6.05, 0.75, func(p): SP.newspaper(k, p, 1.3))
	# the counter along the back wall (top 0.99; the sink is x 4.4..5.44)
	_put(3.5, -7.8, 0.99, func(p): SP.jar(k, p, Color(0.85, 0.8, 0.7)))
	_put(3.65, -7.82, 0.99, func(p): SP.jar(k, p, Color(0.45, 0.25, 0.12)))
	_put(3.8, -7.8, 0.99, func(p): SP.jar(k, p, Color(0.2, 0.15, 0.1)))
	_put(4.1, -7.7, 0.99, func(p): SP.bread(k, p, 0.2))
	_put(5.7, -7.72, 0.99, func(p): SP.plate(k, p))
	_put(5.7, -7.72, 1.0, func(p): SP.plate(k, p, Color(0.9, 0.88, 0.84)), 0.03)
	_put(5.7, -7.72, 1.01, func(p): SP.bowl(k, p), 0.04)
	_put(5.98, -7.7, 0.99, func(p): SP.mug(k, p, 0.4))
	_put(6.25, -7.85, 0.99, func(p): SP.bottle(k, p, Color(0.3, 0.2, 0.08), 0.3))
	_put(6.38, -7.82, 0.99, func(p): SP.bottle(k, p, Color(0.15, 0.3, 0.12), 0.26, Color(0.9, 0.4, 0.2)))
	_put(6.6, -7.75, 0.99, func(p): SP.tin(k, p, Color(0.75, 0.2, 0.12)))
	_put(6.7, -7.72, 0.99, func(p): SP.tin(k, p, Color(0.2, 0.4, 0.6)))
	_put(6.95, -7.5, 0.99, func(p): SP.tin(k, p, Color(0.8, 0.6, 0.15), 0.11, true, 0.8))
	_put(7.0, -7.05, 0.99, func(p): SP.cutlery(k, p, 1.2))
	_put(7.0, -5.62, 0.99, func(p): SP.bottle(k, p, Color(0.6, 0.5, 0.15), 0.25))
	# the stove (x 6.56..7.28, z -6.71..-5.95): a kettle and a pan on the hob
	_put(6.85, -6.15, 0.95, func(p): SP.kettle(k, p, PI), 0.2)
	_put(6.85, -6.5, 0.95, func(p): SP.pan(k, p, PI * 0.8), 0.2)
	# the sideboard by the door (x 4.44..5.46, z -5.17..-4.54, top 0.86)
	_put(4.75, -4.82, 0.86, func(p): SP.radio(k, p, PI))
	_put(5.2, -4.85, 0.86, func(p): SP.envelope(k, p, 0.4))
	_put(5.25, -4.75, 0.86, func(p): SP.keys(k, p, 1.0))
	# the floor: a dropped tin, a tea towel, broken glass by the fallen chair
	_put(5.9, -6.95, 0.0, func(p): SP.tin(k, p, Color(0.7, 0.15, 0.1), 0.11, true, 2.2))
	_put(3.2, -7.0, 0.0, func(p): SP.towel(k, p, 0.4, Color(0.7, 0.68, 0.55)))
	_put(5.6, -5.2, 0.0, func(p): SP.shards(k, p, rng, 14, 0.3))
	_put(3.0, -5.0, 0.0, func(p): SP.bucket(k, p, 0.5))
	_put(6.2, -5.1, 0.0, func(p): SP.cardboard_box(k, p, 0.3, Vector3(0.42, 0.3, 0.32), true))


static func _hall(k: MillKit, rng: RandomNumberGenerator) -> void:
	# by the front door: shoes kicked off
	_put(1.75, -0.55, 0.0, func(p): SP.pair(k, p, 0.3, Color(0.15, 0.1, 0.07), rng))
	_put(2.05, -0.95, 0.0, func(p): SP.pair(k, p, -0.4, Color(0.4, 0.3, 0.2), rng))
	_put(1.5, -1.25, 0.0, func(p): SP.shoe(k, p, 2.0, Color(0.55, 0.12, 0.1), true))
	# the hall table (x 1.99..2.37, z -3.14..-2.76, top 0.76)
	_put(2.15, -2.85, 0.76, func(p): SP.keys(k, p, 0.7))
	_put(2.2, -3.02, 0.76, func(p): SP.envelope(k, p, 1.5))
	# the hall floor: more post, a newspaper
	_put(1.3, -0.4, 0.0, func(p): SP.newspaper(k, p, 0.25))
	_put(1.6, -4.2, 0.0, func(p): SP.cardboard_box(k, p, 0.1, Vector3(0.35, 0.25, 0.3)))


static func _bedroom(k: MillKit, rng: RandomNumberGenerator) -> void:
	var y := F1
	# the left nightstand (x 3.64..4.2, z -4.37..-3.95, top 3.76)
	_put(3.75, -4.05, 3.76, func(p): SP.clock_alarm(k, p, 0.25))
	_put(4.1, -4.05, 3.76, func(p): SP.glass_tumbler(k, p, 0.6))
	_put(3.95, -4.25, 3.76, func(p): SP.pill_bottle(k, p))
	_put(4.05, -4.2, 3.76, func(p): SP.pills(k, p, rng, 4))
	# the right nightstand (x 5.93..6.43, z -4.37..-3.86, top 3.68)
	_put(6.2, -4.0, 3.68, func(p): SP.book_stack(k, p, 0.3, 2, rng))
	_put(6.05, -3.95, 3.68, func(p): SP.glasses(k, p, -0.5), 0.12)
	_put(6.33, -4.2, 3.68, func(p): SP.candle(k, p, 0.04))
	# the chest of drawers (x 6.64..7.3, z -1.37..-0.23, top 3.98)
	_put(6.95, -1.15, 3.98, func(p): SP.block(k, "sp_wood", p, 0.2, Vector3(0.16, 0.07, 0.11), Color(0.35, 0.2, 0.12)))
	_put(6.85, -0.85, 3.98, func(p): SP.bottle(k, p, Color(0.85, 0.75, 0.6), 0.12, Color(0.9, 0.85, 0.7)))
	_put(6.95, -0.75, 3.98, func(p): SP.bottle(k, p, Color(0.7, 0.55, 0.75), 0.1))
	_put(6.9, -0.5, 3.98, func(p): SP.photo_frame(k, p, -PI / 2))
	_put(7.05, -0.35, 3.98, func(p): SP.block(k, "sp_plastic", p, 0.7, Vector3(0.05, 0.03, 0.2), Color(0.12, 0.1, 0.08)))   # a hairbrush
	# the floor: clothes dropped, shoes, a suitcase's worth of mess
	_put(3.75, -1.0, y, func(p): SP.clothes(k, p, 0.3, Color(0.25, 0.3, 0.45), rng, 0.45))
	_put(5.1, -1.6, y, func(p): SP.clothes(k, p, 1.2, Color(0.6, 0.55, 0.45), rng, 0.35))
	_put(6.25, -2.0, y, func(p): SP.pair(k, p, 2.6, Color(0.1, 0.1, 0.1), rng))
	_put(3.6, -2.9, y + 0.03, func(p): SP.clothes(k, p, 2.0, Color(0.55, 0.2, 0.2), rng, 0.3))
	_put(5.95, -0.5, y, func(p): SP.book(k, p, 0.9, Color(0.45, 0.12, 0.1)))
	_put(4.6, -0.4, y, func(p): SP.glass_tumbler(k, p))


static func _bathroom(k: MillKit, rng: RandomNumberGenerator) -> void:
	var y := F1
	# the basin (x 5.56..6.14, z -5.0..-4.55): its back ledge
	_put(5.66, -4.63, 3.92, func(p): SP.glass_tumbler(k, p), 0.14)
	_put(6.04, -4.63, 3.92, func(p): SP.block(k, "sp_wax", p, 0.2, Vector3(0.08, 0.025, 0.055), Color(0.85, 0.8, 0.6)), 0.14)
	# the bath's far end (x 5.6..7.3, z -8..-7.24, rim 3.61)
	_put(7.18, -7.4, 3.61, func(p): SP.bottle(k, p, Color(0.2, 0.45, 0.6), 0.2, Color(0.95, 0.95, 0.95)), 0.1)
	_put(7.18, -7.55, 3.61, func(p): SP.bottle(k, p, Color(0.8, 0.6, 0.3), 0.18), 0.1)
	# the shelves by the toilet (x 3.52..4.14, z -6.5..-6.25), on top
	_put(3.65, -6.38, 4.22, func(p): SP.medicine_bottles(k, p, 0.0, rng, 3), 0.1)
	_put(4.0, -6.38, 4.22, func(p): SP.roll(k, p), 0.1)
	# the floor: a towel dropped, a toilet roll, a bottle knocked over
	_put(4.9, -6.0, y, func(p): SP.towel(k, p, 0.7, Color(0.55, 0.62, 0.7)))
	_put(4.45, -7.75, y, func(p): SP.roll(k, p))
	_put(5.2, -5.4, y, func(p): SP.pills(k, p, rng, 6))
	_put(5.0, -7.0, y, func(p): SP.clothes(k, p, 0.4, Color(0.85, 0.85, 0.82), rng, 0.3))


static func _upstairs(k: MillKit, rng: RandomNumberGenerator) -> void:
	var y := F1
	# the landing: books stacked by the bookcase, a box of papers
	_put(1.8, -0.75, y, func(p): SP.book_stack(k, p, 0.1, 4, rng))
	_put(1.85, -1.1, y, func(p): SP.book_stack(k, p, 1.2, 2, rng))
	_put(1.5, -7.2, y, func(p): SP.papers(k, p, 0.3, rng, 4))
	# the utility room (x 2.54..4.2, z -6.1..-4.54): bucket and mop, tools
	_put(3.5, -4.85, y, func(p): SP.bucket(k, p, 0.3, Color(0.35, 0.45, 0.55)))
	_put(3.4, -5.3, y, func(p):
		SP.mop(k, p, p + Vector3(-0.75, 1.2, 0.0)))
	_put(3.55, -5.7, y, func(p): SP.toolbox(k, p, 0.4))
	_put(3.2, -5.05, y, func(p): SP.rag(k, p, 0.0, rng))
	_put(3.0, -4.75, y, func(p): SP.hammer(k, p, 0.9))
