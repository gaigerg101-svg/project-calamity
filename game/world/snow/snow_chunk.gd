class_name SnowChunk
extends Node2D
## Run 37 W: one 640 px screen (or one tall piece) of the Snow, placed at its (x0, y0) by AreaStream. Solids are built at _ready from the exports
## (no textures made here). Local coordinates: x 0..width. `ground` = closed polygons (the walk line is each polygon's top edge: slopes and
## steps are polygon edges), `walls` = solid rects, `ice_walls` = solid rects the hero slides faster on (group snow_ice, SnowIce), `platforms` =
## one-way ledges (8 px), `items` = [{k, x, y, ...}] the things that need a node (ring, lantern, pole, shrine, slot, spawn, crumble, icicle, thin_ice).
## With `greybox` (F2 R37 SNOW BLOCKOUT ON, or no painted play picture) it draws palette plates where the art goes.

const PLATE_GROUND: Color = Color("1c2742")  ## the palette's belltower blues (docs/goal28/WORLD_PLAN.md section 5): never white, lit snow luma <= 150
const PLATE_LIP: Color = Color("5b6a96")
const PLATE_ICE: Color = Color("2c545b")
const PLATE_LEDGE: Color = Color("3b4a72")

@export var width: float = 640.0
@export var bottom: float = 720.0  ## local y of the solids' underside
@export var ground: Array[PackedVector2Array] = []
@export var walls: Array[Rect2] = []
@export var platforms: Array[Rect2] = []
@export var ice_walls: Array[Rect2] = []
@export var items: Array[Dictionary] = []
@export var greybox: bool = true

var block_rects: Array[Rect2] = []
var parts: Array[Node2D] = []  ## the item nodes built here (tests)


func _ready() -> void:
	var room: SnowRoom = _room()
	var plates: bool = greybox and (room == null or room.needs_plates())
	for poly: PackedVector2Array in ground:
		_solid_poly(poly)
		if plates:
			_plate_ground(poly)
	for w: Rect2 in walls:
		_block(w, false, false)
		if plates:
			_poly(_rect_pts(w), PLATE_GROUND, -40)
	for w: Rect2 in ice_walls:
		_block(w, false, true)
		if plates:
			_poly(_rect_pts(w), PLATE_ICE, -40)
	for p: Rect2 in platforms:
		_block(Rect2(p.position, Vector2(p.size.x, 8.0)), true, false)
		if plates:
			_poly(_rect_pts(Rect2(p.position, Vector2(p.size.x, 8.0))), PLATE_LEDGE, -40)
	PlankPosts.attach(self, platforms)  # Run 45 W (F2 WORLD > R45 PERCHES): a drawn wall bracket / post / chains under each plank the painted picture leaves hanging on nothing
	for it: Dictionary in items + SnowEnemies.added(self, room, width):  # Run 40 E hook (lead 18:12): + the overlay's new spawns in this chunk (none = items exactly)
		var n: Node2D = SnowItems.make(it, self, room)
		if n != null:
			parts.append(n)
	# R53 begin
	for it2: Dictionary in R53Flow.added(self, room, width):  # Run 53 lane F: data/flow_r53/snow/<id>.json "add" (FLOW_AUDIT), only where R53 FLOW acts
		var n2: Node2D = SnowItems.make(it2, self, room)
		if n2 != null:
			parts.append(n2)
	# R53 end


func _room() -> SnowRoom:
	var p: Node = get_parent()
	while p != null and not (p is SnowRoom):
		p = p.get_parent()
	return p as SnowRoom


func _rect_pts(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


func _poly(pts: PackedVector2Array, c: Color, z: int) -> Polygon2D:
	var p: Polygon2D = Polygon2D.new()
	p.polygon = pts
	p.color = c
	p.z_index = z
	add_child(p)
	return p


## The plate: the polygon in the ground colour, its top edge (the walk line) a lighter 2 px lip.
func _plate_ground(poly: PackedVector2Array) -> void:
	_poly(poly, PLATE_GROUND, -40)
	var n: int = poly.size()
	for i: int in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		if absf(b.x - a.x) < 1.0:
			continue  # a step's face
		if a.y >= bottom - 1.0 and b.y >= bottom - 1.0:
			continue  # the underside
		var ln: Line2D = Line2D.new()
		ln.width = 2.0
		ln.default_color = PLATE_LIP
		ln.points = PackedVector2Array([a, b])
		ln.z_index = -39
		add_child(ln)


func _solid_poly(poly: PackedVector2Array) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = Actor.L_WORLD
	var cp: CollisionPolygon2D = CollisionPolygon2D.new()
	cp.polygon = poly
	body.add_child(cp)
	add_child(body)
	var lo: Vector2 = poly[0]
	var hi: Vector2 = poly[0]
	for v: Vector2 in poly:
		lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.y))
		hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.y))
	block_rects.append(Rect2(lo, hi - lo))


func _block(r: Rect2, oneway: bool, ice: bool) -> void:
	block_rects.append(r)
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = Actor.L_ONEWAY if oneway else Actor.L_WORLD
	if oneway:
		body.add_to_group(&"oneway")
	if ice:
		body.add_to_group(&"snow_ice")
	var cs: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.one_way_collision = oneway
	cs.position = r.position + r.size * 0.5
	body.add_child(cs)
	add_child(body)
