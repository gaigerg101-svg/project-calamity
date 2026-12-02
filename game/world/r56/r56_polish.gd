class_name R56Polish
extends RefCounted
## Run 56 lane P. GG live, 29 Nov 15:47: "alot of assets, foreground elements, backgrounds elements, titles ect need to be imporved moved changes,
## polsihe din alot of areas". A room's props, foreground and background elements and tiles MOVED, CHANGED or IMPROVED, read from
## data/world_r56/polish/<area>/<id>.json (no file = Run 55 for that room; delete the file = the room is cut). R56Places.apply_room calls
## apply(room, area, id) at the end of R53Overlay.apply (area: "snow" | "wasteland" | "forest" | "deep"), ONLY while R56Scope.assets() acts
## (F2 WORLD > R56 ASSET POLISH). Rows OFF = this file is never called: v3-r55-final exactly.
##
## The file: {"_about": "...", "pieces": [ONE object per line]}. A piece:
##   {"op": "hide" | "move" | "swap" | "flip" | "tint", <selector>, ...}   acts on drawn nodes already in the room AND on every streamed screen
##        (AreaStream.chunk_in) as it comes in, so a prop inside a screen's chunk is reached the moment that screen exists.
##     selector: "name": a node name (String.match glob, e.g. "trail_far_*") and/or "tex": a substring of the node's texture path,
##               and/or "x", "y" (+ "r", default 4): a WORLD point inside the node's drawn rect (grown by r). At least one of name / tex.
##               "all": true acts on every match; else on the first match only (per subtree: the room once, each streamed screen once).
##     "move": "dx", "dy" (whole px).   "swap": "path" (a texture; the node keeps its place) + optional "dx", "dy".
##     "flip": flip_h toggled (a repeat broken without a new drawing).   "tint": "color" "#rrggbb" (modulate RGB, alpha stays 1).
##     "late": true: the piece acts after the room's own deferred picture swaps (the road's R29ArtSwap / R30BridgeSwap), three frames' calls later.
##   {"op": "add", "id": "...", "path": "<png>", "x": .., "y": .., "z": .., ["scroll": f], ["flip": true]}
##        a drawn piece: no "scroll" = a world sprite at (x, y) top-left (scroll 1: the play layer's depth, z < 0 = behind the actors);
##        "scroll" = a band piece in a band holder of its own for that factor (room._far_layer), (x, y) in that band's space.
## Every position is a whole pixel. Nothing here collides: a piece that LOOKS walkable must sit where the room's collision already is.

const DATA_KEY: String = "world_r56/polish"
const PREFIX: String = "R56P_"
const NODE_OPS: Array[String] = ["hide", "move", "swap", "flip", "tint"]

static var log: Array[String] = []  ## tests and probes: "<op>:<what>:<area>/<id>" per thing done
static var applied: Dictionary = {}  ## room instance id -> true
static var textures: Dictionary = {}  ## path -> Texture2D: every swap / add picture of the current room, loaded once at apply (the room's first frame), never at a screen's chunk-in


static func read(area: String, id: String) -> Dictionary:
	return R53Overlay.read(DATA_KEY, area, id)


static func apply(room: Node2D, area: String, id: String) -> void:
	if room == null:
		return
	var pieces: Array = read(area, id).get("pieces", []) as Array
	if pieces.is_empty() or applied.has(room.get_instance_id()):
		return
	if applied.size() > 32:
		applied.clear()
	applied[room.get_instance_id()] = true  # once per room instance: a second call never moves or adds twice
	textures.clear()
	var node_ops: Array[Dictionary] = []
	for pv: Variant in pieces:
		if not (pv is Dictionary):
			continue
		var p: Dictionary = pv as Dictionary
		var op: String = String(p.get("op", ""))
		if op == "add":
			_add(room, p, area, id)
		elif NODE_OPS.has(op):
			node_ops.append(p)
			if op == "swap":
				_tex(String(p.get("path", "")))
	if node_ops.is_empty():
		return
	var done: Dictionary = {}  ## "<piece>|<node instance id>" -> true: a piece acts once on one node (a re-check never moves it twice)
	var late: Array[Dictionary] = []
	var now: Array[Dictionary] = []
	for p: Dictionary in node_ops:
		if bool(p.get("late", false)):
			late.append(p)
		else:
			now.append(p)
	run(room, now, done, area, id)
	if not late.is_empty():
		Callable(R56Polish, &"_late").call_deferred(room, late, done, area, id)
	var st: Variant = room.get("stream")
	if st is AreaStream:
		(st as AreaStream).chunk_in.connect(func(_i: int, n: Node2D) -> void:
			if is_instance_valid(n):
				Callable(R56Polish, &"run").call_deferred(n, node_ops, done, area, id))  # deferred: the screen's own picture and items are in by then


