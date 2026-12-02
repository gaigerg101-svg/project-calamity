class_name R56Bands
extends RefCounted
## Run 56 lane B: the new painted bands and landmarks of the first minutes' places, read from data/world_r56/bands/<place>.json
## (no file = Run 55's art for that place). R56Places.apply calls apply(room, place) for "home", "town", "training" and "forest", ONLY while
## R56Scope.backgrounds() acts. Rows OFF = this file is never called (tests/r56_off_test.gd).
##
## A place's file holds one entry per SPACE id (the room's StorySpace: "training31" today, lane T's "training56"; "home31"; "town"):
##   "hide":   ["far", ...]          StorySpace layers hidden (a band below replaces them)
##   "swap":   {"play": "res://..."} StorySpace layers given another picture (home's play cut out of its sky)
##   "bands":  [{"name", "png", "rate", "x", "y", "z", "wrap"}]   screen x = x - round(left * rate) (left = the camera's left edge, whole px;
##             rate 0 = fixed to the screen, 1 = the world, > 1 = in front of it); "wrap" loops the picture across the screen (texture
##             repeat + a moving region: one sprite, whole-pixel steps)
##   "pieces": [{"name", "png", "rate", "x", "y", "z"}]  set pieces / landmarks, the same formula without the loop; tools/r56b computes x by
##             the place's rule (written in the file's "_rule")
## The new nodes live under one Node2D "R56Bands" inside the room's space; nothing collides (pictures only); every picture is 1:1.

const DATA_DIR: String = "res://data/world_r56/bands/%s.json"
const NODE_NAME: String = "R56Bands"

static var data_dir: String = DATA_DIR  ## tests point it elsewhere
static var last: Dictionary = {}  ## tests and probes: place -> the space id the bands were applied to


static func read(place: String) -> Dictionary:
	var path: String = data_dir % place
	if not FileAccess.file_exists(path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v as Dictionary if v is Dictionary else {}


## The room's StorySpace (or the room itself when it has none: the Forest's level).
static func space_of(room: Node2D) -> Node2D:
	var sp: Variant = room.get(&"space")
	if sp is Node2D and is_instance_valid(sp):
		return sp as Node2D
	var n: Node2D = room.get_node_or_null(^"Space") as Node2D
	return n if n != null else room


static func apply(room: Node2D, place: String) -> void:
	if room == null:
		return
	var cfg: Dictionary = read(place)
	if cfg.is_empty():
		return
	var host: Node2D = space_of(room)
	var sid_v: Variant = host.get(&"space_id")
	var sid: String = String(sid_v) if sid_v != null else place
	var spaces: Dictionary = cfg.get("spaces", {}) as Dictionary
	if not spaces.has(sid) or host.get_node_or_null(NodePath(NODE_NAME)) != null:
		return  # no entry for this space, or applied already (once per room)
	var entry: Dictionary = spaces[sid] as Dictionary
	var layers: Variant = host.get(&"layers")
	if layers is Dictionary:
		var ld: Dictionary = layers as Dictionary
		for n: Variant in entry.get("hide", []) as Array:
			var s: Sprite2D = ld.get(StringName(String(n))) as Sprite2D
			if s != null:
				s.visible = false
		var sw: Dictionary = entry.get("swap", {}) as Dictionary
		for k: Variant in sw.keys():
			var s2: Sprite2D = ld.get(StringName(String(k))) as Sprite2D
			var tex: Texture2D = tex_of(String(sw[k]))
			if s2 != null and tex != null:
				s2.texture = tex
	var bs: BandSet = BandSet.new()
	bs.name = NODE_NAME
	host.add_child(bs)
	for b: Variant in entry.get("bands", []) as Array:
		bs.add_band(b as Dictionary)
	for p: Variant in entry.get("pieces", []) as Array:
		bs.add_band(p as Dictionary)
	bs.place_all()
	last[place] = sid


static func tex_of(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## The bands of one space: each a Sprite2D placed every frame from the camera's left edge (whole px).
class BandSet:
	extends Node2D

	var sprites: Array[Sprite2D] = []
	var rates: Array[float] = []
	var xs: Array[int] = []
	var wraps: Array[bool] = []

	func add_band(d: Dictionary) -> void:
		var tex: Texture2D = R56Bands.tex_of(String(d.get("png", "")))
		if tex == null:
			return
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "Band_" + String(d.get("name", str(sprites.size())))
		sp.centered = false
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.z_index = int(d.get("z", -16))
		sp.position.y = float(int(d.get("y", 0)))
		var wrap: bool = bool(d.get("wrap", false))
		if wrap:
			sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			sp.region_enabled = true
			sp.region_rect = Rect2(0.0, 0.0, 640.0, float(tex.get_height()))
		add_child(sp)
		sprites.append(sp)
		rates.append(float(d.get("rate", 1.0)))
		xs.append(int(d.get("x", 0)))
		wraps.append(wrap)

	func _process(_delta: float) -> void:
		place_all()

	## The camera's left edge in the parent's space, whole px.
	func left_edge() -> float:
		if not is_inside_tree():
			return 0.0
		var ct: Transform2D = get_viewport().get_canvas_transform()
		var p: Node2D = get_parent() as Node2D
		var gx: float = p.global_position.x if p != null else 0.0
		return roundf((ct.affine_inverse() * Vector2.ZERO).x - gx)

	func place_all() -> void:
		var left: float = left_edge()
		for i: int in sprites.size():
			var sp: Sprite2D = sprites[i]
			var shift: float = roundf(left * rates[i])
			if wraps[i]:
				sp.position.x = left
				sp.region_rect.position.x = fposmod(shift - float(xs[i]), float(sp.texture.get_width()))
			else:
				sp.position.x = left + float(xs[i]) - shift
