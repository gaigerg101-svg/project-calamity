class_name ForestChunk
extends Node2D
## Run 28 W: one screen of the Ichor Forest (rooms/forest/chunks/s<N>.tscn), placed at its x0 by AreaStream. Its solids are built from its
## exports at _ready (cheap: no textures are made here, the spike's rule); while `greybox` is on it also draws grey-teal plates where the art
## will go (the walk line, the platforms, the shaft from the canopy gap), so the space plays before it is painted.
## Local coordinates: x 0..width, the walk line at floor_y.

const PLATE_BACK: Color = Color("0c1823")  ## hollow_1: the air behind everything (greybox)
const PLATE_TRUNK: Color = Color("12242f")
const PLATE_GROUND: Color = Color("070e15")
const PLATE_LEDGE: Color = Color("193340")
const PLATE_SHAFT: Color = Color("21434d")  ## a drawn shaft, one flat tone (greybox; the art has 2-3 steps)

@export var width: float = 640.0
@export var floor_y: float = 320.0
@export var bottom: float = 400.0
@export var top: float = 0.0  ## a screen that goes up has a negative top
@export var gaps: Array[Vector2] = []  ## floor gaps, local [x0, x1]
@export var platforms: Array[Rect2] = []  ## one-way ledges (8 px thick)
@export var walls: Array[Rect2] = []  ## solid blocks (a root wall, a step)
@export var shafts: Array[Vector4] = []  ## greybox shafts: (top x, top width, foot x, foot width), canopy to the walk line
@export var trunks: Array[Vector2] = []  ## greybox trunk plates: (x, width) from the top to the walk line
@export var greybox: bool = true
@export var enemies: Array[Dictionary] = []  ## [{scene, x, y}]: F's enemies, spawned when the chunk comes in (W places them)
@export var r30_set: bool = false  ## Run 30 F (F2 WORLD > R30 FOREST LEVEL): this screen has a level layout: the three below replace / add
@export var r30_gaps: Array[Vector2] = []  ## replaces gaps
@export var r30_platforms: Array[Rect2] = []  ## added to platforms
@export var r30_enemies: Array[Dictionary] = []  ## replaces enemies
@export var r31_platforms: Array[Rect2] = []  ## Run 31 F (F2 WORLD > R31 CLIMB TREE): the drawn tree's shelves (replace platforms when set)
@export var r31_walls: Array[Rect2] = []  ## Run 31 F: the gate trunk's solid at its drawn top (replace walls when set)
@export var r30_platforms_replace: bool = false  ## r30_platforms replace platforms (the climb's drawn tree: its shelves, not Run 29's slabs)

var block_rects: Array[Rect2] = []
var platform_rects: Array[Rect2] = []


func _ready() -> void:
	if F2Tunables.get_b(ShowcaseRoute.PROPS_ROW, true):
		_r29_art()
	if not greybox and not ForestRoom.art_on():  # F2 WORLD > R28 FOREST ART OFF: the painted slices hide, the plates show
		greybox = true
		for c: Node in get_children():
			if c is Sprite2D:
				(c as Sprite2D).visible = false
	if r30_set and ForestLevel.on():
		gaps = r30_gaps
		platforms = r30_platforms if r30_platforms_replace else platforms + r30_platforms
		enemies = r30_enemies
		if ForestLevel.tree_on() and F2Tunables.get_b(ShowcaseRoute.PROPS_ROW, true):  # the Run 31 picture shows only with the props row (_r31_art)
			if not r31_platforms.is_empty():
				platforms = r31_platforms
			if not r31_walls.is_empty():
				walls = r31_walls
	if greybox:
		_plates()
	var x0: float = 0.0
	var depth: float = bottom - floor_y
	for g: Vector2 in gaps:
		if g.x > x0:
			_block(Rect2(x0, floor_y, g.x - x0, depth), false)
		x0 = g.y
	if x0 < width:
		_block(Rect2(x0, floor_y, width - x0, depth), false)
	for w: Rect2 in walls:
		_block(w, false)
	for p: Rect2 in platforms:
		platform_rects.append(p)
		_block(Rect2(p.position, Vector2(p.size.x, 8.0)), true)
	_spawn_enemies()


## F's enemies (game/enemies/forest/<name>.tscn) at their spots, from the scenes ForestRoom loaded at the start (a chunk never loads one).
## One put down stays down while the Forest lasts (ForestRoom.killed), so a chunk coming back in does not refill.
static var spawn_on: bool = true  ## the probe: --noenemies measures the space alone