## Every node op over one subtree (the room at apply, a streamed screen at its chunk_in).
static func run(root: Node, ops: Array[Dictionary], done: Dictionary, area: String, id: String) -> void:
	if root == null or not is_instance_valid(root):
		return
	var drawn: Array[Node2D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		if (n is Sprite2D or n is AnimatedSprite2D or n is Polygon2D) and not String(n.name).begins_with(PREFIX):
			drawn.append(n as Node2D)
	for k: int in ops.size():
		var p: Dictionary = ops[k]
		var every: bool = bool(p.get("all", false))
		for n: Node2D in drawn:
			var key: String = "%d|%d" % [p.hash(), n.get_instance_id()]  # by the piece's content: the same piece in the now / late / streamed lists is one piece
			if done.has(key) or not matches(n, p):
				continue
			done[key] = true
			_act(n, p)
			log.append("%s:%s:%s/%s" % [String(p.get("op", "")), String(p.get("name", p.get("tex", ""))), area, id])
			if not every:
				break


## "late": true pieces run after the room's own deferred picture swaps (R29ArtSwap, R30BridgeSwap: deferred once and twice).
static func _late(room: Node, ops: Array[Dictionary], done: Dictionary, area: String, id: String) -> void:
	if is_instance_valid(room):
		Callable(R56Polish, &"_late2").call_deferred(room, ops, done, area, id)


static func _late2(room: Node, ops: Array[Dictionary], done: Dictionary, area: String, id: String) -> void:
	if is_instance_valid(room):
		Callable(R56Polish, &"run").call_deferred(room, ops, done, area, id)


## True when a drawn node fits a piece's selector (tests call it).
static func matches(n: Node2D, p: Dictionary) -> bool:
	var nm: String = String(p.get("name", ""))
	var tx: String = String(p.get("tex", ""))
	if nm == "" and tx == "":
		return false
	if nm != "" and not String(n.name).match(nm):
		return false
	if tx != "" and _tex_path(n).find(tx) < 0:
		return false
	if p.has("x") and p.has("y"):
		var r: Rect2 = world_rect(n)
		if r.size == Vector2.ZERO:
			return false
		if not r.grow(float(p.get("r", 4.0))).has_point(Vector2(float(p["x"]), float(p["y"]))):
			return false
	return true


static func _tex_path(n: Node2D) -> String:
	if n is Sprite2D and (n as Sprite2D).texture != null:
		return (n as Sprite2D).texture.resource_path
	if n is AnimatedSprite2D and (n as AnimatedSprite2D).sprite_frames != null:
		return (n as AnimatedSprite2D).sprite_frames.resource_path
	return ""


## A drawn node's rect in world px (its global transform; a band's holder moves with the camera, so bands are matched by name).
static func world_rect(n: Node2D) -> Rect2:
	var lr: Rect2 = Rect2()
	if n is Sprite2D:
		lr = (n as Sprite2D).get_rect()
	elif n is Polygon2D:
		var pg: PackedVector2Array = (n as Polygon2D).polygon
		if pg.is_empty():
			return Rect2()
		lr = Rect2(pg[0], Vector2.ZERO)
		for v: Vector2 in pg:
			lr = lr.expand(v)
	elif n is AnimatedSprite2D:
		var sf: SpriteFrames = (n as AnimatedSprite2D).sprite_frames
		var an: StringName = (n as AnimatedSprite2D).animation
		if sf == null or not sf.has_animation(an) or sf.get_frame_count(an) == 0:
			return Rect2()
		var t: Texture2D = sf.get_frame_texture(an, 0)
		var sz: Vector2 = t.get_size() if t != null else Vector2.ZERO
		lr = Rect2(-sz * 0.5 if (n as AnimatedSprite2D).centered else Vector2.ZERO, sz)
	else:
		return Rect2()
	return n.global_transform * lr


static func _act(n: Node2D, p: Dictionary) -> void:
	match String(p.get("op", "")):
		"hide":
			n.visible = false
		"move":
			n.position += Vector2(roundf(float(p.get("dx", 0.0))), roundf(float(p.get("dy", 0.0))))
		"swap":
			var t: Texture2D = _tex(String(p.get("path", "")))
			if n is Sprite2D and t != null:
				(n as Sprite2D).texture = t
				n.position += Vector2(roundf(float(p.get("dx", 0.0))), roundf(float(p.get("dy", 0.0))))
		"flip":
			if n is Sprite2D:
				(n as Sprite2D).flip_h = not (n as Sprite2D).flip_h
			elif n is AnimatedSprite2D:
				(n as AnimatedSprite2D).flip_h = not (n as AnimatedSprite2D).flip_h
		"tint":
			var c: Color = Color.from_string(String(p.get("color", "#ffffff")), Color.WHITE)
			c.a = 1.0
			n.modulate = c


static func _add(room: Node2D, p: Dictionary, area: String, id: String) -> void:
	var t: Texture2D = _tex(String(p.get("path", "")))
	if t == null:
		return
	var sp: Sprite2D = Sprite2D.new()
	sp.name = PREFIX + String(p.get("id", "piece"))
	sp.texture = t
	sp.centered = false
	sp.flip_h = bool(p.get("flip", false))
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.position = Vector2(roundf(float(p.get("x", 0.0))), roundf(float(p.get("y", 0.0))))
	if p.has("scroll") and room.has_method(&"_far_layer"):
		var holder: Node2D = room.call(&"_far_layer", float(p["scroll"]), int(p.get("z", -80))) as Node2D
		holder.name = "R56PBand_%s" % String(p.get("id", "band"))
		holder.add_child(sp)
	else:
		sp.z_index = int(p.get("z", -30))
		room.add_child(sp)
	log.append("add:%s:%s/%s" % [String(p.get("id", "")), area, id])


static func _tex(path: String) -> Texture2D:
	if textures.has(path):
		return textures[path] as Texture2D
	if path == "" or not ResourceLoader.exists(path):
		return null
	var t: Texture2D = load(path) as Texture2D
	textures[path] = t
	return t
