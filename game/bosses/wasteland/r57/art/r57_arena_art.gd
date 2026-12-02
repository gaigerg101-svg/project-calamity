class_name R57ArenaArt
extends RefCounted
## Run 57 lane D: dresses lane W's arena (R57Arena, rooms/boss/wasteland_r57.tscn) in its painted art. W's arena calls `dress(arena)` once at the
## end of its _ready, by PATH (res://game/bosses/wasteland/r57/art/r57_arena_art.gd), when this file exists. Everything here is gated on D's own
## flag: data/bosses/r57_boss_rig_bands.json "on" (false until the lead's look; `force` overrides it for D's looks and tests). With it false this
## does nothing at all (W's grey arena exactly).
## What it adds (CLAUDE.md "Arenas": one picture per depth band, PixelLab, style = our own kept art; kit pieces and code only for the play layer):
##   * the depth bands (data "layers", WastelandRoom's own layer format: id, path, scroll, x, y) through the room's own parallax holders;
##   * the PLAY pictures (data "play": [{path, x, y}]), world-locked at z -10 like the Wasteland's chunk pictures, and hides W's greybox plates
##     (Polygon2D children of the chunks tagged meta r56_grey), also on chunks that stream in later;
##   * the seals' panels (data "seals": {west: path, east: path}) as children of W's seal bodies (they rise and sink with them; W's grey "Art" hidden);
##   * the watch tower (data "tower": {path, x, y}) over W's TowerLeg polygons (hidden).
## Collision is W's: nothing here adds or moves a collider.

const DATA_PATH: String = "res://data/bosses/r57_boss_rig_bands.json"
const Z_PLAY: int = -10
const BAND_Z: Dictionary = {"sky": -95, "far": -92, "mid": -85, "near": -75, "front": 30}

static var data_path: String = DATA_PATH
static var force: int = -1  ## -1 = the data's "on"; 0 = never; 1 = always (D's looks, tests)