func _spawn_enemies() -> void:
	if not spawn_on:
		return
	for k: int in enemies.size():
		var e: Dictionary = enemies[k]
		var path: String = String(e.get("scene", ""))
		var key: String = "%s:%d" % [name, k]
		if ForestRoom.killed.has(key):
			continue
		var ps: PackedScene = ForestRoom.enemy_cache.get(path, null) as PackedScene
		if ps == null:
			continue
		var n: Node2D = ps.instantiate() as Node2D
		if n == null:
			continue
		n.position = Vector2(float(e.get("x", 0.0)), float(e.get("y", floor_y)))
		n.set_meta(&"forest_key", key)
		if n is IchorEnemy and e.has("wake_px"):  # Run 32 L: it stands until he is near (seen before it acts); absent = today
			(n as IchorEnemy).wake_px = float(e["wake_px"])
		add_child(n)


func _plates() -> void:
	# no back plate: the air and the far layers (the Greatwood) are the Forest room's own resident strips, behind every chunk
	for t: Vector2 in trunks:
		_poly(PackedVector2Array([Vector2(t.x, top), Vector2(t.x + t.y, top), Vector2(t.x + t.y, floor_y), Vector2(t.x, floor_y)]), PLATE_TRUNK, -55)
	for s: Vector4 in shafts:
		_poly(PackedVector2Array([Vector2(s.x, top), Vector2(s.x + s.y, top), Vector2(s.z + s.w, floor_y), Vector2(s.z, floor_y)]), PLATE_SHAFT, -50)
	var x0: float = 0.0
	for g: Vector2 in gaps:
		if g.x > x0:
			_poly(_rect_pts(Rect2(x0, floor_y, g.x - x0, bottom - floor_y)), PLATE_GROUND, -40)
		x0 = g.y
	if x0 < width:
		_poly(_rect_pts(Rect2(x0, floor_y, width - x0, bottom - floor_y)), PLATE_GROUND, -40)
	for w: Rect2 in walls:
		_poly(_rect_pts(w), PLATE_GROUND, -40)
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


## Run 29 W (F2 WORLD > R29 FOREST PROPS): the play art's recoloured twin (<name>_r29.png: props to the painting's light, root ledges),
## when one exists. Read once here, at the chunk's setup.
func _r29_art() -> void:
	for c: Node in get_children():
		var sp: Sprite2D = c as Sprite2D
		if sp == null or sp.texture == null or sp.name != &"Play":
			continue
		var p: String = sp.texture.resource_path
		var alt: String = p.get_basename() + "_r29.png"
		var clean: String = p.get_basename().trim_suffix("_r29") + "_r30.png"  # Run 30 F (F2 WORLD > R30 FOREST CLEAN): the props out, graded
		if p.get_basename().ends_with("_r29") and F2Tunables.get_b(ShowcaseRoute.CLEAN_ROW, true) and ResourceLoader.exists(clean):
			sp.texture = load(clean) as Texture2D  # a chunk already on its Run 29 twin (the climb out's j0): its Run 30 one
			continue
		if F2Tunables.get_b(ShowcaseRoute.CLEAN_ROW, true) and ResourceLoader.exists(clean):
			alt = clean
		if p != "" and not p.get_basename().ends_with("_r29") and ResourceLoader.exists(alt):
			sp.texture = load(alt) as Texture2D
	_r31_art()
	_r42_art()


## Run 42 A (T1, F2 WORLD > R42 ARRIVALS): the climb out's road (join29_road, its Run 30 twin) takes its first snow (join42_road.png) when the Snow is in the route. Read once, at the chunk's setup.
func _r42_art() -> void:
	if not (WastelandRoom.t1_on() and SnowPass.on()):
		return
	for c: Node in get_children():
		var sp: Sprite2D = c as Sprite2D
		if sp == null or sp.texture == null or sp.name != &"Play":
			continue
		if sp.texture.resource_path.contains("join29_road") and not sp.texture.resource_path.contains("emit") and ResourceLoader.exists("res://art/arenas/forest/join42_road.png"):
			var t43: String = "res://art/arenas/forest/join43_road.png"  # Run 43 A: the redone climb-out's road (drifts, lamp heaps, snow-laden roots)
			sp.texture = load(t43 if ResourceLoader.exists(t43) else "res://art/arenas/forest/join42_road.png") as Texture2D


## Run 31 F (F2 WORLD > R31 CLIMB TREE): a screen with a Run 31 picture (<name>_r31.png: s3's climbing tree + gate trunk, also j0's) uses it.
func _r31_art() -> void:
	if not ForestLevel.tree_on():
		return
	for c: Node in get_children():
		var sp: Sprite2D = c as Sprite2D
		if sp == null or sp.texture == null or sp.name != &"Play":
			continue
		var r31: String = sp.texture.resource_path.get_basename().trim_suffix("_r29").trim_suffix("_r30") + "_r31.png"
		if ResourceLoader.exists(r31):
			sp.texture = load(r31) as Texture2D
