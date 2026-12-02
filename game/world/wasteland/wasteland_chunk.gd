class_name WastelandChunk
extends Node2D
## Run 31 W: one screen of the Wasteland (rooms/wasteland/chunks/c<N>.tscn), placed at its x0 by AreaStream. Solids are built from the
## exports at _ready (no textures made here); with `greybox` (or F2 R31 WASTELAND ART OFF) it draws dust-grey plates where the art goes.
## Local coordinates: x 0..width, the walk line at floor_y. The painted play art is a child Sprite2D named "Play" (z -10).

const PLATE_GROUND: Color = Color("1d1b29")  ## gate 1
const PLATE_LEDGE: Color = Color("4b4357")  ## gate 4
const PLATE_PROP: Color = Color("292636")  ## gate 2
const PLATE_VENT: Color = Color("5f5465")

@export var width: float = 640.0
@export var floor_y: float = 320.0
@export var bottom: float = 420.0
@export var gaps: Array[Vector2] = []  ## floor gaps, local [x0, x1]
@export var platforms: Array[Rect2] = []  ## one-way ledges (8 px thick at the rect's top)
@export var walls: Array[Rect2] = []  ## solid blocks (sandbags, a lorry, a trench floor, the pipe's footing)
@export var slopes: Array[Vector4] = []  ## talus ramps at a bank's foot: (foot x far, foot y, face x, top y): a walkable triangle
@export var vents: Array[Rect2] = []  ## hot-vent columns (HotVent areas): rect = the column, its foot on the ditch floor
@export var enemies: Array[Dictionary] = []  ## [{scene, x, y?}]
@export var ground: Array[PackedVector2Array] = []  ## Run 41 B: closed solid polygons (the walk line is each polygon's top edge); non-empty = the polygon layout (no flat floor, no gaps)
@export var items: Array[Dictionary] = []  ## Run 41 B: [{k: vent|ring|lantern|spawn, x, y, ...}] (WastelandItems)
@export var greybox: bool = true

var block_rects: Array[Rect2] = []
var vent_nodes: Array[HotVent] = []
var parts: Array[Node2D] = []  ## the item nodes built here (tests)


func _ready() -> void:
	if not greybox and not WastelandRoom.art_on():
		greybox = true
		for c: Node in get_children():
			if c is Sprite2D:
				(c as Sprite2D).visible = false
	if WastelandRoom.assets_on() and not greybox:  # Run 42 A (F2 WORLD > R42 NEW ASSETS): the walk band's new twin picture (art/arenas/wasteland/r42/play_NN.png) when there is one
		var pl: Node = get_node_or_null("Play")
		if pl is Sprite2D and (pl as Sprite2D).texture != null:
			var alt: String = (pl as Sprite2D).texture.resource_path.replace("/r41/", "/r42/")
			if alt != (pl as Sprite2D).texture.resource_path and ResourceLoader.exists(alt):
				(pl as Sprite2D).texture = load(alt) as Texture2D
			WlGroundLook.swap(pl as Sprite2D)  # Run 44 A hook (F2 WORLD > R44 WL GROUND): the drawn-material ground twin
			var rp: String = (pl as Sprite2D).texture.resource_path  # Run 43 A: after a KILL the trench pictures show the pipe's seams dark (a chunk streamed in after the fight)
			if EyeArena.result_memory == &"killed" and rp.contains("/eye42/play_") and not rp.ends_with("_dead.png") and ResourceLoader.exists(rp.replace(".png", "_dead.png")):
				(pl as Sprite2D).texture = load(rp.replace(".png", "_dead.png")) as Texture2D
	var poly_mode: bool = not ground.is_empty() or not items.is_empty()
	if greybox and not poly_mode:
		_plates()
	var x0: float = 0.0
	var depth: float = bottom - floor_y
	if poly_mode:
		for poly: PackedVector2Array in ground:
			_solid_poly(poly)
			if greybox:
				_poly(poly, PLATE_GROUND, -40)
		x0 = width
	for g: Vector2 in gaps:
		if g.x > x0:
			_block(Rect2(x0, floor_y, g.x - x0, depth), false)
		x0 = g.y
	if x0 < width:
		_block(Rect2(x0, floor_y, width - x0, depth), false)
	for w: Rect2 in walls:
		_block(w, false)
	for p: Rect2 in platforms:
		_block(Rect2(p.position, Vector2(p.size.x, 8.0)), true)
	for t: Vector4 in slopes:
		_slope(t)
	for v: Rect2 in vents:
		var hv: HotVent = HotVent.new()
		hv.name = "Vent%d" % vent_nodes.size()
		hv.column = Rect2(Vector2.ZERO, v.size)
		hv.position = v.position
		hv.greybox = greybox
		add_child(hv)
		vent_nodes.append(hv)
	_spawn_enemies()
	var room: WastelandRoom = _room()
	for it: Dictionary in items:
		var n: Node2D = WastelandItems.make(it, self, room)
		if n != null:
			parts.append(n)