static func data() -> Dictionary:
	if not FileAccess.file_exists(data_path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	return v as Dictionary if v is Dictionary else {}


static func on() -> bool:
	if force >= 0:
		return force == 1
	if "--r57d_arena=1" in OS.get_cmdline_user_args():  # D's looks and films only (a command-line flag; the game never passes it)
		return true
	return bool(data().get("on", false))


static func _sprite(path: String, pos: Vector2, z: int) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.texture = load(path) as Texture2D
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = pos
	s.z_index = z
	return s


static func dress(arena: Node) -> void:
	if arena == null or not on():
		return
	var d: Dictionary = data()
	# the depth bands, through the room's own parallax holders (WastelandRoom._far_layer: placed each frame on whole pixels)
	if arena.has_method("_far_layer"):
		var holders: Dictionary = {}
		for lv: Variant in (d.get("layers", []) as Array):
			var ld: Dictionary = lv as Dictionary
			var path: String = String(ld.get("path", ""))
			if not ResourceLoader.exists(path):
				continue
			var id: String = String(ld.get("id", ""))
			var f: float = float(ld.get("scroll", 1.0))
			var key: String = "%s|%s" % [id.get_slice("_", 0), str(f)]
			if not holders.has(key):
				var h: Node2D = arena.call("_far_layer", f, int(BAND_Z.get(id.get_slice("_", 0), -70))) as Node2D
				h.name = "R57Band_" + id.get_slice("_", 0)
				holders[key] = h
			var sp: Sprite2D = _sprite(path, Vector2(float(ld.get("x", 0.0)), float(ld.get("y", 0.0))), 0)
			sp.name = id
			sp.flip_h = bool(ld.get("flip", false))
			(holders[key] as Node2D).add_child(sp)
	# the play pictures, world-locked
	var play: Array = d.get("play", []) as Array
	if not play.is_empty():
		var host: Node2D = Node2D.new()
		host.name = "R57Play"
		arena.add_child(host)
		for pv: Variant in play:
			var pd: Dictionary = pv as Dictionary
			var path: String = String(pd.get("path", ""))
			if ResourceLoader.exists(path):
				host.add_child(_sprite(path, Vector2(float(pd.get("x", 0.0)), float(pd.get("y", 0.0))), Z_PLAY))
		var chunks: Node = arena.get(&"chunks_host") as Node
		if chunks != null:
			for c: Node in chunks.get_children():
				_hide_grey(c)
			chunks.child_entered_tree.connect(func(c: Node) -> void: c.ready.connect(func() -> void: _hide_grey(c), CONNECT_ONE_SHOT))  # a streamed chunk builds its plates in _ready
	# the near foreground at the two mouths (z 30: in front of him; never over the trench)
	for fv: Variant in (d.get("front", []) as Array):
		var fd: Dictionary = fv as Dictionary
		var fp: String = String(fd.get("path", ""))
		if ResourceLoader.exists(fp):
			var fs: Sprite2D = _sprite(fp, Vector2(float(fd.get("x", 0.0)), float(fd.get("y", 0.0))), int(BAND_Z["front"]))
			fs.flip_h = bool(fd.get("flip", false))
			fs.name = "R57Front"
			arena.add_child(fs)
	# the seals' panels ride W's seal bodies
	var seals: Dictionary = d.get("seals", {}) as Dictionary
	for side: String in ["west", "east"]:
		var body: Node2D = arena.get(StringName(side + "_seal")) as Node2D
		var path: String = String(seals.get(side, ""))
		if body == null or not ResourceLoader.exists(path):
			continue
		var grey: CanvasItem = body.get_node_or_null(^"Art") as CanvasItem
		if grey != null:
			grey.visible = false
		var off: Array = seals.get(side + "_at", [0, 0]) as Array
		var s: Sprite2D = _sprite(path, Vector2(float(off[0]), float(off[1])), 0)
		s.name = "R57SealArt"
		body.add_child(s)
	# the watch tower over W's TowerLeg polygons
	var tower: Dictionary = d.get("tower", {}) as Dictionary
	if not tower.is_empty() and ResourceLoader.exists(String(tower.get("path", ""))):
		for n: Node in arena.get_children():
			if String(n.name).begins_with("TowerLeg") and n is CanvasItem:
				(n as CanvasItem).visible = false
		var t: Sprite2D = _sprite(String(tower["path"]), Vector2(float(tower.get("x", 0.0)), float(tower.get("y", 0.0))), Z_PLAY + 1)
		t.name = "R57Tower"
		arena.add_child(t)


static func _hide_grey(c: Node) -> void:
	for n: Node in c.find_children("*", "Polygon2D", true, false):
		if n.has_meta(&"r56_grey"):
			(n as CanvasItem).visible = false


## W's moonshot (WORLD > R57 MOONSHOT, W's collider and fall): the drawn piece a broken part leaves on the floor. id &"turret" = the searchlight's
## head upside down with its lamp dark (the turret sheet's dark row at 180 deg); &"pod" = the torn rack. The returned node's (0, 0) is the
## piece's bottom centre (W parents it and moves it along the fall); flip_h only; the drawing is the boss's own (no new art).
static var drawn_wreck: bool = true  ## tools only (tools/r57d/wreckfilm57.gd): false = Head 3's pieces (the turret's dark drawing upside down, the torn rack)


static func wreck_piece(_arena: Node, id: StringName, _at: Vector2, facing: int) -> Node2D:
	var rig: Dictionary = {}
	if FileAccess.file_exists(R57RigPlayer.DATA_PATH):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(R57RigPlayer.DATA_PATH))
		if v is Dictionary:
			rig = v as Dictionary
	var sheets: Dictionary = rig.get("sheets", {}) as Dictionary
	var key: String = "turret" if id == &"turret" else "pod"
	var drawn: String = String((rig.get("wreck", {}) as Dictionary).get(key, ""))
	if drawn_wreck and drawn != "" and ResourceLoader.exists(drawn):  # batch X11: the piece drawn lying on our floor (tools/r57d/wreck57.py), bottom-centre on the line
		var dn: Node2D = Node2D.new()
		dn.name = "R57Wreck_" + String(id)
		var ds: Sprite2D = Sprite2D.new()
		ds.texture = load(drawn) as Texture2D
		ds.centered = false
		ds.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ds.flip_h = facing < 0
		ds.position = Vector2(float(-ds.texture.get_width() / 2), float(-ds.texture.get_height()))
		dn.add_child(ds)
		return dn
	var path: String = String(sheets.get(key, ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var od: Dictionary = rig.get(key, {}) as Dictionary
	var c: Array = od.get("cell", [96, 96]) as Array
	var w: int = int(c[0])
	var h: int = int(c[1])
	var cell: Rect2i
	if id == &"turret":
		cell = Rect2i(16 * w, 3 * h, w, h)  # the dark lamp row (3), 180 deg (col 16 of 32): it lies on its dome
	else:
		var steps: Array = rig.get("rot_steps", [0]) as Array
		cell = Rect2i(4 * w, maxi(0, steps.find(0)) * h, w, h)  # the torn rack, level
	var tex: Texture2D = load(path) as Texture2D
	var used: Rect2i = tex.get_image().get_region(cell).get_used_rect()
	var n: Node2D = Node2D.new()
	n.name = "R57Wreck_" + String(id)
	var s: Sprite2D = Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.region_enabled = true
	s.region_rect = Rect2(cell.position + used.position, used.size)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.flip_h = facing < 0
	s.position = Vector2(float(-used.size.x / 2), float(-used.size.y))
	n.add_child(s)
	return n