func _room() -> WastelandRoom:
	var p: Node = get_parent()
	while p != null and not (p is WastelandRoom):
		p = p.get_parent()
	return p as WastelandRoom


## A closed polygon as a solid (Run 38's SnowChunk method: the walk line is the polygon's top edge, the picture is painted from the same polygon).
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


static var spawn_on: bool = true  ## the probe: --noenemies


func _spawn_enemies() -> void:
	if not spawn_on:
		return
	for k: int in enemies.size():
		var e: Dictionary = enemies[k]
		var path: String = String(e.get("scene", ""))
		var key: String = "%s:%d" % [name, k]
		if WastelandRoom.killed.has(key):
			continue
		var ps: PackedScene = WastelandRoom.enemy_cache.get(path, null) as PackedScene
		if ps == null and ResourceLoader.exists(path):
			ps = load(path) as PackedScene
		if ps == null:
			continue
		var n: Node2D = ps.instantiate() as Node2D
		if n == null:
			continue
		n.position = Vector2(float(e.get("x", 0.0)), float(e.get("y", floor_y)))
		n.set_meta(&"wl_key", key)
		add_child(n)


func _plates() -> void:
	var x0: float = 0.0
	for g: Vector2 in gaps:
		if g.x > x0:
			_poly(_rect_pts(Rect2(x0, floor_y, g.x - x0, bottom - floor_y)), PLATE_GROUND, -40)
		x0 = g.y
	if x0 < width:
		_poly(_rect_pts(Rect2(x0, floor_y, width - x0, bottom - floor_y)), PLATE_GROUND, -40)
	for w: Rect2 in walls:
		_poly(_rect_pts(w), PLATE_PROP, -40)
	for p: Rect2 in platforms:
		_poly(_rect_pts(Rect2(p.position, Vector2(p.size.x, 8.0))), PLATE_LEDGE, -40)


func _rect_pts(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


func _poly(pts: PackedVector2Array, c: Color, z: int) -> Polygon2D:
	var p: Polygon2D = Polygon2D.new()
	p.polygon = pts
	p.color = c
	p.z_index = z
	add_child(p)
	return p


func _block(r: Rect2, oneway: bool) -> void:
	block_rects.append(r)
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = Actor.L_ONEWAY if oneway else Actor.L_WORLD
	if oneway:
		body.add_to_group(&"oneway")
	var cs: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.one_way_collision = oneway
	cs.position = r.position + r.size * 0.5
	body.add_child(cs)
	add_child(body)


## A talus: the triangle (x0, foot) - (face, foot) - (face, top), solid and walkable (a slope, never a stair of boxes).
func _slope(t: Vector4) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = Actor.L_WORLD
	var cp: CollisionPolygon2D = CollisionPolygon2D.new()
	cp.polygon = PackedVector2Array([Vector2(t.x, t.y), Vector2(t.z, t.y), Vector2(t.z, t.w)])
	body.add_child(cp)
	add_child(body)
	if greybox:
		_poly(cp.polygon, PLATE_PROP, -40)
